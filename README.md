# Apsides

Build a rocket in the assembly bay. Launch it from Lyra. Use the map to check the flight path. Bring the crew pod back with a parachute.

## Start the demo

Use Linux on x86-64. Use a Vulkan 1.2 driver with 32-bit float controls. The display must support an RGBA8 or BGRA8 UNORM surface.

For the binary package, extract the archive. Run `./apsides` in the package directory.

For a source build, install Git, GCC, GNU Make, binutils, Python 3, libffi development files, CMake, Ninja and the Vulkan loader. Install the [SDL3 build dependencies](https://wiki.libsdl.org/SDL3/README-linux) for your display system. Run this command in the repository root.

```sh
make run
```

The build initializes the Crust and SDL3 submodules. It builds the Crust seed and the local SDL3 library. Set `JOBS` to change the number of SDL build jobs. The default is eight.

After you pull changes, run `git submodule update --init` before you build. This command selects the compiler and SDL3 versions for this revision.

On Wayland, use `wayland-scanner` 1.26.0 for a build without XML warnings. Version 1.22.0 generates the code but reports the `deprecated-since` and `frozen` attributes as unknown.

Resize the window or press **F11** to switch to full screen. The scene fills the display area. The controls stay at the edges of the window. A wider window shows more of the scene on each side. A taller window shows more above and below the vehicle.

Vulkan uses vertical synchronization (FIFO). The game limits the frame rate to the refresh rate of the display that contains the window. If the display specifies no refresh rate, the game uses a limit of 60 FPS.

## First flight

1. Keep the preset vehicle and its `ascent.crs` program. Press **]** twice to set a 30° inclination.
2. Press **Enter** to move the vehicle to the pad. Drag with the right mouse button to look around the rocket.
3. Press **Space** or click **Ignite**. Check that the mission clock starts and the altitude increases.
4. Press **M** to see the map. Press **.** three times for 10× time acceleration.
5. Watch the booster release and the stage separation. Guidance cuts the engine when the periapsis exceeds 24.5 km.
6. Check the lowest point (PE) and the highest point (AP). Keep PE above the atmosphere at 18 km.
7. Press **Esc** to pause. Rotate the map to compare the orbit with the equator. Press **Esc** again to continue.
8. Press **/** for normal speed. Press **M** to see the rocket.

Above 18 km, the cyan line shows the coast from the current position and velocity. During thrust, **COAST IF CUT** shows the path for immediate engine cutoff. The line ends at **AIR** at the first contact with the atmosphere. **AIR IN S** gives the time to contact in seconds. The line disappears at entry.

The blue dashed lines show the coast paths of released stages. A small amber dot marks the first contact with the atmosphere. In the atmosphere, only the stage marker stays on the map. The thin blue circle shows the top of the atmosphere. The gold dashed line shows the equatorial plane. The parts of a path behind Lyra are dark.

A coral ring marked **CA** shows the closest approach for the next pair of coasting bodies. **CLOSE PASS** shows the body numbers. Body 0 is the active vehicle. The numbers beside the stage markers identify the other bodies. Read the times to entry, closest approach and exit in seconds. **MIN M** gives the minimum distance between the centers of mass in meters.

The search covers up to two hours of coast above the atmosphere. The warning distance is at least 25 m. It increases for large vehicles. The clock uses individual physics ticks throughout a close pass. The bodies can pass through each other without damage.

Press **.** to increase the time multiplier and **,** to decrease it. Press **/** to return to 1×. At 2×, the game requests 120 physics ticks per second. Each tick still advances the simulation by 1/60 s. The same rule applies if only a released stage needs physics.

A **red multiplier** shows the rate achieved when the last update fell short. The selected rate stays in effect. The game tries to reach it again on the next frame. Pause to check the selected rate.

For a long coast, cut thrust and release attitude hold. Keep the active vehicle at low spin. The game can advance directly along the orbits when all bodies in flight can coast and turn freely. At 1,000× and above, the update ends when a coast changes to detailed flight. For a predicted close pass, it ends just before entry. The next update uses the same selected rate. Reduce the rate before a maneuver or landing.

## Assign flight scripts

The preset uses [ascent.crs](controllers/ascent.crs) for guidance and staging. To try two independent scripts, use [staging.crs](controllers/staging.crs) for separation and [soft-start.crs](controllers/custom/soft-start.crs) for throttle. The second script increases the throttle from half to full in two seconds and then switches itself off.

