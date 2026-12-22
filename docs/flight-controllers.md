# Crust flight controllers

**Status** — Proposal for Apsides with Crust `434a437`. The game still uses the built-in controller.

## What the pilot does

Ship the standard ascent program as editable Crust source in `controllers/ascent.crs`. Select a program in the assembly bay. Compile it there with the Crust script JIT. Show the selected name and any error with a file name, line and column. Let the pilot reload the source in the bay. Keep the same program for the entire flight and for a retry.

Keep **G** for automatic guidance and **Space** for ignition. The vehicle waits for the pilot even if the program is active. Manual steering, a throttle change, SAS selection or a manual stage command in flight gives control back to the pilot. Use the current input rules in `src/game/flight.crs`. The orbit map and the flight view use the same controller.

## First program

Move the decisions in [guidance](../src/sim/guidance.crs) into the standard program. These include the turn schedule, speed targets, throttle, the throttle reduction for a large pointing error, booster release, stage separation and orbital cutoff. Keep the current thresholds and the order of the calculations for the first comparison.

Keep the following operations in the game.

| Owner | Responsibility |
| --- | --- |
| `src/sim/` | Calculate telemetry, convert the target into an attitude command, apply thrust and execute stage changes. Keep manual SAS and the orbit solver here. |
| `src/game/` | Apply pilot input, manage automatic control and report flight events. |
| `src/app/` | Own the selected program and flight instance. Request a decision before each controlled physics step. |
| `src/native/` | Call the Crust script API. Manage handles, arena transfers, math bindings, polling and diagnostics. |

The script gets measurements and returns a request. Only the game can change the vehicle. Keep JIT handles out of `World`, vehicle files and the physics library.

## Script interface

Use the seed Crust subset accepted by the [pinned JIT](../crust/docs/script-jit-design.md). Supply the types, action constants and a typed entry wrapper with the game. The author defines a small `Memory` record and one function.

```crust
fn control(f: *Flight, cmd: *Command, mem: *Memory) -> u32
```

| Argument | Contents |
| --- | --- |
| `Flight` | Step number, pass within the step, mission time, step duration, altitude, vertical speed, speed along the selected course, circular speed, mass, active engine thrust, periapsis, apoapsis, engine and fuel availability, attached booster count, booster burn status and next stage action. |
| `Command` | Throttle from 0 to 1 and tilt in radians from local vertical toward the selected course. Allow signed tilt for steering in the opposite direction. |
| `Memory` | Private state for this flight. Set all fields to zero at the start of the flight. Preserve the state across steps and manual overrides. Use a fresh instance on retry. |

Use SI units. Use `u64` for the step number, `f64` for mission time and the original position and velocity calculations, and `f32` at the same conversion points as the current guidance code. Use explicit integer tags for actions and flags. Supply pure `sqrt`, `atan2` and `pointing_error(tilt)` operations. Calculate the last value from a copy of the current attitude and course basis. Apply the chosen tilt with the same basis in `pointNose`.

The following example shows the staging part of the standard program. The game supplies the names for the stage types and return codes.

```crust
fn stage_request(f: *Flight) -> u32 {
    if f -> next == BOOSTERS && f -> boosters_burning == 0u32 {
        return DROP_BOOSTERS;
    }
    if f -> next == SEPARATOR && f -> has_engine != 0u32 && f -> can_feed == 0u32 {
        return SEPARATE;
    }
    return KEEP_STAGE;
}
```

Call this helper first. Return each release request immediately. For `KEEP_STAGE`, disengage if the engine is absent. Cut thrust if the last tank is empty and no boosters remain. Otherwise, calculate the steering command. Return `STEER` with both command fields set, or return `DISENGAGE` or `CUTOFF`. On disengagement keep the throttle. On cutoff set it to zero. Both actions end automatic control. Keep the empty tank and orbit indications tied to the measured flight conditions.

## Order of operations

Run the controller on the physics clock at 60 Hz. Keep the controller outside the exhaust history limit in [the flight loop](../src/app/flight.crs). Run it during time acceleration, including steps that have no visible particles. Skip it in the bay, on the unlit pad, during pause and after flight ends. Use the step number for timing. The mission clock stays at zero while an ignited engine has insufficient thrust for liftoff.

