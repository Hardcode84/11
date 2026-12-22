# Crust flight controllers

## Select a program

The preset selects `controllers/ascent.crs`. A new vehicle starts in **Manual** mode. The vehicle file stores the relative path of the program and the stage assignments.

In the assembly bay, press **G** or click **Script**. The **Current** mark shows the program on the vehicle. Click a folder to open or close it. Click a file to see its path. Click **Select** or press **Enter** to use the file. Press **Esc** to cancel. Select **Manual** or press **Shift+G** for manual control.

Use the mouse wheel to scroll. Use **Up**, **Down**, **Page Up** and **Page Down** to move the selection. Press **Right** to open a folder or go to its first item. Press **Left** to close a folder or go to its parent. Press **R** to read the directory again.

Keep the program in `controllers/` or a subdirectory, for example `controllers/custom/soft-start.crs`. Use a relative path of at most 223 printable ASCII characters after `controllers/`. Use `/` between names. Exclude colons, backslashes, empty names, `.` and `..`. Give the file a name and the lowercase extension `.crs`.

## Test a custom program

1. Copy `controllers/ascent.crs` to `controllers/test.crs`.
2. In the copy, set `target_periapsis` to `26000f32`.
3. Select the preset. Press **G**. Click `test.crs`. Press **Enter** to confirm.
4. Press **Enter** to go to the pad. Press **Space** for the first stage.
5. Press **M** to see the orbit. Check the periapsis at cutoff.

The game reads the selected file on selection, on return to the bay and before transfer to the pad. It reuses the compiled module when the name and file contents are the same. Flight and map views use the same instance. **R** on the pause screen starts a new instance of the same revision. Return to the bay to load edits. Manual mode skips initialization.

Use only local scripts that you trust. The JIT limits access to host data. It cannot guarantee progress or limit the time to compile a program.

## Start a program

The game writes the pad measurements before it runs the top-level statements. The statements run once in source order. Each instance has its own global variables. Their storage starts at zero. End each top-level statement with a semicolon. Include the semicolon after a block, `if` or `while`.

This example counts empty fuel sources. It records the stage number at the time of each event. Use the stage button to control the vehicle. See `controllers/staging.crs` for automatic separation and `controllers/ascent.crs` for automatic flight.

```crust
var count: u32 = 0u32;
var last_stage: u32 = 0u32;

fn empty(e: *FlightEvent) -> unit {
    var source: PartInfo = flight.parts[e -> part as usize];
    if source.attached && source.activation <= e -> stage {
        count = count + 1u32;
        last_stage = e -> stage;
    }
}

onEvent(FUEL_EMPTY, empty);
```

Register one to 32 subscriptions during initialization. Give `eachNthTick` a handler of type `fn() -> unit`. Give `onEvent` a handler of type `fn(*FlightEvent) -> unit`. A subscription consists of the handler and the event kind or tick period. Each subscription must be unique. The game rejects null handlers, unknown events and zero periods. The game activates all subscriptions together after successful initialization. Commands during initialization cause an error.

| Registration | When the game calls the handler |
| --- | --- |
| `eachNthTick(n, handler)` | Steps `n`, `2n`, `3n` and so on. Use a `u32` period. |
| `onEvent(FUEL_EMPTY, handler)` | Once for each attached fuel source that goes from positive fuel mass to zero. |

## Timing and pilot control

Step 1 starts after the first stage command. Each step takes 1/60 s of simulation time. The step number advances during a low-thrust pad hold. Mission time starts at liftoff. Pause stops the simulation. Time acceleration preserves every scheduled call.

**G** switches automatic control on or off. Steering, throttle changes, SAS selection and manual staging in flight cancel automatic control. The game clears the steering target. On re-engagement, the program keeps its global data and its original tick schedule. The game skips missed calls and events. Use the current part data to check the vehicle when you engage the program again.

The game records each empty fuel source during the physics step. A tank can become empty while a second tank still supplies the same engine. Two motors that run out of fuel together cause two events. Released parts cannot cause new events.

