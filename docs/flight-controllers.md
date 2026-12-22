# Crust flight controllers

**Status** — Proposal for Apsides with Crust `6f7c722`. The game still uses the built-in controller.

## Program model

Run the top-level statements once for each flight instance. They initialize the program's data and register functions with the game. After initialization returns, the game calls those functions when their events occur or their ticks are due. All calls use the same instance and the same global data.

This excerpt shows the proposed syntax for the standard ascent program. The game supplies `flight`, the event codes and the registration and command functions. The full program also defines `steer_for_ascent`.

```crust
var target_periapsis: f32 = 24500f32;
var guidance_steps: u64 = 0u64;

fn release_boosters() -> unit {
    dropBoosters();
}

fn handle_empty_stage() -> unit {
    if flight.next == SEPARATOR {
        separate();
    } else {
        cutoff();
    }
}

fn guide() -> unit {
    guidance_steps = guidance_steps + 1u64;
    if flight.altitude > 14500f32 && flight.periapsis > target_periapsis && flight.apoapsis > 0f32 {
        cutoff();
        return;
    }
    steer_for_ascent();
}

onEvent(BOOSTERS_EMPTY, release_boosters);
onEvent(FEED_EMPTY, handle_empty_stage);
eachNthTick(1u32, guide);
```

A program can allocate a table as a global array, fill it in a loop and select handlers at run time. It can register only event handlers, only periodic handlers or both. The author can choose the layout of the global data. The JIT generates the initialization entry.

## Flight lifecycle

1. Ship `controllers/ascent.crs` as editable source. Compile the selected program in the assembly bay. Compile once per source revision. Show the file name, line and column of a compilation error. Keep manual launch available.
2. On entry to the pad, create a private instance from the compiled module. Supply the initial vehicle measurements. Run the top-level statements in source order. Allow registration during this call only. Reject flight commands during initialization.
3. Publish the subscriptions together after successful initialization. If initialization fails, discard the instance and all pending registrations. Report the error. Keep the vehicle on the pad.
4. Keep **Space** for ignition and **G** for automatic control. Run no periodic handlers before ignition, during pause or after flight ends. Use the same instance in flight and on the orbit map.
5. Apply [manual overrides](../src/game/flight.crs) first. Steering, throttle changes, SAS selection and manual staging in flight cancel automatic control. Clear pending commands and suspend dispatch. On re-engagement, keep the globals, refresh the current stage conditions and resume the original tick schedule. Skip missed calls.
6. On retry, create a fresh instance and run the top-level statements again. On return to the bay, discard the instance. Reload source in the bay. Keep the compiled revision fixed during flight.

## Registration and timing

Use `eachNthTick(period: u32, handler: fn() -> unit)` and `onEvent(kind: u32, handler: fn() -> unit)`. Use the function name directly. Reject a null handler, a zero period, an unknown event, a duplicate subscription or a full registration table. Report the source location. Reserve the table during initialization.

| Subscription | Dispatch rule |
| --- | --- |
| `eachNthTick(n, handler)` | Run on steps `n`, `2n`, `3n` and so on. Step 1 is the first physics tick after ignition. |
| `onEvent(kind, handler)` | Run once for each occurrence of that event. Make the current event payload available to the handler. |

Use the 60 Hz physics clock. A period of 60 means one simulated second. The step number advances while an ignited engine produces insufficient thrust for liftoff. The mission clock stays at zero in this condition.

Run the scheduler inside [the flight loop](../src/app/flight.crs), outside the exhaust history limit. A 600-tick warp update must deliver all due calls. Use single physics ticks while automatic control is active. Keep `advanceBatch` for manual flight and coast. Select the controlled tick before dispatch so that a cutoff still completes that tick. Use the same coordinator for play, replay and smoke tests.

## Events and command order

Use the actual flight transitions as event sources. The HUD field `World.event` retains only the latest message. It can repeat for many steps and can lose two transitions in one step.

Check these two conditions during flight. Deliver `BOOSTERS_EMPTY` when attached boosters have all stopped burning. Deliver `FEED_EMPTY` when the active liquid engine has no fuel supply and no boosters remain attached. Track these conditions for the current stage. Deliver each event once on entry to the condition. Start a new check on engagement and after each release. An engine that runs out of fuel while boosters still burn becomes eligible for `FEED_EMPTY` as soon as the boosters detach.