1. Apply pilot overrides. If automatic control is active at the start of the step, select one physics tick before calling the script. Keep this tick even if the script cuts thrust and the next step can use orbital coast.
2. Copy the current measurements into the arena. Clear the output to invalid values. Call `control` with pass zero.
3. For a release, check the request against [nextStage](../src/sim/staging.crs) and the actual flight phase. Permit one booster release and one separator release, in that order if both occur. Exclude ignition and parachute deployment from script authority.
4. Apply an accepted release with `stageVehicle`. Refresh all measurements and call the program again with the same step number and the next pass. Update timers and accumulated errors only once per step. A release takes effect immediately and survives a fault in a later pass.
5. Apply the final steering or exit request. Advance physics once. Keep the command through all fuel and contact substeps. Sample the resulting exhaust as usual.

This order matters. Separation changes the center of mass, velocity, active engine and available thrust. A command based on the previous stage gives a different acceleration. A generic repeated stage command can also deploy the parachute. Use the explicit release actions above.

Extract the automatic call from `attitudeCommand`. Use the same step coordinator for play, replay and smoke tests. Keep `advanceBatch` available for manual flight and coast. Keep the simulation and game layer checks independent of the JIT.

## Host contract and faults

Build with `make -C crust script`. Link `libcrust_script.a` and `libcrust0.a` as in the [Crust host example](../crust/examples/script/main.crs). Include the controller sources in the game package. Use owned module and instance handles with checked `Result!` operations. Release the instance before its callback data. Retain the handle and report a failed release.

Compile once per source revision. Compile the trusted type definitions and entry wrapper together with the guest. The wrapper calls the author's function with the declared types. The JIT checks the entry name and argument count at invocation. The host must supply the correct types. Reserve aligned, bounded regions from `crust_script_data_start` for the two records and script memory. Use a wrapper function that returns `sizeof(Memory)` to check the required storage against the reserved space. Check the shared record sizes and field offsets in an ABI test. Pass arena offsets as scalar arguments. Copy only the input and output records each step. Give the script no host addresses, file access or callbacks that change flight state.

Treat every arena byte as script data. A script can overwrite its input copy. Validate actions against the live vehicle and check finite values and ranges before applying a command. Accept output only on `CRUST_SCRIPT_DONE`. Share one host poll allowance across all passes of a tick. The JIT polls at function entries, backward branches and after imports. The allowance bounds poll visits. It gives no wall-clock deadline.

On a compilation error, show the error and keep manual launch available. On a trap, invalid command, rejected API call or budget yield, discard the pending output and retire the instance. Clear the steering command, cut liquid thrust, return to normal time and pause with a diagnostic. Solid boosters continue to burn when flight resumes. Let the pilot continue manually or retry. Never resume a suspended command against a later vehicle state. Treat player scripts as local code. The JIT design excludes resource exhaustion and guaranteed progress.

## First experiment and acceptance

A separate Crust host test with the pinned JIT passed three arena offsets to a typed wrapper. The guest requested a stage change. After the host refreshed the input, the guest converted an `f64` altitude to an `f32` command and kept a counter across calls. This test used sample data. The flight comparison below is the acceptance test for the integration.

Start with the preset and a single program. Use the real JIT and the normal flight loop. First move booster release into the script and verify the split bodies and their exhaust in the flight view. Then move the rest of the ascent decisions. Keep the current controller as a test reference during the comparison. Remove it from the shipping path after the comparison passes.

The following reference run used the default preset, zero inclination, full initial throttle and automatic guidance. It advanced the current solver one tick at a time. Step numbers count completed ticks from ignition.

| Event | Step | Throttle after the decision |
| --- | ---: | ---: |
| Booster release | 3,523 | 1.00000 |
| Core separation | 6,166 | 0.81939 |
| Orbital cutoff | 7,039 | 0.00000 |

At step 7,500 the periapsis was 24,509.0 m and the apoapsis was 44,815.4 m. Require the same event steps, compare throttle and attitude commands each tick, and require both apsides to agree within 1 m. Repeat with the inclined preset, manual takeover, a low-thrust pad hold, a retry, an empty stage and a warp batch across burnout. Check that edits to the script change the flight without a game rebuild.

Test a missing entry, a wrong parameter type, a loop, a trap after a partial write, an invalid throttle and a repeated release. Check that each fault has a visible diagnostic and that the pilot can recover. Measure compile time separately from the warm cost per controlled tick. Compare identical replay batches with and without the JIT, including a 600-tick batch. Use an initial target of zero allocations per step and less than 1 ms of additional time per 600 controlled ticks on the reference machine. Report the median and 95th percentile over repeated runs. Stop before adding a program browser or in-flight editing if the flight comparison fails or the preset cannot sustain the current time acceleration.