At the start of the next step, the game sends the events in time order. For simultaneous events, it uses part index order. It calls the handlers for each event in registration order. Each handler gets the original event and the latest vehicle data. If a handler releases both motors, the next handler can still identify both sources. The game runs the periodic handlers last. It then calculates the motion for the step.

## Inputs

Use the `flight` record in all handlers. Use the event pointer only during its callback. Copy the field values to keep them. Part and row indices start at zero. The display adds one to the row index. Stage numbers start at one.

| Field | Type | Meaning |
| --- | --- | --- |
| `flight.step` | `u64` | Current step. Zero during initialization. |
| `flight.elapsed`, `flight.duration` | `f64` | Mission time and step duration in seconds. |
| `flight.altitude`, `flight.radius` | `f32` | Height above the surface and distance from the planet center in metres. |
| `flight.vertical`, `flight.horizontal`, `flight.circular` | `f32` | Outward speed, speed along the selected course and circular speed in m/s. |
| `flight.mass`, `flight.thrust` | `f32` | Active vehicle mass in kg and maximum liquid engine thrust in N. |
| `flight.periapsis`, `flight.apoapsis` | `f32` | Apsis heights in metres. An open trajectory has an apoapsis of −1. |
| `flight.engine`, `flight.hasFuel` | `i32`, `bool` | Index of the lowest active liquid engine and availability of its fuel. The index is −1 if there is no such engine. Before the first command, the game uses the engines in the first group. |
| `flight.stage`, `flight.next` | `u32` | Last stage activated and next stage with attached parts. Zero means no stage. |
| `flight.actions` | `u32` | Bit mask for the next stage. Test the bits `actionIgnite`, `actionRelease` and `actionDeploy`. |
| `flight.canStage` | `bool` | The next stage exists and meets the parachute deployment limits. |
| `flight.partCount`, `flight.parts` | `i32`, `[PartInfo; 48]` | Number of parts at launch and their current data. Indices stay the same after separation. |
| `e -> kind`, `e -> stage` | `u32` | Event type and last stage activated when the source became empty. |
| `e -> part`, `e -> engine` | `i32` | Source and engine indices. A solid motor supplies its own fuel. |

Read `flight.parts[e -> part as usize]` to identify a source. The `kind` field uses the part constants, for example `tank`, `longTank` and `solid`. The `row` field identifies the assembly row. Each copy has a separate part index. The `engine` field identifies the consumer, or −1 for parts without an engine. The `fuel` field gives the remaining mass in kg as an `f64`.

The `activation` field gives the ignition stage for a fuel source or engine. For a parachute it gives the deployment stage. The `release` field gives the separation stage. Zero means no assignment. The release number identifies the motor mount for a solid motor and the separator above a liquid section. The `lit` flag records engine ignition. The `attached` flag identifies parts of the controlled vehicle.

Before you advance a stage, compare `e -> stage` with `flight.stage`. If they differ, an earlier handler has already changed the stage. To wait for a complete group, check the fuel of each attached source with the same release number.

## Commands

| Call | Effect |
| --- | --- |
| `stage()` | Activate the next group from the assembly bay. Use this command in an event or periodic handler. An absent or unsafe group causes a script error. |
| `steer(tilt)` | Set the tilt from local vertical toward the selected course. Use an `f32` in radians from −π to π. |
| `throttle(power)` | Set liquid engine power. Use an `f32` from 0 to 1. |
| `cutoff()` | Set liquid thrust to zero and return control to the pilot. |
| `disengage()` | Return control to the pilot at the current throttle. |

Use `steer` and `throttle` only in periodic handlers. The game keeps both settings between updates. It calculates the attitude command each step. A stage command clears the steering target. A step permits one stage command, one throttle setting and one steering setting. A second write to the same control causes an error. Use a stop command alone. It ends dispatch for the step. The pilot gives the first stage command. The supplied programs leave parachute deployment to the pilot.

Use `sqrt(x)`, `atan2(y, x)` and `pointing_error(tilt)` with `f32` arguments. They return an `f32`. The angles are in radians. The pointing error is the angle between the nose and the requested direction.

## Errors