1. Before force integration, deliver the events from the preceding physics step. Check booster depletion before liquid feed. Run handlers for each event in registration order. Never call a handler recursively from an import.
2. After each successful handler, validate its request against the live vehicle. Accept `dropBoosters()` or `separate()` only during flight and only for the matching [next stage](../src/sim/staging.crs). Allow one booster release and one separator release per tick, in that order if both occur. Keep ignition and parachute deployment under pilot control.
3. Apply an accepted release with `stageVehicle`. Refresh the measurements before the next callback. Queue any resulting events after the current event. Finish this queue before periodic callbacks. A release takes effect immediately and survives a fault in a later handler.
4. Run each due periodic subscription once in registration order. In the first version, only event handlers can release a stage. Periodic handlers can request steering and throttle. Retain the last accepted target and throttle between updates and recompute the actuator command each tick. Clear the old target on separation or loss of control. Reject conflicting writes to the same control in one tick. A cutoff or disengagement ends dispatch immediately.
5. Advance physics once. Keep the actuator command through all fuel and contact substeps. Sample the resulting exhaust as usual.

For example, at step 6,166 of the preset flight, the empty feed handler requests separation. The game updates the active engine, mass, center of mass and velocity. Then `guide` runs once and sets the throttle to 0.81939 for the new engine. The separation causes no second update of `guidance_steps`.

## Flight data and responsibilities

Refresh the script global `flight` before each handler. Include step number and duration, mission time, altitude, vertical speed, speed along the selected course, circular speed, mass, active engine thrust, periapsis, apoapsis, engine and fuel availability, attached booster count, booster burn status and next stage action. Set the script global `event` to the event kind and affected stage for event calls. Clear it for periodic calls.

Use SI units. Use `u64` for the step number, `f64` for mission time and the original position and velocity calculations, and `f32` at the same conversion points as [guidance](../src/sim/guidance.crs). Provide pure `sqrt`, `atan2` and `pointing_error(tilt)` operations. Measure signed tilt in radians from local vertical toward the selected course. Use the same attitude and course basis for pointing error and `pointNose`.

| Owner | Responsibility |
| --- | --- |
| `controllers/ascent.crs` | Turn schedule, speed targets, throttle, reduction for pointing error, booster release, separation and orbital cutoff. Preserve the current calculations and thresholds for the first comparison. |
| `src/sim/` | Calculate telemetry and attitude commands. Apply thrust and stage changes. Keep manual SAS and the orbit solver here. |
| `src/game/` | Apply pilot input, manage automatic control, record transitions and validate requests. |
| `src/app/` | Own the selected program and flight instance. Schedule initialization, events and periodic calls. |
| `src/native/` | Manage Crust JIT handles, arena transfers, host bindings, polling and diagnostics. |

Extract the automatic call from `attitudeCommand`. Keep JIT handles out of `World`, vehicle files and the physics library. Keep the simulation and game layer checks independent of the JIT. On loss of the active engine, disengage and retain the throttle. On cutoff, set the throttle to zero and disengage. Use measured flight conditions for the empty tank and orbit indications.

## Crust JIT audit

Crust `6f7c722` supports the program model. The [script compiler](../crust/stages/script/program.crs) puts top-level variables in the instance arena. The JIT clears this storage when it creates the instance. The initializer executes the top-level statements in source order. End each statement with a semicolon. Include the semicolon after a top-level block, `if` or `while`.

Declare the inputs, the registration functions and the dispatcher in the interface. Supply the record types and command functions there too. For example, use these declarations with the `Flight` and `Event` records.

```crust
var flight: Flight = uninit;
var event: Event = uninit;
extern fn eachNthTick(period: u32, handler: fn() -> unit) -> unit = "eachNthTick";
extern fn onEvent(kind: u32, handler: fn() -> unit) -> unit = "onEvent";
fn dispatch(handler: fn() -> unit) -> unit {
    handler();
}
```

1. Call `crust_script_has_initializer` on the module. A program with declarations only cannot register a handler. Reject it as a flight controller.
2. Get the input layouts with `crust_script_input`. Check the size, alignment and field offsets against the host records. Create an instance. Set the poll function and write the pad measurements with `crust_script_write`.
3. Call `crust_script_initialize` once. Keep each period or event code and its function value in registration order. Copy the call location with `crust_script_view_location`. Publish the table only on `CRUST_SCRIPT_DONE`. An import can change host data before a later statement traps.
4. Before each call, write the current inputs at their named offsets. Call `crust_script_start` with the name `dispatch` and one opaque function value from this instance. The host supplies the signature. The JIT checks the name and argument count at entry. The indirect call in `dispatch` checks the handler type. Never use a script function value as a native address.

The [runtime](../crust/stages/script/run.crs) rejects calls before initialization completes and rejects a second initialization. Only `crust_script_resume` can continue a suspended initializer. Discard the instance on a budget yield. A trap requires a new instance.

### Measurements on Linux x86-64

A Crust test host ran the script and the built-in controller on the same preset flight. Only the built-in controller changed the vehicle. On each controlled step, the host supplied the measurements and any depletion events. It compared the script requests with the actual stage changes and cutoff over 7,500 steps. All three decisions matched the reference steps below. The active instance counted 7,039 periodic calls. A second instance of the same module counted zero. This test excluded steering, throttle calculations and the effect of script commands on the vehicle.

