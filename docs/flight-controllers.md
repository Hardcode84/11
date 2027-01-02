<!-- SPDX-License-Identifier: Apache-2.0 -->

# Crust flight controllers

## Assign scripts

The preset uses `controllers/ascent.crs`. A new vehicle starts in **Manual** mode. Assign up to eight different files. The vehicle file stores the relative paths in slot order and the stage assignments.

1. In the assembly bay, press **G** or click **Script**.
2. Click a folder to open or close it. Click a file to see its path.
3. Press **Space** to add the file to the list or to remove it. You can also click **Add** or **Remove**. To clear the list, highlight **Manual** and press **Space**.
4. Check the slot numbers. Press **Enter** to apply the edited list or **Esc** to cancel. Use **U** in the bay to undo the last change.

To replace the list with one file, highlight that file and click **Use only** before you edit the list. To remove all scripts immediately, press **Shift+G**.

Use the mouse wheel to scroll. Use **Up**, **Down**, **Page Up** and **Page Down** to move the selection. Press **Right** to open a folder or go to its first item. Press **Left** to close a folder or go to its parent. Press **R** to read the directory again.

Keep the program in `controllers/` or a subdirectory, for example `controllers/custom/soft-start.crs`. Use a relative path of at most 223 printable ASCII characters after `controllers/`. Use `/` between names. Exclude colons, backslashes, empty names, `.` and `..`. Give the file a name and the lowercase extension `.crs`.

## Automatic ascent

The stock ascent script uses full throttle for the initial climb. During orbit insertion, the script limits the throttle request as the pointing error increases. The limit decreases smoothly from 100% at 0.4 rad to 10% at 0.6 rad. At 0.5 rad, the limit is 55%. The script can request less thrust.

On consecutive guidance ticks, the throttle can change by up to 200 percentage points per second. At 60 Hz, this gives a maximum change of 3.33 percentage points per tick. The engine stops immediately at cutoff.

## Manage scripts in flight

On the pad, in flight or on the map, press **Alt+F7** or click **Manage Scripts** in **F7 CMD**. The simulation pauses for all vehicles. Changes apply immediately to the selected vehicle. The design in the bay and the other vehicles keep their script lists.

| Action | Procedure |
| --- | --- |
| Load | Select a file in the tree. Press **Enter**. |
| Reload | Click a row under **On Vehicle** or press **1** to **8**. Press **Enter**. |
| Unload | Select a loaded script. Press **Delete**. You can do this even if the file is missing. |
| Edit | Select a file and press **E**. Save it in CrVim and close the editor. Press **Enter** to apply the change. |
| Refresh the file tree | Press **R**. |
| Return to the flight or map | Press **Esc** or **F7**. |

A reload reads the file from disk and starts a new instance, even if the file is unchanged. The new instance runs its top-level statements with the current measurements. It starts with new global data and subscriptions. If the file cannot load, compile or finish initialization, the previous instance keeps its state and commands.

A new instance starts on. On a docked vehicle, the instance starts in **Watch** if it subscribes to connection events. Other instances start off. To stop callbacks and keep the instance, close the manager and press the script number.

An unload or a successful reload releases the old instance's commands. If it was the only source of main throttle, the game cuts that throttle. After an unload, check the slot numbers. The scripts below the empty slot move up one row. The flight log keeps the slot number at the time of each event.

## Resume a saved flight