1. Put your own `.crs` files in `controllers/` or its subdirectories.
2. In the bay, press **G** or click **Script**. Click a folder to open it.
3. Highlight a file. Press **Space** or click **Add** to assign it. Use **Remove** to remove an assignment. The picker shows the number of each assigned script.
4. Press **Enter** to apply the list or **Esc** to cancel. To use one file alone, highlight it and click **Use only** before you edit the list. Press **Shift+G** for manual control.

Assign up to eight scripts. On the pad, in flight or on the map, press **1** to **8** or click a script row to switch that script on or off. Each script has private data. The game calls its handlers only while the script is on.

If scripts request different values for one control in the same step, the game rejects all commands from those scripts and shows **Conflict**. You can switch them on again. A trap disables the failed script for the rest of the flight. The other scripts continue.

To edit a script, highlight it in the picker and press **E** or click **Edit**. In CrVim, press **i** to insert text and **Esc** to return to Normal mode. Type `:wq` and press **Enter** to save and return to the picker. Use `:q!` to discard unsaved changes.

CrVim highlights Crust syntax as you type. Press **F1** or enter `:help` for the [editor manual](docs/flight-controllers.md#edit-a-script-in-the-bay). Press **1** for Vim controls, **2** for Crust syntax or **3** for the flight API. Press **q** to return to your script.

The game reloads an assigned script when you close CrVim after a save. If you use an external editor, return to the bay to load changes. Retry starts fresh instances of the same revisions. See the [flight controller guide](docs/flight-controllers.md) for `eachNthTick`, `onEvent`, measurements and commands.

## Save files

The game uses the same procedure for a vehicle and a flight script. It writes a temporary file in the destination directory and calls `fsync` on the file. It closes the file, renames it to the destination and calls `fsync` on the directory. A failure before the rename leaves the original file in place. If the directory sync fails, the new file is visible but a power failure can cause data loss. Save again.

Use a regular file that you own and can write. The game rejects symbolic links, files with multiple hard links and files with special permission bits.

## Add parts

Put Crust files in `parts/custom/` and start the game again. See the [part guide](docs/parts.md) for the registration functions and model names. Press **Page Down** in the bay to see the [example tank and kick stage](parts/custom/expedition.crs).

## Assemble a vehicle

Start at the crew pod. Add a tank and an engine for each liquid section. Put a separator between sections. Attach a parachute to the pod for recovery. The bay accepts 16 rows and 48 physical parts.

To install four boosters, do these steps.

1. Press **R** to restore the preset. Press **Backspace** three times to remove the fins, boosters and side decouplers.
2. Select **Side Decoup.** on the first page. Point at the large tank on the lower stage.
3. Press **X** until the indicator shows **4X**. Use **T** to turn the group in 15° steps. Move the pointer up or down to select one of five heights.
4. Click the tank. Select **Booster** and click one of the four side decouplers. The editor installs a booster on each decoupler. You can also press **6** while the decoupler row is selected.
5. Check the top view and the thrust-to-weight ratio (TWR). A red preview shows an invalid position. An empty side decoupler prevents launch.
6. Press **Enter** to go to the pad. Press **Space** to launch.

You can attach a side decoupler to any cylindrical part. Fit one cylinder to its outer face. You can then install another side decoupler on that cylinder. To try two side tanks with two outer boosters, press **C**, **2**, **3**, **9**, **1**, **9**, **6** on the first page.

To cover a side tank, press **Page Down**. Select **Nose Cone** for a centered tip or **Flush Cone** for a straight inner edge. Click the tank. The base fits the tank diameter, and each matching tank gets a cone. Select the flush cone and press **Q** or **E** to turn it around the tank. Hold **Shift** for 15° steps. The bottom of the tank stays free for an engine.

Each row represents one group. The number in the vehicle list gives the total number of copies. On a side branch, **X** changes the number of copies on each parent. For example, two decouplers on each of three tanks give six decouplers. Turn or move the parent to move all attached parts. The editor rejects an overlap on any copy.

Side tanks supply the liquid engine in their section. The engine first takes equal quantities from the attached copies of the outer tank group. To give each tank its own engine, select the engine and click the side tank. Use **Esc** to clear the selection before you add a part to the center stack with a number key.

| In the assembly bay | Action |
| --- | --- |
| Hold Tab | Show part data, height, mass center, top view, thrust, fuel and camera controls |
| Move the pointer over a part in the list on the left | Show the data for that part |
| Click a part in the list on the left | Start a placement preview |
| Click a part on the rocket during placement | Attach to a side decoupler, install a surface part or insert a cylinder below the selected part |
| Click empty space in the bay during placement | Add an axial part to the bottom |
| Page Up or Page Down, arrows above the list, or wheel over the list | Change the page of parts. |
| 1 through 9 | Add the specified part on the current page. For a side part, select its parent first. With no selection, a side decoupler goes on the last center tank. |
| Click the rocket or a row in the vehicle list | Select a part or group |
| X or Shift+X | Cycle forward or backward through 1, 2, 3, 4, 6 and 8 copies. For an installed group, the editor skips counts that do not fit. |
| Q or E | Turn a radial group by 90°. Hold Shift for 15° steps. |
| T | Turn the radial preview or selected group by 15° |
| M | Move the selection. Click the new attachment point. |
| Delete or the X that appears when you point at a row | Remove the part or group. The editor also removes all groups attached to that part. |
| Backspace | Remove the last row |
| Ctrl+Z or U | Undo an edit |
| Esc | Cancel placement or clear the selection. With no selection, exit. |
| Right drag, middle drag, wheel | Rotate, move the view vertically or zoom |
| [ or ] | Change the guided launch direction in steps of 15°. Zero is east. Positive angles turn north. |
| C or R | Start a new vehicle or restore the preset |
| S or L | Save or load the vehicle, mounts, stage assignments, script paths and launch direction in the SDL preferences directory |
| V | Switch between the vehicle list and the stage list |
| G or Shift+G | Open the script picker or select manual control |
| Enter or Space | Move the vehicle to the launch pad |

## Set the stages

Press **V**. The first column gives the activation order. One command activates all actions with the same number. **Row** refers to the vehicle list. Select an action to highlight its part. Use **<** and **>** above the list to change pages.

* **Earlier** and **Later** move the selected action into the adjacent group.
* **Split** puts the action in a new group after the current group.
* **Off** removes the action from the sequence. **On** puts it in a new group at the end.
* **< Stage** and **Stage >** exchange complete groups. **Reset** restores automatic assignments.

For example, select **Fire Apogee** on the preset and click **Split**. The separator now operates one command before the upper engine starts. To try the sequence manually, press **Shift+G**, then **Enter**. Use **Space** for each group. Each booster has an ignition action. Each side decoupler has a release action. The automatic sequence releases outer branches first. You can change the order for each copy. An inner decoupler releases all the parts that remain attached to it.

After a manual stage edit, new rows start with their actions off. New copies use the stage settings of the first copy on that parent. The editor removes empty groups and keeps the remaining groups in order. **U** undoes an edit.

## Fly the vehicle

The controls use the vehicle axes. The camera moves independently. The attitude indicator shows the sky in blue and the ground in orange. The amber mark at the center shows the nose direction. The green circle shows the direction of travel. If the velocity points behind the vehicle, a red cross shows the opposite direction. The pink mark shows the guidance target.

| In flight | Action |
| --- | --- |
| W or S | Pitch down or up |
| A or D | Yaw left or right. At launch, D turns the nose east. |
| Q or E | Roll left or right |
| Left Shift or Left Ctrl | Increase or decrease liquid engine throttle |
| X or Z | Cut liquid thrust or set full throttle |
| Space or the stage button | Activate the next numbered group |
| T | Switch the stability assist system (SAS) on or off. SAS holds the attitude when you release the steering keys. |
| Hold F | Temporarily reverse the SAS setting during manual flight |
| Click Prograde or Retrograde | Point along or against the velocity vector. Click again to release the hold. |
| 1 to 8 | Switch one script on or off |
| G | Switch all active scripts off. If all scripts are off, switch on all available scripts. |
| M | Switch between the vehicle and the orbital map |
| Hold Tab | Show flight data and key controls. On the map, also show the color key. |
| Right drag or mouse wheel | Rotate the view or change the zoom |
| , or . | Select a time multiplier from 1× to 1,000,000× |
| / | Return to normal speed |
| Esc | Pause or resume |
| R or B while paused or after touchdown | Return to the pad with full tanks or return to the bay |
| F11 | Switch between full screen and a window |

The vehicle stays on the pad until you press **Space** or click the stage button. You can set the throttle and select guidance before ignition. The engines use no fuel before ignition. The bay shows the first group’s TWR in amber if it is 1 or less. If thrust is too low after ignition, increase the throttle or activate more engines. The mission clock starts at liftoff.

Each engine has its own exhaust plume. The liquid engines have blue flames. The solid boosters have orange flames and emit sparks. Smoke spreads across the pad and becomes thinner as air density decreases. The engines produce no smoke above 18 km.

The first stage command keeps your program selection. Steering, throttle changes, SAS selection and subsequent manual stage commands cancel automatic control. Solid motors burn until the fuel is gone. A released booster continues to fly. Each separator releases all parts below it. Liquid engines use the current throttle setting. The game skips actions for released parts. An unsafe parachute blocks its entire group. Reduce speed and altitude before you try again.

For a short recovery flight, press **C**, **8**, **1**, **3** in the bay. Keep manual control. Press **Enter**, then **Space**. Press **X** after five seconds. Press **Space** near the top of the flight. Deploy the parachute at or below 6 km and 290 m/s. Keep touchdown speed below 11 m/s.

## Standalone orbit forecast

Run `make forecast` to build the Crust command line client and run the [two-vessel mission](docs/flight-design.md#reference-mission). The client and the orbital map share the two-body forecast code. The client requires the Crust toolchain. It runs without a display, SDL or Vulkan. Run `make test-forecast` to check the simulation with one and two workers.

```sh
./build/forecast 1570 1571 2000
./build/forecast --stop --alarm 15 2000
./build/forecast --pair 6e10 200000 630000 10 400000 0 0 0 447.213595499958 0 -400000 0 0 0 -424.26406871192853 0 3000
```

The first command extends one forecast to three successive times in seconds. Both crossings of the 10 m threshold occur between 1,570 s and 1,571 s. The second command stops at the first event. Here the alarm occurs before the approach. The third command supplies two lunar orbits. A reaches the outer boundary at 2,640.759763 s. B continues to 3,000 s.

Use `--help` for the order of the arguments. Give `--pair` the gravitational parameter in m³/s², the inner hazard radius, the outer radius and the encounter distance in meters. Then give each vessel's position in meters and velocity in m/s. Use three components per vector in nonrotating axes relative to the same body. Both orbits must be bound ellipses with nonzero angular momentum.

The client reports the position and velocity of B relative to A. Vessels pass through each other. Each path ends at the first radial boundary. The hazard radius represents the upper limit of terrain or atmosphere, including vessel clearance. The outer radius limits the two-body solution. This experiment supplies no clearance for game time warp.

### Coast near a Lagrange point

Use `--lagrange point dx dy dz vx vy vz` to fly one vessel in the [planet and moon experiment](docs/flight-design.md#adaptive-coast-test). Select a point from 1 to 5. Give the position offset from that point in meters and the velocity in m/s. Both vectors use axes that turn with the pair. The positive x axis points from the planet to the moon. The positive z axis follows the orbital angular momentum.

```sh
./build/forecast --lagrange 1 1200 0 0 0 0 0 0 86400
./build/forecast --lagrange 4 1200 0 0 0 0 0 0 86400
./build/forecast --lagrange 4 0 0 0 0 0 3 --alarm 3600 86400
./build/forecast --lagrange 1 0 0 0 500 90 0 86400
```

The first two flights start 1,200 m from L1 and L4. Compare their positions after one day. The third flight starts at L4 with a velocity of 3 m/s out of the orbital plane. The last flight reaches the moon after approximately 3,418.895 s.

The client gives the position relative to the center of mass of the pair and the velocity in the rotating axes. A surface crossing or an exit at 18,000 km from the center ends the forecast. Use `--stop` before `--lagrange` to stop at an earlier alarm. The last line gives the counts of accepted steps, rejected steps and force evaluations.

### Add moons to the forecast

Use `--moon distance phase inclination mu surface inner outer` once for each additional moon. Moon 1 is the original moon at 12,000 km. Add the other moons in order of increasing distance.

| Input | Unit | Meaning |
| --- | --- | --- |
| `distance` | m | Radius of the circular orbit about the center of mass of all interior bodies |
| `phase`, `inclination` | rad | Initial angle in the orbit plane and tilt about the x axis |
| `mu` | m³/s² | Gravitational parameter of the moon |
| `surface`, `inner`, `outer` | m | Surface radius and the two limits of the gravity correction |

Keep the three radii in increasing order. The client rejects orbits if the gravity corrections can overlap. Use `--state` for position and velocity in nonrotating axes about the center of mass of the complete system. Use meters and m/s. The outer limit of a local flight is 1.5 times the last orbit radius.

```sh
./build/forecast --moon 24e6 0 .2 6e10 200000 630000 1620000 --state 11700000 0 0 2000 340 70 10000
./build/forecast --moon 24e6 0 0 6e10 200000 630000 1620000 --lagrange 1 0 0 0 0 0 0 --drift 2000 5000
./build/forecast --moon 24e6 0 .2 6e10 200000 630000 1620000 --reference 2 --lagrange 1 0 0 0 0 0 0 --script examples/forecast/station.crs 20000
```

The first flight reaches moon 2 at 6,064.195 s. The second flight starts at the nominal L1 of moon 1. The outer moon causes a drift of 2 km in 4,553.378 s. The last flight uses the rotating axes of moon 2 for the start, the drift event and the script command.

Use `--reference N` to select the moon for `--lagrange`. The default is 1. Combine the masses of all bodies inside orbit N to calculate the nominal point. The x axis points from their center of mass to moon N. The origin is the center of mass of this group and moon N. Other moons can cause drift even at zero initial offset.

### Fly between planets

Use `--transfer cutoff` with a cutoff time in seconds after ignition. The [transfer experiment](docs/flight-design.md#solar-system-experiment) uses one star and three planets. Each planet has the same moon catalog with a different orientation. The vessel starts 200 km above planet 1. The forecast checks all three systems and the star.

```sh
./build/forecast --transfer 83.983333333333 2600000
./build/forecast --transfer 84 100000 2000000 2600000
./build/forecast --moon 24e6 0 .2 6e10 200000 630000 1620000 --transfer 84.9 3000000
```

The first flight hits planet 2. One more tick of thrust at 60 Hz gives a flyby. The last flight hits moon 2 of planet 2. Each line gives time since ignition and the relative state in nonrotating axes. Use the system center for cutoff, entry and exit. Use the body center for surface contact. During stellar cruise the origin is the star.

`BodyEntry` and `BodyExit` mark the inner gravity boundary of a planet (`body=0`) or a moon. A coast inside this boundary uses a direct Kepler solution through the first exit, contact or command. With cutoff at 84 s, check that `evaluations` stays at 72 until `BodyExit` at 776.874 s.

Run `make bench-forecast` to repeat the [fleet experiment](docs/flight-design.md#fleet-experiment). It compares independent forecasts with the extra cost of encounter searches. Run `make bench-planning` for the [1, 7, 30 and 90 day forecasts](docs/flight-design.md#maneuver-planning-over-days-and-months).

### Define a world and a flight plan

Use `--star` to supply a custom world. Add each planet with its own moons. Then give the initial state, the maneuvers and the observation times. Use SI units and radians. All times are absolute seconds from the world epoch.

```sh
./build/forecast --star 3.06e16 1000000 \
  --planet 3.6e9 0 0 0 3e12 600000 1560000 3480000 60000000 \
  --planet 5.4e9 .5096 .1 1.4 2e12 410000 1000000 2000000 60000000 \
  --moon 12e6 0 .2 6e10 200000 630000 1620000 \
  --ship 0 1 6000 800000 0 0 0 1936.4916731037085 0 \
  --burn 100 200 300 0 0 3000 --impulse 200 0 0 1 \
  --burn 200 300 0 0 -300 3000 0 150 300 3000000000
```

The vessel starts in a circular orbit about planet 1. At 200 s the first burn ends. The vessel gets a 1 m/s increase in velocity along the z axis and starts the second burn. At 300 s the mass is 5,980 kg. The orbit qualifies for analytical parking. Compare `evaluations` at 300 s and 3 billion seconds. The number of force evaluations stays the same.

| Argument | Meaning |
| --- | --- |
| `--star mu radius` | Give one stellar gravitational parameter in m³/s² and a surface radius in meters. |
| `--planet orbit phase inclination yaw mu surface inner outer edge` | Give the circular orbit radius, three angles, the gravitational parameter and four radii. Phase is the orbital angle at time zero. Inclination tilts the orbit about x. Yaw turns the local axes about z. |
| `--moon distance phase inclination mu surface inner outer` | Add a [moon](#add-moons-to-the-forecast) to the last planet. A custom planet starts with zero moons. |
| `--ship time frame mass x y z vx vy vz` | Give the initial epoch, frame number, mass in kg, position in meters and velocity in m/s. |
| `--impulse time dx dy dz` | Add a velocity change in m/s without propellant consumption. |
| `--burn start stop fx fy fz exhaust` | Apply a constant force in newtons until cutoff. Give the exhaust speed in m/s. |

Use frame 0 for stellar coordinates. Number planetary systems from 1 in input order. For a planetary frame, give the state relative to the center of mass of the planet and its moons. Use nonrotating local axes. Supply a stellar state for a start outside all planetary regions. Maneuver vectors always use stellar axes.

Keep `surface < inner < outer`. The stellar transition starts at `outer` for a planet without moons. With moons, it starts at 1.5 times the outermost orbit radius. Set `edge` above this limit. The radial ranges of planetary regions must stay separate from each other and from the star.

Give commands in time order. Burns cannot overlap. Put impulses between burns, including at a common cutoff and ignition time. Keep the vehicle mass positive. A surface contact ends the flight before any command at that time. The client prints `parked_body=0` for parking about the star or the active planet. A positive number identifies a moon.

You can also add commands to the study flight after the departure burn. This correction takes the vessel clear of planet 2 through the deadline.

```sh
./build/forecast --transfer 84 --impulse 150000 0 0 100 2600000
```

See the [Crust forecast API](docs/flight-design.md#single-vessel-forecast-api) for the event order and the rules for switching propagation methods.

### Forecast a fleet

Put `--fleet meters` after the world data. Give one `--ship` for each vessel. Put the maneuvers for each ship after its initial state. Use the same initial time for all ships. Give the deadlines after the last ship.

```sh
./build/forecast --star 3.06e16 1000000 \
  --planet 3.6e9 0 0 0 3e12 600000 1560000 3480000 60000000 \
  --fleet 10 \
  --ship 0 1 1000 1559980 0 0 10 0 0 --burn 1 3 0 0 10 3000 \
  --ship 0 1 1000 1560020 0 0 -10 0 0 2 5
```

The two ships start 40 m apart on opposite sides of the planet's inner boundary. The first ship starts its burn at 1 s. The ships come within 10 m at approximately 1.5 s. Each ship changes gravity domain during the encounter. Separation increases to 10 m at approximately 2.5 s. The burn ends at 3 s.

Read the events in time order. Ship IDs start at 0 in input order. A pair event gives both IDs. A flight event gives the frame before the change. Use `--stop` before `--star` to stop at the first event. A surface contact ends the path of that ship. Other ships continue to the deadline. The [fleet cursor](docs/flight-design.md#fleet-forecast-api) reports approaches without changing the flight plans.

### Receive a drift event

Use the standalone client to measure the distance from the selected Lagrange point. The first command stops when the distance reaches 2,000 m. The second runs a [Crust correction script](examples/forecast/station.crs) for one day.

```sh
./build/forecast --stop --lagrange 1 1200 0 0 0 0 0 --drift 2000 86400
./build/forecast --lagrange 1 1200 0 0 0 0 0 --script examples/forecast/station.crs 86400
```

Select either `--drift meters` for one notification or `--script path` for a controller. Put an optional `--alarm time` after that option. For the two commands above, the first `DriftLimit` event occurs at approximately 7,699.9733 s. The script applies a velocity change at that time. The vessel returns inside 1,000 m before the next notification.

The standalone client compiles one Crust script at startup. Register one handler with `onDrift(limit, reset, handler)` at global scope. Give the handler the type `fn(*DriftEvent) -> unit`. Set both distances in meters. Use a positive limit and a smaller positive reset distance to get repeated notifications. Use zero for the reset distance to get only one notification.

The client sends the first event when the vessel reaches or exceeds the limit, including at the initial time. For repeated notifications, the vessel must return to the reset distance or closer before another outward crossing can trigger the handler. A surface crossing or system exit ends the flight and takes priority over a correction at the same time.

| `DriftEvent` fields | Value before correction |
| --- | --- |
| `moon` | Reference moon number, starting at 1 |
| `point` | Lagrange point number, 1 through 5 |
| `ticks`, `time` | Absolute time in clock units and seconds |
| `limit`, `distance` | Selected limit and actual distance in meters |
| `dx`, `dy`, `dz` | Offset from the point in rotating axes, in meters |
| `vx`, `vy`, `vz` | Relative velocity in rotating axes, in m/s |
| `radialSpeed` | Rate of change of distance in m/s, positive for outward motion |

Call `impulse(x, y, z)` at most once per callback. Give the change in rotating velocity in m/s. The client applies the change only after the handler returns successfully. A script error stops the run and discards the command. This experiment uses instantaneous impulses without fuel consumption. The game uses a separate flight controller interface.

## Simulation

The [flight and mission requirements](docs/flight-requirements.md) describe proposed capabilities and acceptance flights. The [flight design](docs/flight-design.md) proposes a gravity model and a common clock for all missions. This section describes the current game.

The [vehicle design](docs/vehicle-physics.md) specifies the equations. Flight has three translation axes and three rotation axes. Each connected set of parts has one rigid body and a fixed attachment tree. The solver uses the full inertia tensor. It advances the attitude with quaternion rotations and keeps angular momentum in inertial axes during each step. The solver calculates the forces and moments at each mount. The axial limit is 500 kN. The shear limit is 220 kN. The bending and torsion limits are 650 kN·m each.

The active step is 1/60 s. Fuel depletion and ground contact can divide a step. At separation, each new center gets the local rigid velocity. The ejectors apply opposite impulses at a common point. Ground contact ends the flight of each body. Released bodies pass through each other. The demo has no docking, hinges or braces.

Lyra has a radius of 180 km and a surface acceleration of 8 m/s². The atmosphere is stationary. During a coast above the atmosphere, the flight clock and map use the [same orbit](docs/flight-design.md#persistent-coasts-and-the-flight-clock). Each stage keeps its own position and velocity at the start of its coast. At atmospheric entry the solver divides the step at the crossing. Attitude hold applies torque and checks the loads at each step. A pure torque keeps the center on the same orbit.

The flight state and the orbital solver use the native Crust `f64` type. The attitude commands use vehicle axes and `f64` values. The throttle, display values and shaders use `f32`. The build uses the standard Crust C backend.

## Source layout

| Directory | Responsibility |
| --- | --- |
| `src/app/` | Start a session. Route events, file operations and frame requests. |
| `src/input/` | Map keys and modifiers to commands. Read the pilot axes and throttle. |
| `controllers/` | Supply the selectable Crust programs. |
| `parts/` | Supply the stock and custom part definitions. |
| `src/parts/` | Validate part data and register definitions. |
| `src/controller/` | Bind flight controller operations. |
| `src/script/` | Manage JIT modules and report script errors. |
| `src/vim/` | Connect CrVim to the script file and the display. |
| `src/game/` | Schedule flight callbacks. Apply commands. Manage the design, undo history, flight modes and mission clock. |
| `src/sim/` | Assemble the vehicle and calculate motion, loads, contacts, stage changes and orbits. |
| `src/forecast/core/` | Calculate conic paths and radial crossings for the map and the command line client. |
| `src/forecast/host/` | Manage forecast storage and worker tasks. |
| `src/forecast/` | Calculate drift, transfers, encounters and interplanetary flight for the command line client. |
| `src/math/` | Supply scalar, vector and rotation functions. |
| `src/ui/` | Define controls and hit areas. Select parts in 3D and draw the views. |
| `src/render/` | Build meshes, prepare transforms, draw text, update exhaust particles and manage graphics resources. |
| `src/storage/` | Encode, validate, save and load vehicle designs. |
| `src/native/` | Supply the trusted platform, data and graphics adapters. |
| `tests/game/` | Exercise the game with `--test` and `--smoke`. |

For a new control, define its command in `src/game/actions.crs`. Map the key in `src/input/`. Use the same command in the button list for the applicable view. The display and pointer tests use the same rectangles. Keep key codes and screen coordinates out of the game rules.

The assembly bay and the physics model use the same part catalog. Vehicle files identify each part by its ID.

Run `make check-layers` to check the source dependencies. The compiler checks the simulation first. It then checks the game with the simulation. These two checks exclude the window system, graphics and user interface. The third check builds the graphics and storage code without the views, key bindings or application loop.

## Task execution

The application starts one Crust task pool. The pool width is the number of logical CPUs, up to eight. This count includes the host. At width eight, seven worker threads can take tasks from the host queue. Use `--single-worker` as the first argument to run all tasks on the host.

The host reads files, processes SDL events and controls the order of simulation steps. When the host joins a group, it can run ready tasks from the pool. It uses the results after all tasks in the group finish. Keep the input and output buffers until all tasks in the group finish. This rule also applies if the pool rejects a task.

- Each active script with scheduled work gets one task. The host checks all commands before it changes the vehicle.
- Tasks calculate the forces on groups of parts. The simulation adds the forces in part order. Separate bodies can move in parallel. Near the surface, the simulation finds the first contact time before it moves the bodies.
- Tasks move groups of particles and generate the exhaust for each nozzle. The game keeps the order of the surviving particles. It adds new particles in part order.
- At startup, tasks build one indexed mesh for each part definition. They also build the turntable, launch site and open parachute. The GPU uses the same buffers after a window resize.
- For each frame, tasks prepare the object transforms, sky, exhaust, orbit paths and interface. The host groups the transforms by mesh. The part list and the vehicle can use the same mesh in one draw.

## Rendering

The host acquires a swapchain image. A task records and submits one Vulkan render pass. The pass uses four graphics pipelines in this order.

1. Draw the sky and planet with a full-screen triangle.
2. Draw the opaque meshes. The vertex shader applies each transform, projection and selection color. The depth buffer stores the nearest surface.
3. Draw the exhaust from back to front. Test the particle depth and keep the depth buffer unchanged.
4. Draw the interface and orbit paths. The CPU builds this geometry each frame. The fragment shader calculates glyph coverage for each pixel.

The host requests presentation and prepares the next frame. Two frame slots alternate. Each slot has a mapped buffer, command pool, command buffer, acquisition semaphore and fence. Before the upload tasks reuse a slot, the host waits for that slot's fence. It then signals a Crust external event. The tasks write to separate ranges in the buffer. Each swapchain image has its own depth buffer and presentation semaphore.

## Resource ownership

The Crust compiler checks ownership in the game sources and tests. The trusted game adapters are listed in `compile.crs`. The build compiles the JIT adapter separately with the Crust script API. The build uses `tools/vim.crs` to compile the CrVim library and its host adapter. Use `read` for shared access and `mut` for exclusive access. Use `move` to transfer a resource to a new owner. Use `Result!` to return a value or an error. Check the result before you use its contents.

The game owns the script instances and the source files in memory. Each pad entry creates one instance for each assigned file. The session owns the game, input and camera state separately. The display functions have read access to these values. `Graphics` owns the window, the Vulkan device, the pipeline layout and the mesh buffers. `Presentation` owns the swapchain, its attachments, the graphics pipelines and both frame slots. Before you release a presentation, wait for the device to become idle. Crust releases fields in reverse order. Put each owner before the resources that depend on it.

Crust generates resource cleanup for the trusted adapters. The adapters must keep raw pointers valid and obey the ownership rules of the checked code. Keep the handle fields private.

## Verification

Run `make bench-scheduling` to measure flight time with one script and with eight scripts. See [Flight task measurements](docs/task-scheduling.md) for the test conditions and results.

Run `make test` without a display. It runs the flight checks with the default pool and with the host alone. The [map replay](docs/flight-design.md#active-vehicle-on-the-map) checks the preset ascent, a 90-day coast, one hour of attitude hold, a retrograde burn and the displayed point of entry. The [stage tests](tests/game/stage_clock.crs) check two simultaneous orbits, the first entry into air and the effect of a burn on the other stage. The controller checks include multiple scripts, private data, command conflicts, registration errors, fuel events for individual sources, poll limits, traps, retry and time acceleration. The tests check part selection, symmetry, vehicle files, mass changes, three-axis rotation, attitude control, pad contact, ignition, staging, inclined orbits, time acceleration and recovery. They also check that the compiler rejects conflicting borrows, access after a move, direct destructor calls, private handle access and access to an inactive result field.

Run `make smoke` with a display. To repeat the test with the host alone, run `./build/apsides --single-worker --smoke`. The test installs four boosters in the bay, waits on the pad, launches into an inclined orbit and rotates the map. It draws each view through Vulkan. It also replaces the swapchain during flight. Run `make bundle` to make the binary package in `build/`.

The repository contains the SPIR-V files from four pairs of Crust shaders. The default build checks their hashes and the source hashes. To change a shader, build the [Crust shader toolchain](crust/examples/shader/README.md) and install SPIRV-Tools. Use the LLVM build with the SPIR-V target from the pinned Crust instructions.

```sh
make shaders SHADER_LLVM="$LLVM_DIRECTORY" SPIRV_VAL="$(command -v spirv-val)"
make smoke
```

The shader build runs the Vulkan 1.2 validator on all eight modules.

## Commit checks

Install pre-commit 4 or later. Run these commands once in each checkout.

```sh
make bootstrap
pre-commit install
pre-commit run --all-files
```

The hooks format Crust files and check that each function has a cyclomatic complexity of 15 or less. Keep SDL calls in `host.crs`, `platform.crs`, `files.crs`, `device.crs` and `swap.crs` in `src/native/`. If a hook changes a file, check the change and stage the file again.