Keep `dispatch` first in the interface function list. The [compiler](../crust/stages/script/compile.crs) puts interface functions before script functions. Each start searches by name and argument count in that order. The [dispatch test](../crust/tests/script/integration.c) measured 101 batches after warm-up. Each batch included 600 input writes and 600 calls. Each call made one host request and three poll checks.

| Dispatcher position | Script helpers | Median per batch | 95th percentile |
| --- | ---: | ---: | ---: |
| First in the interface | 0 | 22.0 µs | 22.0 µs |
| First in the interface | 1,000 | 21.6 µs | 21.6 µs |
| Last in the script | 1,000 | 1,325.8 µs | 1,352.2 µs |

Run `make -C crust check-script` for the [program tests](../crust/tests/script/program.c) and dispatch measurements. Run `make -C crust check-script-proof` with Lean for the proofs and emitter checks. Measure the complete flight loop separately.

## Host contract and faults

Build with `make -C crust script`. Link `libcrust_script.a` and `libcrust0.a` as in the [Crust host example](../crust/examples/script/main.crs). Include controller sources in the package. Use owned handles and checked `Result!` operations. Stop dispatch before destruction. Release the instance before its callback data. Retain the handle and report a failed release.

Compile the adapter and the [Crust API](../crust/stages/script/api.crs) as a separate Crust object. Link this object with the game. Direct inclusion in the game fails for two reasons. The API parameter `length` conflicts with the [text measurement function](../src/native/values.crs). The ownership checker rejects the exposed pointers in `CrustScriptResult` and `CrustScriptBinding`. The separate object passed the flight comparison with the published API.

Rebuild the adapter when you update the library. `CrustScriptError` and `CrustScriptResult` now include `in_interface`. Use this flag to select the interface or script source. Count bytes from zero in that source to find the diagnostic location.

Reserve any additional transfer area from `crust_script_data_start`. Pass arena offsets and scalar values. Each instance has 4,096 bytes of private padding beyond the logical arena. Keep all host copies within the logical size. A script can change input bytes through a pointer. Keep the vehicle state, subscriptions and pending commands in host storage. Give the script no host addresses or file access.

Treat every arena byte as script data. Accept commands only on `CRUST_SCRIPT_DONE`. Check finite values, throttle in the range 0 to 1, tilt in the range −π to π and stage eligibility. Give initialization its own poll allowance. Share one allowance across all handlers and events of a tick. The JIT polls at function entries, backward branches and after imports. The allowance bounds poll visits. It gives no wall-clock deadline.

On a trap, invalid command, rejected API call or budget yield, discard the pending output and retire the instance. Report the file, source location and handler or initialization phase. During flight, clear steering, cut liquid thrust, return to normal time and pause. Solid boosters continue to burn when flight resumes. Let the pilot continue manually or retry. Never resume a suspended command against a later vehicle state. Treat player scripts as local code. The JIT design excludes resource exhaustion and guaranteed progress.

## First experiment and acceptance

First prove the complete path with one global counter and a registered booster release handler. Require a real top-level initialization, a visible split and independent booster exhaust in the flight view. Check that two instances of one module have independent counters. Then move the rest of the ascent decisions. Keep the current controller as a test reference during the comparison. Remove it from the shipping path after the comparison passes.

The following reference run used the default preset, zero inclination, full initial throttle and automatic guidance. It advanced the current solver one tick at a time. Step numbers count completed ticks from ignition.

| Event | Step | Throttle after the decision |
| --- | ---: | ---: |
| Booster release | 3,523 | 1.00000 |
| Core separation | 6,166 | 0.81939 |
| Orbital cutoff | 7,039 | 0.00000 |

At step 7,500 the periapsis was 24,509.0 m and the apoapsis was 44,815.4 m. Require the same event steps, compare throttle and attitude commands each tick, and require both apsides to agree within 1 m. Repeat with the inclined preset, manual takeover, a low-thrust pad hold, a retry, an empty stage and a warp batch across burnout. Check that edits to the script change the flight without a game rebuild.

Test initialization failure after registration, a wrong handler type, a zero period, a loop, a trap after a partial write, an invalid throttle and a repeated release. Check subscription order, simultaneous depletion, re-engagement, pause and retry. Compare one 600-tick update with 600 single ticks. Check that each fault has a visible diagnostic and that the pilot can recover.

Measure compile time separately from the warm cost per controlled tick. Compare identical replay batches with and without the JIT, including a 600-tick batch. Use an initial target of zero allocations per step and less than 1 ms of additional time per 600 controlled ticks on the reference machine. Report the median and 95th percentile over repeated runs. Stop before adding a program browser or in-flight editing if the flight comparison fails or the preset cannot sustain the current time acceleration.