The display shows the file, line, byte column, phase and reason for a script error. The console gives the full message. If compilation or initialization fails, use manual control on the pad. Return to the bay to load a corrected file.

A handler must finish before the game accepts its commands. A trap, invalid command or exhausted poll allowance stops the controller. A release from an earlier successful handler remains in effect. The game clears steering, cuts liquid thrust, sets normal time and pauses. Press **Esc** to continue manually. Solid boosters continue to burn when you resume.

The instance has a 64 KiB arena and 64 call frames. Initialization has an allowance of 8,192 polls. All handlers in one step share 2,048 polls. The JIT polls at function entries, backward branches and after imports. The poll allowance gives no time guarantee.

## Host contract and verification

The game owns the controller resource. The physics state and saved vehicle contain no JIT handles. The host retains the compiled module, source and callback data for the required lifetimes. It destroys the instance before it releases the module. Each script arena has an additional 4,096 bytes of private padding. Host transfers stay within the logical size.

The build embeds the interface, telemetry records and stage constants. The host and script use the same record declarations. The adapter checks input sizes and alignments. It writes the named inputs again before each handler. A script can change its input bytes through an alias. The host checks requests against its own measurements.

The adapter compiles separately with the pinned Crust API. Keep the typed dispatchers at the start of the interface. The JIT searches by name and argument count on each start. The dispatcher calls the opaque function value with a checked signature. A function value belongs to its module. Rebuild the adapter with the library when the API changes.

Run `make test` in the source tree with the supplied ascent program. Run `make smoke` with a display. For the JIT tests, run `make -C crust check-script`. For the proofs and emitter checks, run `make -C crust check-script-proof` with Lean.

The following comparison used the preset vehicle and full initial throttle. The script and native reference produced identical throttle values, attitude commands and body counts for each of 7,500 steps.

| Course | Booster release | Core separation | Cutoff | Periapsis at step 7,500 | Apoapsis at step 7,500 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 0° | 3,523 | 6,166 | 7,039 | 24,509.0 m | 44,815.4 m |
| 30° | 3,523 | 6,165 | 7,039 | 24,502.1 m | 44,821.1 m |

At step 6,166 on the 0° course, the script set the new engine throttle to 0.81939. The regression test requires both apsides to agree within 1 m.

On Linux x86-64, a comparison used 101 preset flights after two warm-up flights. Each flight supplied eleven consecutive batches of 600 ticks with exhaust simulation. Compilation and initialization were outside the timed interval.

| Controller | Median per batch | 95th percentile |
| --- | ---: | ---: |
| Native reference | 1.574 ms | 2.187 ms |
| Crust script | 1.704 ms | 2.224 ms |

The median increase of 0.130 ms was below the 1 ms target. A separate set of 101 compilations took 56 µs at the median and 64 µs at the 95th percentile. A Valgrind allocation trace recorded no heap allocations during the 7,500-step replay.

Changing only `target_periapsis` to `26000f32` moved the 0° cutoff to step 7,156. The same executable reached a periapsis of 26,002.6 m.

### JIT integration notes

Use `crust_script_input` for the offsets of `flight` and `incoming`. Reserve any additional transfer space from `crust_script_data_start`. Install the poll function and write the inputs before `crust_script_initialize`. Only `CRUST_SCRIPT_DONE` permits publication. The JIT rejects a second initialization. The flight controller retires a suspended instance. Resumption against a later vehicle state can apply stale commands.

Use `crust_script_start` with `dispatch` for a periodic call or `dispatchEvent` for an event. Supply one handler value. The event dispatcher passes the address of the event copy in the script arena. A rejected import traps at its call site. Use `in_interface` on the error or result to select the source for the byte offset. The host retains both sources for diagnostics. Keep the raw API records in the separate adapter. The game has a function named `length` that conflicts with an API parameter. The ownership checker also rejects the exposed pointers in the raw result and binding records.

The initial dispatch test used Crust `6f7c722` and 1,000 script helpers. The median for 600 calls was 21.6 µs with the dispatcher first in the interface. It was 1,325.8 µs with the dispatcher last in the script. Crust `a5c9421` added direct calls for named imports. The flight comparison above used that revision.