[Save Mission](player-guide.md#save-files) keeps each flight's script source, instance state and callback list. On load, each script continues at its next scheduled callback. Scripts that you disabled stay off. A conflict or trap keeps its effect. **Retry from Pad** runs initialization again with the source of each currently loaded script.

## Edit a script in the bay

Press **G**, highlight a file and press **E** or click **Edit**. CrVim opens the selected file. The editor keeps the draft list and the selected row. While the editor is open, the keyboard and mouse control the editor.

| Input | Action |
| --- | --- |
| **i**, **Esc** | Enter Insert mode or return to Normal mode. |
| Click, mouse wheel | Move the cursor or scroll in Normal mode. |
| **Ctrl+Shift+V** | Paste text from the clipboard in Normal or Insert mode. |
| **u**, **Ctrl+R** | Undo or redo a change. |
| `/text`, **Enter** | Find text. |
| `:w`, **Enter** | Save the selected file. |
| `:wq`, **Enter** | Save and return to the picker. |
| `:q`, **Enter** | Return to the picker if all changes are saved. |
| `:q!`, **Enter** | Discard changes since the last save and return to the picker. |

CrVim uses the Crust syntax highlighter on the visible lines, including unsaved edits. Red tokens indicate invalid spelling. The compiler checks the complete script when the game loads it.

Press **F1** in the editor or type `:help` in Normal mode and press **Enter**. Use **1** for Vim controls, **2** for Crust syntax or **3** for the flight API. You can also click a page title. Type `:help flight.altitude` or `:help throttle` to find a specific entry.

Use **Space** and **Page Up** to change the visible lines. Use **/** and **Enter** to search the current page. Press **n** or **N** to repeat the search. Press **q** to return to the script. The read-only manual has its own cursor and search history.

The editor can read and write only the selected file. Keep the file smaller than 1 MiB. The display uses printable ASCII characters. A question mark represents each other Unicode character.

In the bay, the game reloads an assigned file when you leave the editor after a save. Check the log if the compiler reports an error. To correct the error, press **E** again. If you cancel the draft list, the saved file stays on disk.

## Test a custom program

1. Copy [`controllers/ascent.crs`](../controllers/ascent.crs) to `controllers/test.crs`.
2. In the copy, increase the initial value of `target_periapsis` by 2,000 metres. Keep the `f32` suffix.
3. In the bay, press **L**, select the stock **Rocket** and press **Enter**. Press **G**. Click `test.crs`. Press **Enter** to confirm.
4. Press **Enter** to go to the pad. Press **Space** for the first stage.
5. Press **M** to see the orbit. At engine cutoff, check that **PE M** exceeds the new target.

The game reads each file when you apply the list, return to the bay or go to the pad. It reuses the compiled module when the name and file contents are the same. Each launch has its own instances. They keep their variables, callback schedule and status when you change vehicles or visit the bay. During flight, enabled scripts also run on the other vehicles. Each script controls only its own vehicle. **R** on the pause screen starts a new instance of each loaded revision. Press **Alt+F7** during flight to load edits. Manual mode skips initialization.

Use only local scripts that you trust. The JIT limits access to host data. It cannot guarantee progress or limit the time to compile a program.

## Start a program

The game writes the current vehicle measurements before it runs the top-level statements. The statements run once in source order. Each instance has its own global variables. Their storage starts at zero. End each top-level statement with a semicolon. Include the semicolon after a block, `if` or `while`.

This example counts empty fuel sources. It records the stage number at the time of each event. Use the stage button to control the vehicle. See `controllers/staging.crs` for automatic separation and `controllers/ascent.crs` for automatic flight.

```crust
var count: u32 = 0u32;
var last_stage: u32 = 0u32;

fn empty(e: *FlightEvent) -> unit {
    var source: PartInfo = uninit;
    readPart(e -> part as usize, &source);
    if source.attached && source.activation <= e -> stage {
        count = count + 1u32;
        last_stage = e -> stage;
    }
}

onEvent(FUEL_EMPTY, empty);
```

Register one to 32 subscriptions during initialization. A callback can add or cancel subscriptions. A new subscription first becomes eligible on the next step. Each registration returns a script-local `u64` token. Use `cancel(token)` to remove it. The result is false if the token has expired or was absent.

Use `fn() -> unit` for clock handlers. Use `fn(*FlightEvent) -> unit` for event and node handlers. The game rejects duplicate subscriptions, null handlers, unknown events and zero periods. Send commands only from callbacks.

| Registration | When the game calls the handler |
| --- | --- |
| `eachNthTick(n, handler)` | Steps `n`, `2n`, `3n` and so on. Use a `u32` period. |
| `onEvent(POWER_LOST, handler)` | On the first step after the battery becomes empty under load. |
| `onEvent(POWER_RESTORED, handler)` | On the first step after charge returns. |
| `onEvent(FUEL_EMPTY, handler)` | Once per step for each attached source that runs out of a propellant. |
| `onEvent(SCRIPT_RESUMED, handler)` | On the first step after you enable the script again. |
| `onEvent(NODE_ADDED, handler)` | On the first step after insertion. |
| `onEvent(NODE_CHANGED, handler)` | After a change to the time or velocity. Multiple edits to a node in one step give one event. |
| `onEvent(NODE_REMOVED, handler)` | After deletion. The event retains the node ID. |
| `onNode(id, offset, handler)` | Once at the node epoch plus the signed `f64` offset in seconds. Use a negative value for advance notice. |
| `wakeAt(seconds, handler)` | Once at the first step that starts at or after this `f64` flight time. |
| `wakeAfter(ticks, handler)` | Once at step `flight.step + ticks`. Use a positive `u64`. |

## Docking telemetry and events

Use `flight.docking` to read a `DockingInfo` record. Select both ports before you start the [final approach](player-guide.md#fly-the-final-approach-with-a-script). All vectors use inertial axes. Each velocity includes the motion of the port due to rotation.

| Field | Type | Meaning |
| --- | --- | --- |
| `source`, `target` | `i32` | Selected part indices on your vehicle and the target. A missing port gives −1. |
| `position`, `velocity` | `Vec` | Target face minus source face in m and m/s. Both vectors are zero if either port is missing. |
| `sourceNormal`, `targetNormal` | `Vec` | Outward unit vectors. When the faces align, the vectors point in opposite directions. |
| `sourceSpin`, `targetSpin` | `Vec` | Angular velocity of each port in rad/s. A missing port gives zero spin and a zero normal. |
| `acceleration` | `f64` | Estimate of RCS translation authority in m/s² before attitude corrections. Zero without a source port, active jets or three independent translation axes. |
| `armed`, `occupied` | `bool` | Capture switch and connection state of the source port. |
| `available` | `bool` | The source vehicle is free, both ports are available in vacuum and both vehicles have main thrust off. Check alignment and clearance separately. |
| `manual` | `bool` | The pilot requests translation on this step. |

Use `onEvent(kind, handler)` with these event types. Read the local part index from `e -> part`. Read the other flight ID and part index from `e -> peerId` and `e -> peerPort`. The ID is zero if there is no target. A missing port gives −1.

| Event | Trigger |
| --- | --- |
| `TARGET_CHANGED` | The pilot selects a different vehicle or the target clears. |
| `PORT_SELECTED` | The source or destination port changes. |
| `DOCKED` | Two ports lock. |
| `UNDOCKED` | A release command opens the connection. |
| `CONNECTION_FAILED` | A connection opens due to overload, loss of a port or loss of orbital flight. |

The first two events give the final selection at the next step. The three connection events identify the actual ports at the time of each change. Each vehicle receives its events in occurrence order. The mission file keeps pending events.

Capture stops flight control on both vehicles. An active script with a connection subscription enters **Watch**. Only its connection handlers run. A handler can update script data, change subscriptions, call `logMessage` or call `disengage()`. A control request in **Watch** causes a trap. Press the script number to stop watching. Scripts that you switch off receive no events. After the last connection opens, the game delivers the pending events and switches the observers off.

## Timing and pilot control

Step 1 starts after the first stage command. Each step takes 1/60 s of simulation time. The step number advances while the engines run against the clamps or at low thrust on the pad. The common mission clock runs from pad entry. The vehicle timer `flight.elapsed` starts at liftoff. Pause stops the simulation. Time acceleration preserves every scheduled call.

A handler for step K reads the state at the end of step K − 1. Its controls apply to step K. During a coast, the clock can advance directly to this state. A pending fuel event requires a check at the start of the next step. A steering target requires a control calculation at each step. A script that only observes events can stay on during a long coast.

On the pad, in flight or on the map, click a script row or press its number key (**1** to **8**). Move the pointer over a row to see the file path. **Off** stops callbacks. The script keeps its global data and its original tick schedule. When you switch it on again, the game skips missed calls and events.

After release, select each vehicle and use the number keys to enable its scripts.

Press **G** during flight to switch all active scripts off. If all scripts are off, **G** switches on all available scripts. Manual steering, throttle changes and manual staging in flight switch off all active scripts and clear the steering target.

In flight, you can select an [SAS mode](player-guide.md#select-a-direction-for-sas) while a script runs. A script steering command has priority until the script releases steering or stops. If SAS is on, **HOLD** uses the attitude at release. The other modes use the current reference vector. If SAS is off, the vehicle can continue to rotate freely. A script that only controls staging or throttle leaves SAS active.

The game records depletion of fuel, oxidizer, solid propellant or monopropellant during the physics step. If both liquids run out in the same tank in one step, you receive one event. If they run out in different steps, you receive two events. A tank can become empty while a second tank still supplies the same engine. Two solid motors that run out of fuel together cause two events. If several liquid engines share one tank, depletion of one liquid in that tank causes one event. Released parts cannot cause new events.

At the start of the next step, each active script receives the same vehicle measurements. Scripts with scheduled work run in parallel. Each has a private instance, global variables, input records, subscriptions and poll allowance. A script has access only to its own data and the supplied interface.

Each active script receives the resume event first. Target and port selection events follow in that order. The script then receives fuel events in part order, node deletions in edit order and other node edits in path order. Scheduled calls follow in registration order. Each handler gets a fresh event copy. After a stage request, subsequent handlers in the same script see the predicted vehicle after separation. Other scripts see the original vehicle until the game applies the commands.

## Inputs

Use `bodyId(name)` to get a stable `usize` key from the exact uppercase name in the [catalogue](../planets). This function calculates a key for any string. A key alone does not confirm that the body is present. Zero indicates no body. A chart row or an array index can change when you add a body.

Use the `flight` record in all handlers. Use the event pointer only during its callback. Copy the field values to keep them. Part and row indices start at zero. The display adds one to the row index. Stage numbers start at one.

| Field | Type | Meaning |
| --- | --- | --- |
| `flight.missionTick` | `u64` | Number of completed steps on the common system clock. All launches use this clock. |
| `flight.step` | `u64` | Current vehicle step. Zero at pad entry. A reload keeps the current step. |
| `flight.elapsed`, `flight.duration` | `f64` | Time since liftoff and step duration in seconds. |
| `flight.altitude`, `flight.radius` | `f32` | Height above the reference sphere of the current body and distance from its centre in metres. |
| `flight.radar` | `f32` | Height of the mass centre above terrain in metres. The minimum value in range is zero. A value of −1 indicates no solid surface or a position out of range. The upper limit is the higher of 10 km and the top of the atmosphere, measured from the reference sphere. |
| `flight.grounded` | `bool` | The vehicle is at rest on the ground. |
| `flight.legsDown` | `bool` | The serviceable landing legs are fully extended. False if no leg can operate. |
| `flight.originBody` | `usize` | ID of the body at the mission origin. This ID stays the same when the reference body changes. |
| `flight.referenceBody` | `usize` | ID of the current reference body. For example, compare it with `bodyId("LYRA")`. |
| `flight.orbitFloor` | `f32` | Upper limit of terrain or air in metres above the reference radius. Keep periapsis above this altitude. |
| `flight.orbitCeiling` | `f32` | Limit of the inner gravity region in metres above the reference radius. Keep apoapsis below this altitude. |
| `flight.lateral` | `f32` | Speed across the selected course in m/s. The positive direction is the cross product of `up` and `courseDirection`. |
| `flight.vertical`, `flight.horizontal`, `flight.circular` | `f32` | Outward speed, speed along the selected course and circular speed in m/s. |
| `flight.targetId` | `u64` | Launch ID of the selected vehicle. Zero for all other targets. |
| `flight.targetBody` | `usize` | ID of the target body. Use `bodyId("LOOM")` for Loom. Use the planet ID for a stellar point and the moon ID for a lunar point. Zero for a vehicle or no target. |
| `flight.targetPoint` | `u32` | Lagrange point number from 1 to 5. Zero for all other targets. |
| `flight.relativePosition` | `Vec` | Target position minus own position in metres. |
| `flight.relativeVelocity` | `Vec` | Target velocity minus own velocity in m/s. |
| `flight.closingSpeed` | `f64` | Rate of decrease of range in m/s. Positive during approach. Zero at zero range. |
| `flight.rcsEnabled`, `flight.rcsBlocks` | `bool`, `i32` | RCS switch position and number of attached blocks. |
| `flight.monopropellant` | `f64` | Remaining monopropellant in all attached tanks in kg. |
| `flight.mass`, `flight.thrust`, `flight.exhaust` | `f64` | Mass in kg, available liquid thrust in N and effective exhaust speed in m/s. |
| `flight.time` | `f64` | Seconds since the first stage command. This is the node clock. |
| `flight.position`, `flight.velocity` | `Vec` | Mission position and velocity relative to the centre of the first launch body in nonrotating axes. All vehicles in the fleet use this origin. Use SI units. |
| `flight.gravity` | `Vec` | Gravitational acceleration in m/s². Local flight uses the acceleration in the surface frame. On Anvil this includes centrifugal and Coriolis acceleration. Solar flight uses the acceleration relative to the mission origin. |
| `flight.forward`, `flight.right`, `flight.dorsal` | `Vec` | Pod axes +Y, +X and +Z in the planet frame. |
| `flight.up`, `flight.courseDirection` | `Vec` | Local vertical and horizontal course unit vectors. |
| `flight.angularVelocity`, `flight.inertia` | `Vec` | Body rates in rad/s and the diagonal moments of inertia in kg m². |
| `flight.periapsis`, `flight.apoapsis` | `f32` | Apsis heights in metres. An open trajectory has an apoapsis of −1. |
| `flight.engine`, `flight.hasFuel` | `i32`, `bool` | Index of the active liquid engine on the center stack, or the first active side engine if the center engine is off. The index is −1 if no liquid engine is active. The flag is true if any active liquid engine has all required propellants. Before the first command, the game uses the engines in the first group. |
| `flight.stage`, `flight.next` | `u32` | Last stage activated and next stage with attached parts. Zero means no stage. |
| `flight.actions` | `u32` | Bit mask for the next stage. Test the bits `actionIgnite`, `actionRelease` and `actionDeploy`. |
| `flight.canStage` | `bool` | The next stage exists and meets the parachute deployment limits. |
| `flight.partCount` | `i32` | Number of parts at launch. Indices stay the same after separation. |
| `e -> kind`, `e -> stage` | `u32` | Event type and last stage activated when the source became empty. |
| `e -> part`, `e -> engine` | `i32` | Source and engine indices. A solid motor supplies its own fuel. A monopropellant tank gives −1 for the engine. |

If both `flight.targetId` and `flight.targetBody` are zero, there is no target. All three readings are zero without a target. Both vectors use the same inertial axes as `flight.position`. The vehicle and target use the same mission time. Use `mag(&flight.relativePosition)` for range and `mag(&flight.relativeVelocity)` for relative speed. The relative velocity ring on the attitude indicator points along your velocity minus the target velocity. This is the negative of `flight.relativeVelocity`. The **V** key changes the display and the holds. Script values keep the same axes and sign.

Read `flight.powered` before you issue commands. Power events follow
fuel events and precede node events. During an outage, scripts can
read data, log messages and deploy arrays. The vehicle rejects other
control commands and node edits. Commands expire at the end of the step.

The fields `batteryWh`, `capacityWh`, `loadW`, `generatorW` and `solarW` use `f32`. Use `generatorW + solarW - loadW` for the net power in W.
On `flight`, they give the charge, capacity, demand and mean generation
for the last interval. On `PartInfo`, they give the charge, capacity,
demand and rated panel output of one part.

For an intact folding solar array or radiator wing on the controlled
vehicle, `deployable` is true. Stock radiator wings have zero `solarW`. Read `deployRequested` for the target position and `extension`
for the actual position. The latter is an `f32` from 0 (folded) to
1 (fully open). The pilot can change the target between callbacks.

Use `readPart(i, &info)` to copy the current data for one part into a `PartInfo` variable. Use this call in place of `flight.parts[i]` in older scripts. The index must be less than `flight.partCount as usize`. An invalid index causes a script fault. The copy stays in the memory of the script. Call the function again to get new data.

Use `readPart(e -> part as usize, &info)` to identify a source. The `kind` field gives the catalog index at launch. A saved flight keeps this value when you load it. The stock indices have names such as `tank`, `longTank` and `solid`. Custom indices can change when you install more parts. Use the `features` field to check a capability. For example, `(p.features & storesFuel) != 0i32` identifies a liquid fuel tank. See the [part guide](parts.md). The `row` field identifies the assembly row. Each copy has a separate part index. For an engine, the `engine` field gives its own index. For a shared tank, it identifies one connected engine. When oxidizer runs out, the tank can report a different engine that uses only fuel. The value is −1 for parts without an engine. Read the remaining mass of each propellant with these fields.

| PartInfo field | Type | Value |
|---|---|---|
| `fuel` | `f64` | Fuel, solid propellant or monopropellant in kg. |
| `oxidizer` | `f64` | Oxidizer in kg. Add this to `fuel` to get the total propellant mass. |
| `tankFuelPercent` | `u32` | Fuel capacity as a percentage of the total liquid capacity at launch. |
| `engineFuelPercent` | `u32` | Fuel as a percentage of liquid engine mass flow. A value of 100 means fuel only. |
| `supplied` | `bool` | True for an engine with all required propellants. Check `lit` separately. |

The `activation` field gives the ignition stage for a fuel source or engine. For a parachute it gives the deployment stage. The `release` field gives the separation stage. Zero means no assignment. The release number gives the first assigned stage that disconnects this part from the pod. It includes all decouplers on the path to the pod. Use `sideCoupler` to identify a stock side decoupler. The `lit` flag records engine ignition. The `attached` flag identifies parts of the controlled vehicle.

Before you advance a stage, compare `e -> stage` with `flight.stage`. If they differ, an earlier handler has already changed the stage. For automatic staging, ignore events from `storesMono` tanks. Check the source contents and the `supplied` flag on its engine. An engine can stop with unused fuel or oxidizer in the release group.

For an engine, read `PartInfo.gimbalLimit` in radians as `f64`. Read `thrust` in N, `exhaust` in m/s, `slewRate` in rad/s and the last power fraction `power` as `f32`. The remaining `fuel` in kg and the vehicle totals `flight.mass`, `flight.thrust` and `flight.exhaust` use `f64`. The `x` and `z` components of `gimbal` and `gimbalTarget` give actual and requested angles as fractions of the limit. The `position` and `axis` fields give the offset from the mass center and the thrust direction in body axes.

## Script queries

Each query returns its result to the calling function. You can use local variables and loops. The simulation clock and the input measurements stay the same throughout the call. The game completes the current handler before it starts the next handler of this script. Other scripts can run during the call.

Each script has an allowance of 32 predictions during initialization and 32 more per simulation step. All callbacks in a step share the allowance. Each landing reading, orbit forecast, turn estimate or prediction for a current or future node uses one prediction. A past node returns its stored data immediately. An absent node gives a false result immediately. Use `nodeId` to check node identity without a prediction. A request over the limit causes a **QUERY LIMIT** trap.

Commands still apply after the conflict check. Events report changes to the vehicle or its plan. A query does not require an event subscription.

## Landing instruments

Use the same prediction as the [flight display](player-guide.md#use-the-landing-instruments). You can leave the display closed. Each call uses one prediction.

```crust
var watch: u64 = 0u64;
fn watchLanding() -> unit {
    var a: LandingInfo = uninit;
    readLanding(&a);
    if a.status == LAND_READY && a.ignition < 3f32 {
        logMessage("BRAKE SOON");
        cancel(watch);
    }
}
watch = eachNthTick(6u32, watchLanding);
```

Check `status` before you use the readings. The range is the same as for `flight.radar`. The two vectors use axes fixed to the rotating body. All other measurements use `f32`.

| Field | Meaning |
| --- | --- |
| `velocity`, `vertical`, `east`, `north` | Surface velocity and signed components in m/s. Up is positive. |
| `clearance`, `slope` | Estimated radial clearance in m and slope under the mass centre in degrees. The estimate uses the local plane for the hull and samples the terrain below each extended foot. |
| `impactTime`, `impact`, `impactSlope` | Coast time in s, ground position from the body centre in m and slope in degrees. Use the vector and angle only if the time is nonnegative. |
| `inAir` | True below the atmosphere limit. The prediction excludes aerodynamic forces. |
| `requiredThrust`, `throttle` | Vertical force in N and fraction of available thrust to stop over the estimated height. A fraction above one indicates excess demand. |
| `stoppingDistance`, `ignition` | Full thrust stopping distance in m and time to ignition in s. Use the countdown only for `LAND_READY`. |

`LAND_UNAVAILABLE` indicates a wreck or no radar return. `LAND_IDLE` gives surface readings only. During descent, a negative time, distance or throttle indicates no estimate. The coast search samples up to 40 intervals over at most 120 s. It keeps the current clearance offset. It can miss narrow ridges. It excludes structures, other vehicles, thrust and drag.

`LAND_READY` assumes upright thrust, constant mass and constant effective vertical acceleration. The estimate uses the smaller of current clearance and the vertical fall to predicted impact. It limits the burn to the first engine fuel cutoff. It excludes turn time and lateral braking. `LAND_LATE` indicates insufficient height. `LAND_LOW_THRUST` indicates insufficient acceleration. `LAND_LOW_FUEL` indicates insufficient burn time. `LAND_NO_DRIVE` indicates no active engine, individual throttle control or active boosters. `LAND_NO_PASS` indicates no impact estimate or outward effective acceleration.

## Orbit forecasts

Call `forecast(epoch, burn, &impulse, &result)`. Give the sample time and burn time as absolute flight times in `f64` seconds. Use zero for an immediate burn. Supply an inertial `Vec` in m/s. Use a zero vector for a coast. The impulse must be at most 100000 m/s. The sample time must be positive and at or after the burn.

```crust
fn checkPath() -> unit {
    var impulse: Vec = make Vec { x: 1f64, y: 0f64, z: 0f64 };
    var result: OrbitForecast = uninit;
    forecast(flight.time + 300f64, flight.time + 60f64, &impulse, &result);
    if result.valid && result.targetValid {
        var gap: Vec = uninit;
        combine(&gap, &result.targetPosition, 1f64, &result.position, -1f64);
        if mag(&gap) < 100f64 { logMessage("CLOSE PASS"); }
    }
}
wakeAfter(1u64, checkPath);
```

The forecast uses the [Vesper gravity model](forecast.md#use-the-vesper-system) for vacuum flight. Positions and velocities stay relative to the mission origin through a change of gravity region. A crossing of the terrain limit or an entry into an atmosphere ends the forecast. The calculation excludes planned nodes, pending controls and collisions between vehicles. The impulse applies only to the requesting vehicle.

Read these fields from the `OrbitForecast` result.

| Fields | Meaning |
| --- | --- |
| `epoch` | Requested sample time. |
| `targetId`, `targetBody`, `targetPoint` | Target at the time of the request. Compare all three fields with the flight readings. |
| `valid` | The coast and the hypothetical burn give a valid vehicle path. |
| `departurePosition`, `departureVelocity` | Vehicle state immediately before the impulse. |
| `position`, `velocity` | Vehicle state at the sample time. |
| `targetValid` | The selected target has a valid path to the sample time. |
| `targetPosition`, `targetVelocity` | Target state at the sample time. |

Check each flag before you use the corresponding state. The vectors use the same origin and axes as `flight.position`. Units are metres and m/s. Select a time from the current flight time through the next 730 days. The forecast stops the vehicle path at atmospheric entry or surface contact. A missing target gives a false `targetValid`.

For a body or a Lagrange point, the forecast calculates the position and velocity directly at the requested time. You can get a valid target state even if the vehicle path ends earlier. In a system with several moons, the forecast follows the [nominal point](player-guide.md#target-a-lagrange-point).

See [rendezvous.crs](../controllers/rendezvous.crs). It changes one impulse component at a time to measure the effect on arrival position. It solves for a correction along all three axes. It stops after six corrections or when the predicted position error is below 5 cm. The two maneuver nodes use the local axes at departure and arrival.

## Maneuver nodes

Use `addNode(epoch, p, n, r)`, `changeNode(id, epoch, p, n, r)` and `removeNode(id)` in a callback. Supply a `u64` ID. Supply the other arguments as `f64` values. Give an absolute future flight time and prograde, normal and radial components in m/s. The magnitude limit is 100000 m/s.

The game inserts nodes in time order. Keep a revised time between the adjacent times. An ID must exist at the time of the edit. The game applies up to four edits from one script in call order after all callbacks. Reads during the same step show the original plan. An invalid edit traps the script and cancels all its commands. Two scripts that edit the plan on the same step cause a conflict. Check the node events on the next step for the new IDs.

Use `readNodeSpec(index, &spec)` to scan nodes without a trajectory prediction. Use a zero-based `usize` index. The function returns false for an absent node. A `NodeSpec` contains the ID (`id`), time (`epoch`) and local velocity change (`deltaV`). Use the ID with `readNode` to predict the selected burn.

Call `nodeCount()` to get the number of nodes, including past nodes. Use `nodeId(index)` with a zero-based `usize`. Zero indicates an absent node. Each flight assigns a stable `u64` ID. Adding a node earlier on the path changes later indices. The IDs stay the same.

Declare `var n: NodeInfo = uninit;` and call `readNode(id, &n)`. Check the Boolean result before you use the output. A false result indicates an absent ID. Read `id`, `index`, `revision`, `epoch`, `remaining` and `deltaV`. The two times are in seconds. The velocity components are prograde, normal and radial out in m/s. If `reachable` is true, the prediction also supplies `position`, `velocity` and `inertialDeltaV` in the mission frame. The first two values give the state at the node time if the vehicle coasts through this node. The forecast includes all earlier burns. The game uses velocity and position relative to the reference body at the node to calculate the three burn axes. Use `inertialDeltaV` for steering across a change of reference body.

For a ready burn, `requiresSolar` is true if the battery needs a contribution from the panels. The forecast checks the current load from now through cutoff. It includes the coasts between burns. The forecast makes no assumption about the light during that time. A vehicle in eclipse can recover before ignition. Read the node again after recovery. Check `flight.powered` before you issue commands.

Check `burnStatus` separately. A vehicle can reach the node and have insufficient fuel for the burn. Use `ignition`, `cutoff` and `fuel` only for `BURN_READY`. The two times are absolute flight times in seconds. Subtract `flight.time` from `ignition` to get the time to ignition. Subtract `ignition` from `cutoff` to get the duration. The `fuel` field for a burn gives the total mass of fuel and oxidizer in kg.

| Status | Meaning |
| --- | --- |
| `BURN_READY` | The current liquid stage can supply the velocity change. Check `requiresSolar` for the power condition. A zero change requires no thrust. |
| `BURN_NO_POWER` | The current circuit cannot supply power through the burn. The forecast stops at this node. |
| `BURN_UNREACHABLE_NODE` | The node is in the past, beyond the coast path or after a blocked maneuver. |
| `BURN_NO_ACTIVE_ENGINE`, `BURN_INSUFFICIENT_FUEL` | No active liquid engine or insufficient fuel in the connected tanks. |
| `BURN_INDIVIDUAL_THROTTLES`, `BURN_BOOSTERS_FIRING` | The common throttle cannot control all the engines. |
| `BURN_IGNITION_PASSED`, `BURN_OVERLAP` | Ignition would occur in the past or before the previous cutoff. |
| `BURN_ENTERS_AIR`, `BURN_NO_ORBIT_PLANE` | The burn reaches the atmosphere or terrain limit, or the coast has no orbital plane. |
| `BURN_STEP_LIMIT` | The burn requires more than 32,768 fuel calculation steps. |
| `BURN_FORECAST_FAILED` | The forecast could not calculate the trajectory. Check the controller log for the error. |

An event supplies `subscription`, `nodeId` and the current `index`. For a deletion, use only the ID and token. Moving a node changes the time of its pending alarms. Deletion cancels its pending alarms. An alarm that has fired stays inactive until the script registers a new alarm.

The [maneuver script](../controllers/maneuver.crs) subtracts the estimated coast turn time from the predicted ignition time. It adds 5 percent of the turn time and one second to the lead time. If the vehicle rotates, the script also checks the time for a reversal. It uses the longer estimate for the first alarm. At the alarm, it checks the node and the turn time again. It can delay the start of the turn. It keeps the inertial direction through cutoff. It measures the velocity change along this direction and subtracts the contribution of gravity. It reduces power for the final step and releases steering at cutoff. The [flight tests](../tests/game/burn.crs) compare the actual position, velocity, timing and fuel consumption with the map. They also check cancellation and a load during a burn.

## Turn time

Give each query a nonzero direction in the planet frame. Both queries return an `f64` in seconds. They issue no control commands.

| Query | Assumption |
| --- | --- |
| `estimateTurnTime(&direction)` | Keep current engine power and gimbal assignments. |
| `estimateCoastTurnTime(&direction)` | Cut liquid thrust before the turn. Solid motors keep their thrust. |

Use the coast query before a maneuver. Check for a negative result before you set an alarm. A result of −1 means that the available torque cannot balance the thrust or that the prediction reached its step limit. A result of zero means that the vehicle is already aligned and stable.

The estimate includes acceleration and braking. It uses the current mass distribution, spin, wheel torque, engine geometry and gimbal speed. It assumes a rigid vehicle in free flight. Fuel consumption, changes to engine power, structural motion, air loads and contact can change the actual time. Check `pointingError(&direction)` and `mag(&flight.angularVelocity)` before ignition.

## Commands

| Call | Effect |
| --- | --- |
| `stage()` | Activate the next group from the assembly bay. Use this command in an event or periodic handler. An absent or unsafe group causes a script error. |
| `setPanel(i, extended)` | Supply a `usize` part index with `deployable` set. Use `true` to deploy or `false` to retract. An invalid target causes a script fault. |
| `setPanels(extended)` | Send the same request to each attached, intact solar array or radiator wing that can fold. Send only one request per panel per step. |
| `setLegs(extended)` | Use `true` to extend the legs and `false` to retract them. Full travel takes 1.5 s. Repeated requests in the same direction keep the legs in motion until they reach the end. Opposite requests from two scripts cause a conflict. Check the flight log for a blocked move or absent legs. |
| `pointAt(&direction)` | Turn toward a fixed vector in the planet frame and brake to a stop. |
| `trackDirection(&direction)` | Follow a moving direction. Update the vector as it changes, as in the ascent script. |
| `setAngularRate(&rate)` | Request body rates in rad/s. |
| `disarmPort()` | Cancel capture on your selected port. A locked connection stays closed. |
| `translate(right, forward, dorsal)` | Request RCS translation for one step. Use `f64` components from −1 to 1 in vehicle axes. |
| `setControls(pitch, yaw, roll)` | Request direct control fractions from −1 to 1 as `f64`. Positive pitch, yaw and roll use +X, −Z and +Y. |
| `releaseSteering()` | Release the steering command and this script's direct gimbal settings. |
| `setGimbal(i, x, y)` | Set the X and Z gimbal rotation fractions of one attached movable engine. Use `f64` from −1 to 1. The game limits the pair to the unit disk. |
| `setThrottle(i, power)` | Set one attached liquid engine to an `f32` fraction from 0 to 1. Use a `usize` part index. |
| `logMessage("TEXT")` | Add one flight log entry per step. Use 1 to 23 printable ASCII characters. |
| `throttle(power)` | Set liquid engine power. Use an `f32` from 0 to 1. |
| `cutoff()` | Request zero throttle and switch this script off. |
| `disengage()` | Switch this script off and keep the current throttle. |

Press **R** to arm the jets. The pilot controls this switch. Check `flight.rcsEnabled`, `flight.rcsBlocks` and `flight.monopropellant` before you request translation. For example, call `translate(0f64, 0.5f64, 0f64)` each step for half thrust toward the nose. A vector with a magnitude greater than one keeps its direction at full thrust. A manual translation command has priority over the script vector for that step. The script can still steer.

Request each control at most once per step. All vehicle steering commands share one control. Each engine has separate controls for power and gimbal angle. A direct gimbal setting removes the engine from automatic steering allocation. A main throttle request resets the individual power settings. The same script can set individual power in the same step. Before a stop command, you can log a message and disarm the port. Omit other control requests. The pilot gives the first stage command.

A `Vec` has three `f64` fields, `x`, `y` and `z`. Use `pointingError(&direction)` to get the angle from the nose in radians. Use `dot(&a, &b)`, `mag(&a)` and `combine(&out, &a, k, &b, m)` for the dot product, length and weighted sum `k*a + m*b`. Use `sin`, `cos`, `exp`, `sqrt64` and `angle64(y, x)` with `f64` arguments. Use `sqrt` and `atan2(y, x)` for `f32`.

## Simultaneous commands

The game collects the commands from all scripts before it changes the vehicle. It compares steering requests, translation vectors, main throttle, landing gear, each folding panel and each engine command. Equal values are compatible. A main throttle request conflicts with a different power request for any engine. Scripts can control different engines independently. A cutoff requests zero throttle. All requests for the next stage refer to the same group. The game activates that group once.

If two scripts request different values for the same control, both show **Conflict**. The game discards all commands from each script in the conflict. For example, if one script requests separation and 40 percent throttle and another requests 80 percent throttle, the game rejects the separation and both throttle commands. A third script can still steer. Press the number key of one of the stopped scripts to start its callbacks again.

The game applies the accepted stage command first. It then applies steering and throttle. A stage change clears the old steering target.

When you switch a script off or it calls `disengage()`, the main throttle stays at its current setting. The game releases that script's individual engine throttle and gimbal commands. If a conflict or trap stops the last script that controlled the main throttle, the game sets the main throttle to zero.

## Errors

Move the pointer over a failed script to see its diagnostic. The console gives the full message. A load or compilation error prevents that script from starting. Press **Alt+F7** to load a corrected file.

A trap, an invalid command or an exhausted poll allowance gives the script the status **Trapped**. The game discards all its commands for this step before it checks for conflicts. This includes commands from earlier handlers in the step. The game destroys the instance. Use **Reload** to create a new instance. Other scripts and the simulation continue at the selected speed. Retry starts a new flight.

The instance has a 64 KiB arena and 64 call frames. Initialization has an allowance of 8,192 polls. All handlers of one script share 2,048 polls per step. The JIT polls at function entries, backward branches and after imports. Each turn estimate uses 256 additional polls. The poll allowance gives no time guarantee.

## Host contract and verification

The game owns the controllers. The host reads the selected files. The Crust task pool compiles changed scripts in parallel. At pad entry, each script has a separate initialization task. At each step, one task runs all callbacks for one script in sequence. The task can resume on another worker during a query. Keep persistent data in the script instance.

The host waits for all script tasks before it checks commands or releases an instance. The physics state and saved vehicle contain no JIT handles. The host retains the compiled module, source and callback data for the required lifetimes. It destroys the instance before it releases the module. Each script arena has an additional 4,096 bytes of private padding. Host transfers stay within the logical size.

The build embeds the interface, telemetry records and stage constants. The host and script use the same record declarations. The adapter checks input sizes and alignments. It writes the named inputs again before each handler. A script can change its input bytes through an alias. The host checks requests against its own measurements.

The adapter compiles separately with the pinned Crust API. Keep the typed dispatchers at the start of the interface. The JIT searches by name and argument count on each start. The dispatcher calls the opaque function value with a checked signature. A function value belongs to its module. Rebuild the adapter with the library when the API changes.

Run `make test` in the source tree with the supplied ascent program. The test runs eight copies of the event order program. Each copy must process both empty fuel sources in order. All eight copies must request the same stage and throttle. The vehicle must advance by one stage. Run `make smoke` with a display. For the JIT tests, run `make -C crust check-script`. For the proofs and emitter checks, run `make -C crust check-script-proof` with Lean.

The [ascent test](../tests/game/controllers.crs) checks the steps for booster release, core separation and engine cutoff. The upper engine must start at full throttle on the step that releases the core. After cutoff, compare both apsides with the [reference orbit](../tests/game/smoke.crs) to within 1 m.

### Controller measurements before the change in planet size

The comparison used the preset vehicle with integral booster mounts and full initial throttle. On the 0° and 30° courses, the script and the native reference gave the same throttle, attitude commands and body count at each step.

Before the change to the Crust task pool, a test on Linux x86-64 used 101 preset flights after two warm-up flights. Each flight supplied eleven consecutive batches of 600 ticks with exhaust simulation. Compilation and initialization were outside the timed interval.

| Controller | Median per batch | 95th percentile |
| --- | ---: | ---: |
| Native reference | 1.574 ms | 2.187 ms |
| Crust script | 1.704 ms | 2.224 ms |

The median increase of 0.130 ms was below the 1 ms target. A separate set of 101 compilations took 56 µs at the median and 64 µs at the 95th percentile. A Valgrind allocation trace recorded no heap allocations during the 7,500-step replay.

### JIT integration notes

Use `crust_script_input` for the offsets of `flight` and `incoming`. Reserve any additional transfer space from `crust_script_data_start`. Install the poll function and write the inputs before `crust_script_initialize`. Only `CRUST_SCRIPT_DONE` permits publication. The JIT rejects a second initialization. At the poll after a prediction request, the JIT returns `CRUST_SCRIPT_YIELDED`. Keep the script instance, dispatch position and pending commands. Release all borrowed views before the import returns. Use the script arena offset to write the result. Call `crust_script_resume` with the same simulation state. A yield from poll exhaustion terminates the script.

When several scripts are ready, the task returns the worker to the pool at a query. A single script task can continue on its worker. The game finishes all queries before it advances physics or saves the mission.

Use `crust_script_start` with `dispatch` for a periodic call or `dispatchEvent` for an event. Supply one handler value. The event dispatcher passes the address of the event copy in the script arena. A rejected import traps at its call site. Use `in_interface` on the error or result to select the source for the byte offset. The host retains both sources for diagnostics. Keep the raw API records in the separate adapter. The game has a function named `length` that conflicts with an API parameter. The ownership checker also rejects the exposed pointers in the raw result and binding records.

The initial dispatch test used Crust `6f7c722` and 1,000 script helpers. The median for 600 calls was 21.6 µs with the dispatcher first in the interface. It was 1,325.8 µs with the dispatcher last in the script. Crust `a5c9421` added direct calls for named imports. The flight comparison above used that revision.
