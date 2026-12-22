# Crust flight controllers

## Change the ascent program

Edit `controllers/ascent.crs` in the source tree or the extracted package. The game compiles the file with the Crust script JIT. You can change the program without a game build.

1. Make a copy of the supplied file. Set `target_periapsis` to `26000f32` in the original file.
2. Go to the assembly bay. Select the preset. Set guidance to **ON**.
3. Press **Enter** to go to the pad. Press **Space** to ignite the engines.
4. Press **M** to see the orbit. Check the periapsis at cutoff.
5. To use the original program again, restore the file. Return to the bay and go to the pad.

The game reads the file on entry to the bay and before transfer to the pad. It reuses the compiled module when the source bytes are the same. Flight and map views use the same instance. **R** on the pause screen starts a new instance of the same revision. Use the bay to load edits.

Use only local scripts that you trust. The JIT limits access to host data. It cannot guarantee progress or limit the time to compile a program.

## Start a program

The game writes the pad measurements before it runs the top-level statements. The statements run once in source order. Each instance has its own global variables. Their storage starts at zero. End each top-level statement with a semicolon. Include the semicolon after a block, `if` or `while`.

This example releases empty boosters and counts the periodic calls. You must control the remaining stages and the flight path.

```crust
var calls: u64 = 0u64;

fn count() -> unit {
    calls = calls + 1u64;
}

fn release() -> unit {
    dropBoosters();
}

if flight.boosters > 0i32 {
    onEvent(BOOSTERS_EMPTY, release);
};
eachNthTick(60u32, count);
```

Register one to 32 subscriptions during initialization. Supply a function of type `fn() -> unit`. A subscription consists of the handler and the event kind or tick period. Each subscription must be unique. The game rejects null handlers, unknown events and zero periods. The game activates all subscriptions together after successful initialization. Commands during initialization cause an error.

| Registration | When the game calls the handler |
| --- | --- |
| `eachNthTick(n, handler)` | Steps `n`, `2n`, `3n` and so on. Use a `u32` period. |
| `onEvent(BOOSTERS_EMPTY, handler)` | All attached boosters have stopped burning. |
| `onEvent(FEED_EMPTY, handler)` | The active liquid engine has no fuel supply and no boosters remain attached. |

## Timing and pilot control

Step 1 starts after ignition. Each step takes 1/60 s of simulation time. The step number advances during a low-thrust pad hold. Mission time starts at liftoff. Pause stops the simulation. Time acceleration preserves every scheduled call.

**G** switches automatic control on or off. Steering, throttle changes, SAS selection and manual staging in flight cancel automatic control. The game clears the steering target. On re-engagement, the program keeps its global data and its original tick schedule. The game skips missed calls and checks the current depletion conditions again.

The game delivers a depletion event once when the condition becomes true. It checks booster depletion first. It uses the vehicle state before force integration. Handlers for each event run in registration order. A successful release changes the vehicle immediately. The next handler gets the new measurements and the same event data.

After the last handler for an event, the game checks the new stage. For example, an empty liquid engine becomes eligible for `FEED_EMPTY` when the boosters detach. After all events, the game runs the periodic handlers in registration order. The solver completes one physics step, including any fuel and contact substeps.

## Inputs

The game supplies the `flight` and `event` records before each call. Use the following fields. All indices start at zero.

| Field | Type | Meaning |
| --- | --- | --- |
| `flight.step` | `u64` | Current step. Zero during initialization. |
| `flight.elapsed`, `flight.duration` | `f64` | Mission time and step duration in seconds. |
| `flight.altitude`, `flight.radius` | `f32` | Height above the surface and distance from the planet center in metres. |
| `flight.vertical`, `flight.horizontal`, `flight.circular` | `f32` | Outward speed, speed along the selected course and circular speed in m/s. |
| `flight.mass`, `flight.thrust` | `f32` | Active vehicle mass in kg and maximum liquid engine thrust in N. |
| `flight.periapsis`, `flight.apoapsis` | `f32` | Apsis heights in metres. An open trajectory has an apoapsis of −1. |
| `flight.engine`, `flight.boosters` | `i32` | Liquid engine part index and attached booster count. An absent engine has index −1. |
| `flight.hasFuel`, `flight.burning` | `bool` | The liquid engine has fuel. At least one attached booster has fuel. |
| `flight.next` | `u32` | One of `stageIgnite`, `stageBurning`, `stageBoosters`, `stageSeparate`, `stageDeploy` or `stageNone`. |
| `event.kind`, `event.stage` | `u32`, `i32` | Event code and active engine index at detection. Other calls receive 0 and −1. |

## Commands

| Call | Effect |
| --- | --- |
| `dropBoosters()` | Release the attached booster group. Requires an event and `stageBoosters`. |
| `separate()` | Release the next separator. Requires an event and `stageSeparate`. |
| `steer(tilt)` | Set the tilt from local vertical toward the selected course. Use an `f32` in radians from −π to π. |
| `throttle(power)` | Set liquid engine power. Use an `f32` from 0 to 1. |
| `cutoff()` | Set liquid thrust to zero and return control to the pilot. |
| `disengage()` | Return control to the pilot at the current throttle. |

Use `steer` and `throttle` only in periodic handlers. The game keeps both settings between updates. It calculates the attitude command each step. A release clears the steering target. A step permits one booster release, one separator release, one throttle setting and one steering setting. A second write to the same control causes an error. Use a stop command alone. It ends dispatch for the step. The pilot controls ignition and parachute deployment.

Use `sqrt(x)`, `atan2(y, x)` and `pointing_error(tilt)` with `f32` arguments. They return an `f32`. The angles are in radians. The pointing error is the angle between the nose and the requested direction.

## Errors

The display shows the file, line, byte column, phase and reason for a script error. The console gives the full message. If compilation or initialization fails, use manual control on the pad. Return to the bay to load a corrected file.

A handler must finish before the game accepts its commands. A trap, invalid command or exhausted poll allowance stops the controller. A release from an earlier successful handler remains in effect. The game clears steering, cuts liquid thrust, sets normal time and pauses. Press **Esc** to continue manually. Solid boosters continue to burn when you resume.

The instance has a 64 KiB arena and 64 call frames. Initialization has an allowance of 8,192 polls. All handlers in one step share 2,048 polls. The JIT polls at function entries, backward branches and after imports. The poll allowance gives no time guarantee.

## Host contract and verification

The game owns the controller resource. The physics state and saved vehicle contain no JIT handles. The host retains the compiled module, source and callback data for the required lifetimes. It destroys the instance before it releases the module. Each script arena has an additional 4,096 bytes of private padding. Host transfers stay within the logical size.

The build embeds the interface, telemetry records and stage constants. The host and script use the same record declarations. The adapter checks input sizes and alignments. It writes the named inputs again before each handler. A script can change its input bytes through an alias. The host checks requests against its own measurements.

The adapter compiles separately with the pinned Crust API. Keep the typed dispatcher first in the interface. The JIT searches by name and argument count on each start. The dispatcher calls the opaque function value with a checked signature. A function value belongs to its module. Rebuild the adapter with the library when the API changes.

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

Use `crust_script_input` for the offsets of `flight` and `event`. Reserve any additional transfer space from `crust_script_data_start`. Install the poll function and write the inputs before `crust_script_initialize`. Only `CRUST_SCRIPT_DONE` permits publication. The JIT rejects a second initialization. The flight controller retires a suspended instance. Resumption against a later vehicle state can apply stale commands.

Use `crust_script_start` with `dispatch` and one handler value. A rejected import traps at its call site. Use `in_interface` on the error or result to select the source for the byte offset. The host retains both sources for diagnostics. Keep the raw API records in the separate adapter. The game has a function named `length` that conflicts with an API parameter. The ownership checker also rejects the exposed pointers in the raw result and binding records.

The initial dispatch test used Crust `6f7c722` and 1,000 script helpers. The median for 600 calls was 21.6 µs with the dispatcher first in the interface. It was 1,325.8 µs with the dispatcher last in the script. Crust `a5c9421` added direct calls for named imports. The flight comparison above used that revision.
