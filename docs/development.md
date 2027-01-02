<!-- SPDX-License-Identifier: Apache-2.0 -->

# Apsides development guide

Run the commands in this guide from the repository root. See the [research index](research/README.md) for experiment conditions and results.

## Build from source

On Linux, install Git, GCC, GNU Make, binutils, Python 3, libffi development files, CMake, Ninja and the Vulkan loader. Install the [SDL3 build dependencies](https://wiki.libsdl.org/SDL3/README-linux) for your display system. For Wayland, install the libdecor development package (`libdecor-0-dev` on Ubuntu).

For sound on Linux, install the development files for your audio system before you build SDL3. On Ubuntu, install `pkg-config`, `libasound2-dev`, `libpulse-dev` and `libpipewire-0.3-dev` to enable all three drivers.

On Windows, install [MSYS2](https://www.msys2.org/). Open its **UCRT64** terminal. Use a local NTFS checkout. Install the build and package tools.

```sh
pacman -S --needed git make diffutils zip unzip \
  mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-libffi \
  mingw-w64-ucrt-x86_64-python mingw-w64-ucrt-x86_64-cmake \
  mingw-w64-ucrt-x86_64-ninja mingw-w64-ucrt-x86_64-vulkan-loader
```

On either system, run this command in the repository root.

```sh
make run
```

The build initializes the Crust and SDL3 submodules. It builds the Crust seed and the local SDL3 library. By default, Make and the SDL build can each run eight jobs. Use `make JOBS=4` to set both limits. An explicit `-j` option takes precedence for Make. Use `make -j1 JOBS=1` for a serial build.

To set the number of workers for the game, use `make run WORKERS=6` or `./build/apsides --workers 6`. Put `--workers` and the count before other options. The count includes the main thread. Use `--workers 1` to run on the main thread alone.

The first build downloads the LLVM release for [Linux](../tools/llvm/release.json) or [Windows](../tools/llvm/windows.json) and checks the SHA-256 digest of the archive. Use Python 3 with `tarfile.data_filter` to extract the archive. Subsequent builds use the copy in `build/toolchains/llvm`.

On Ubuntu 22.04, the system Python can reject the relative link to `liblldb.so` during extraction. If this occurs, use an updated Python 3.12 to extract LLVM. Run these commands in the repository root, then run `make run` again.

```sh
mkdir -p build/toolchains/llvm
cp tools/llvm/release.json build/toolchains/llvm/
python3.12 crust/tools/fetch_llvm.py release --profile linux_x64 --locked --directory build/toolchains/llvm
```

After you pull changes, run `git submodule update --init` before you build. This command selects the compiler and SDL3 versions for this revision.

## Simulation

The [flight and mission requirements](flight-requirements.md) describe proposed capabilities and acceptance flights. The [flight design](flight-design.md) proposes a gravity model and a common clock for all missions. This section describes the current game.

The [vehicle design](vehicle-physics.md) specifies the equations. Flight has three translation axes and three rotation axes. Each connected set of parts has one rigid body and a fixed attachment tree. The solver uses the full inertia tensor. It advances the attitude with quaternion rotations and keeps angular momentum in inertial axes during each step. The solver calculates the forces and moments at each mount. Each part sets separate [mount limits](parts.md#mount-limits) for continuous loads and impacts.

The active step is 1/60 s. The solver calculates propellant use, aerodynamic forces and continuous mount loads once per tick. Ground contact and collisions between bodies can divide the motion into shorter intervals. The solver applies the mass change once after motion. At separation, each new center gets the local rigid velocity. The ejectors apply opposite impulses at a common point. [Collisions between bodies](flight-design.md#collisions-between-bodies) can break mounts on the main vehicle and on released stages. [Ground contact](flight-design.md#ground-contact-and-relaunch) applies an impulse at rigid contact. The support forces include the loads on the [landing legs](../src/sim/legs.crs). A vehicle at rest can lift off again. A moving stage can hit a vehicle at rest. [Docking](#docking) joins vehicles in orbit. The demo has no hinges or braces.

The [body definition](../src/forecast/core/bodies.crs) supplies the radius, gravitational parameter and atmospheric properties in SI units. The [flight solver](../src/sim/planet.crs) calculates surface gravity as `mu / radius²`. The atmosphere rotates with the surface. Density decreases exponentially with altitude. At one scale height, the density is the sea level density divided by e. Above the atmospheric limit, the density is zero.

For a circular orbit at altitude h, use the distance `r = radius + h` from the centre. The orbital speed is `sqrt(mu / r)`. The period is the circumference `2πr` divided by this speed.

The [live solver](../src/sim/solar.crs), flight scripts and solar chart use the same [body catalogue](../planets). Start local flight at the top of the atmosphere or the maximum terrain height, whichever is higher. Use the actual terrain for contact. During a coast above the atmosphere, the flight clock and map use the [same orbit](flight-design.md#persistent-coasts-and-the-flight-clock). Each stage keeps its own position and velocity at the start of its coast. At atmospheric entry the solver divides the step at the crossing. Attitude hold applies torque and checks the loads at each step. A pure torque keeps the center on the same orbit.

Use `f32` by default. For each use of `f64`, give a numerical error bound or a test that fails at lower precision. See [Simulation precision](precision.md).

## Source layout

[build.crs](../build.crs) specifies the game sources, libraries, tools and release targets. [tests.crs](../tests.crs) specifies the test programs and fixtures. [benchmarks.crs](../benchmarks.crs) specifies the benchmarks and experiments. The Makefile builds the Crust seed compiler and runs the root script. GNU Make executes the rules that the script supplies.

Use `make` to build the game. Use `make harness` to build `apsides-tests`. The two programs share the flight and graphics code. The game reads player input. The test program can run the flight checks or supply a sequence of actions to the graphics loop. The release archive contains only the game, its data, libraries, licenses and documentation.

Each program has one main object. Make can compile it in parallel with the support libraries. A change to a library alone requires only a rebuild of that library and a new link. The linker uses a fixed input order. The build replaces the executable after the link succeeds.

| Directory | Responsibility |
| --- | --- |
| `src/app/` | Start a session. Route events, file operations and frame requests. |
| `src/input/` | Map keys and modifiers to commands. Read the pilot axes and throttle. |
| `controllers/` | Supply the selectable Crust programs. |
| `designs/` | Supply [stock vehicle files](vehicle-files.md). |
| `parts/` | Supply the stock and custom part definitions. |
| `src/parts/` | Validate part data and register definitions. |
| `src/controller/` | Bind flight controller operations. |
| `src/script/` | Manage JIT modules and report script errors. |
| `src/vim/` | Connect CrVim to the script file and the display. |
| `src/game/` | Schedule flight callbacks. Apply commands. Manage the design, undo history, flight modes and mission clock. |
| `src/sim/` | Assemble the vehicle and calculate motion, loads, contacts, stage changes and orbits. |
| `src/forecast/core/` | Calculate conic paths, radial crossings and close passes for the game and the command line client. |
| `src/forecast/host/` | Manage forecast storage and worker tasks. |
| `src/forecast/` | Calculate drift, transfers, encounters and interplanetary flight for the game and the command line client. |
| `src/math/` | Supply [shared math functions](#shared-math) and the [random number generator](../src/math/random.crs). |
| `src/ui/` | Define controls and hit areas. Select parts in 3D and draw the views. |
| `src/audio/` | Collect flight sounds and mix stereo samples. |
| `src/render/` | Build meshes, prepare transforms, draw text, update exhaust particles and manage graphics resources. |
| `src/storage/` | Encode, validate, save and load vehicle designs and missions. |
| `src/native/` | Supply the trusted platform, data and graphics adapters. |
| `tests/game/` | Exercise the game with `--test` and `--smoke`. |
| `src/terrain/` | Generate terrain and query the physical surface of each solid body. |
| `experiments/terrain/` | Run the [terrain viewer and surface tests](terrain.md). |

For a new control, define its command in `src/game/actions.crs`. Map the key in `src/input/`. Use the same command in the button list for the applicable view. The display and pointer tests use the same rectangles. Keep key codes and screen coordinates out of the game rules.

The assembly bay and the physics model use the same part catalog. Vehicle files identify each part by its ID.

Run `make check-layers` to check the source dependencies. The compiler checks these sets of source files in order.

1. Check the math files with only the platform rotation functions.
2. Check the [standalone forecast](forecast.md) library.
3. Check the simulation without the window system, graphics or user interface.
4. Check the game and the simulation with the same exclusions.
5. Check the graphics and storage code without the views, key bindings or application loop.

### Shared math

Keep vehicle data and flight rules in the simulation layer.

- Use [interpolation](../src/math/interpolation.crs) for scalar values. Linear interpolation permits extrapolation. Smoothstep limits its input to the range from 0 to 1.
- Use [angles](../src/math/angles.crs) for unit conversions and phase limits. For a hinge, use `wrapTurn32` on the difference of two angles in the range from −π to π. For a solar cycle, use `positivePhase`.
- Use [geometry](../src/math/geometry.crs) for distances. The XY functions ignore depth. The encounter solver uses `chordMinimum` to measure the distance from the origin to a segment in three dimensions.
- The [matrix functions](../src/math/matrix.crs) store the three columns in `Axes`. Use `inverseSymmetric` for a nonsingular inertia tensor. Use `inverseTranspose` when you need the transpose of the inverse.
- Use [rigid body functions](../src/sim/rigid_body.crs) for velocities and impulses. Supply a world position to `pointVelocity`. Supply an offset from the center of mass in body coordinates to `localPointVelocity`.

The [shader math functions](../shaders/math.crs) use single precision. Limit the input to `smooth` to the range from 0 to 1 before you call it.

## Game screens

`Game.screen` identifies the active screen. Define screen transitions in [screens.crs](../src/game/screens.crs). Map keys and clicks to commands in [menus.crs](../src/input/menus.crs). Keep window operations, camera changes and file operations in the application layer.

| Screen | Transition or effect |
| --- | --- |
| Main menu | Open vehicle assembly or resume the suspended flight view. |
| Mission confirmation | Save or load a mission. On cancellation, return to the menu that opened the prompt. |
| Options | Return to the main menu, vehicle assembly or the pause menu. Keep the suspended view. |
| Vehicle assembly | Accept design changes. Enter flight only if the vehicle passes the launch checks. |
| Load design | Preview a separate vehicle. On confirmation, put the current design in the undo history and load the selection. |
| Save design | Enter a name or select a saved design. Ask for confirmation before replacement. |
| Replace design | Write the file or return to the name field. |
| Script picker | Keep the vehicle in view. Send input to the picker. |
| Script editor | Return to the picker with the same selection and draft. |
| Flights | Show the flight list from the bay. Resume a flight or return to the design. |
| Flight and map | Send pilot commands to the selected vehicle. Advance all live flights. |
| Discard flight | Remove the selected launch and its stages or return to the pause menu. |
| Pause menu | Keep the flight or map in view. Stop the simulation and controller callbacks. |

Use `activeFlight` to check if the simulation can advance. Use `visibleScene` to select the camera and draw the scene behind a menu. The [screen tests](../tests/game/screens.crs) check input, draw requests, the mission clock and the return paths.

### Mission time and flight ownership

The [mission](../src/game/mission.crs) assigns a new ID at each pad visit. Retry keeps the ID. The bay owns the design and the undo history. Each flight keeps a copy of the launch design. The selected flight uses the world and controllers in `Game`. In the bay, those fields hold the design preview and its programs. The [flight store](../src/native/mission.crs) owns the other worlds and their live controllers. An index can change when a flight leaves the list. Use the launch ID to identify a flight across changes of focus.

The [scheduler](../src/game/scheduler.crs) runs due callbacks and calculates the safe interval for each flight. It uses the shortest interval for all flights. A powered vehicle can limit that interval to one tick. A parked vehicle and a coasting vehicle can advance together to the next callback or physics boundary. The mission clock advances on the pad, in flight and on the map. It stops in the bay and in menus. Gravity and contact forces apply before ignition. The first stage command resets the vehicle tick count. The elapsed flight timer starts at liftoff. A wreck follows the same time and contact rules as other vehicles.

The pad test compares the hull sphere of the new vehicle with each body from other launches. During flight, the [contact search](../src/sim/traffic.crs) uses the launch ID and the local body and part indices. It includes all flights and their debris. The scheduler checks the full requested coast interval for close passes between launches. If both bodies are at rest in the same surface frame, their separation stays constant. This pair permits the full interval even when the surface moves around another body. Each orbit keeps its own time origin.

For individual ticks, the flight store reserves one motion plan per launch. The solver selects the earliest contact across all plans. It advances the two bodies to contact and applies the impulses before either body moves again. Each flight has its own ground contacts, mount loads and [contact work limit](flight-design.md#contact-work-per-tick). The impact report gives the time and parts for the largest impulse in the last tick with a collision. A zero value in `other` identifies a collision within one launch. Any other value is the ID of the other launch.

The [collision tests](../tests/game/traffic.crs) drive a rover into a parked rover. They compare contact times and impulses for two vehicles in opposite orbits with and without time warp. They repeat the test with a third vehicle selected and check a close pass more than two hours after launch.

The [mission file](../src/storage/mission.crs) stores the mission origin, bay design, clocks, time multiplier, background flights and selected flight. Each launch has its own design and [physics state](../src/storage/physics.crs). On load, the game checks the part definitions and assembles each vehicle. It restores the body assignments, contact points, mass moments, elastic displacements, vibration rates and orbit epochs. Format `APSMIS31` stores the parameter changes for each script in the vehicle design. It also stores the engine heat factor, pump conductance and separate tension and compression limits for each part definition and the fraction of the force limit in use at each mount. Bit 1 of the part flags indicates direct damage. Bit 3 indicates damage to a mount only. The loader rejects a part with both bits set. Bit 2 of the part flags indicates a thermal record. It contains the temperature rise of each skin region in registration order, the core temperature rise, two rounding remainders and the failure and warning flags. Each coated region also stores its remaining mass. For each temperature warning or failure, the flight log stores the region and the heat source. The game checks the cut types, cut parameters, heat capacities, temperature limits and coating properties against the installed part definitions. A cold part needs a thermal record if it has thermal damage or has lost coating. Each body record includes two single-precision values for the stellar temperature rise and its rounding remainder. The file also stores the tank contents, engine mixture, battery charge, electrical ratings, power state, pending power event, array selection, deployment state and hinge angles. It uses the [stellar gravity regions](flight-design.md#stellar-l1-and-l2) from the [catalogue](../planets). The file stores body names for launch sites, local frames, targets and maneuvers. The loader rejects an unknown body name. Change the mission version if the gravity law or the orbits change. The file stores the launch site and the reference frame for the position and velocity of each body. The loader uses the mission clock and the initial state of each coast to restore its gravity region. The file also includes parachute opening progress, engine servo positions, control ownership, script messages, the callback schedule, port selections and pending connection events. The scheduler completes all synchronous script queries before a save. The loader rejects earlier mission files. Each design uses the [vehicle file format](vehicle-files.md). The loader replaces the live mission only after it reads the complete file and restores all controllers.

Bit 8 of the flight phase field indicates a [flight log](../src/storage/logbook.crs).
The log follows the last completed stage number. It contains a count and up
to 128 entries in time order. Each entry contains the elapsed time in
seconds, an event code and a subject number. A flight with no entries
omits the log. A script message also contains a terminated ASCII string.

Bit 9 indicates a [maneuver plan](../src/storage/maneuvers.crs). The plan follows the optional flight log and precedes the pilot controls. The plan stores the last assigned ID, the live node count and pending deletions. Each node stores its ID, revision, last reported revision, flight time and three velocity components. The times must increase. Keep the last ID even after deletion of the last node.

Bit 17 indicates [burn measurements](../src/sim/burn_meter.crs) or a manual burn warning. This section follows the plan. The first value is the number of the active node. Zero indicates no active node. Bits 0 and 1 of each node status word give the helper state. A pending helper starts automatically. A tracked node keeps its target and readings. Only the active node measures thrust. A dismissed node has no stored target. For each tracked node, save the reference body, position relative to that body, planned and delivered velocity vectors, total velocity change, ignition time and cutoff time.

Bit 2 of the node status word indicates that the game showed the warning for this node time. Save this bit even if the helper is still pending. Clear it when the node time changes.

Bit 10 indicates that the pilot armed RCS. Bit 11 indicates a [flight target](../src/game/targeting.crs). The target launch ID and the relative speed display flag follow the phase field. The loader rejects a missing target and a reference to the same launch. Rebuild the relative state from both vehicles after a change of focus or a load. Update the relative state after all vehicles finish the same batch. This gives each controller the same sample time for both vehicles.

Bit 13 indicates fine control. Keep the stick input at full scale for the wheels. Apply the 0.1 factor to manual attitude commands and to manual RCS translation after the limit on vector magnitude.

Bit 14 indicates port data after the vehicle records. Store the source part, control reference and target part as signed 32-bit indices. Use −1 for an absent port and 0 for the pod reference. Store one byte for the armed state. For each attached port in part order, store the connected launch ID. If this ID is nonzero, store the connected part index. The loader verifies both ends, port geometry, angular velocities and the velocity at a common point before it replaces the mission. It rejects the obsolete bit 12 pair format.

The [planner](../src/game/maneuvers.crs) uses a coast to the node time to calculate the three local axes. It converts the requested velocity change to a fixed direction in the planet frame. The map, the pointer and script queries use the same path segments. The game calculates these paths again after a load.

The [burn prediction](../src/game/burn_prediction.crs) uses a point mass. It assumes correct alignment, a common throttle and no staging. For each engine, divide the mass of its connected fuel by its full mass flow. This gives the time to an empty supply at full power. Keep the sum of the equivalent full power times across nodes. At each empty supply, remove the thrust and flow of that engine.

Calculate the duration first. Center it on the node and round ignition up to a flight tick. Start the powered path at that point on the incoming coast. Update velocity before position. Use the same gravity and 60 Hz clock as flight. Use a partial throttle for the last tick. Start the next conic with the position and velocity at cutoff. Stop the plan if a burn enters air or overlaps an earlier burn.

For a long burn, the predictor can group ticks while more than 8,192 ticks of thrust remain at the current mass and flow. A group lasts at most one second. Use the mean mass at the tick starts. Apply gravity at both ends of a group. Limit each pass to 32,768 steps. Report the step limit to the map and script if the burn needs more work. This limit applies only to prediction.

At the start of [burn measurement](../src/game/burn_tracking.crs), sample the coast at the node time. Keep the planned velocity vector fixed in inertial axes. For each physical interval, sum the thrust vectors of the engines and RCS blocks on the vehicle. Rotate the sum to inertial axes. Multiply by the interval and divide by the vehicle mass at the start of the interval. Add the result to the delivered vector. Add its magnitude to the total spent. The correction is the planned vector minus the delivered vector. Gravity, aerodynamic forces and contact impulses are outside this sum.

The [flight test](../tests/game/burn.crs) launches with both scripts. After ascent, request 475 m/s prograde, 50 m/s normal and 20 m/s radial out. Check both engine times and fuel at cutoff. Compare the position and velocity 45 s after the node. The errors must be less than 2 m and 0.05 m/s. Check the first and last points of the yellow arc in the map output.

The [rendezvous estimate](../src/game/rendezvous.crs) starts both paths at the current mission time. Each launch has its own clock. Start each coast at its actual position and velocity. Check the ends of each interval and the sign of the dot product of relative position and relative velocity at intervals of at most 15 s. For a change from negative to positive, use bisection to find the minimum range. During a burn, estimate the time of minimum range along each step from the change in relative position. Use the earliest minimum across the plan. The map estimate can miss two changes of sign in one sample interval. The collision scheduler uses its own contact search.

The [rendezvous test](../tests/game/rendezvous.crs) compares the map prediction with a circular orbit calculation and a flight with two Surveyors. Launch the second vehicle a few ticks after one orbital period. Execute the planned burn with the maneuver script. Compare the predicted relative position and velocity with the flight at the predicted time. Switch control, save and load the mission, then use RCS to approach within 10 m at less than 0.1 m/s.

The [turn controller](../src/sim/turn.crs) converts attitude error to a requested angular velocity. It limits the rate for braking and gimbal travel. A second loop uses the difference between the requested and measured rates. Its gain is `18 / (1 + 18 × slew)`, where `slew` is the maximum gimbal travel time in seconds. The flight and the turn estimate use the same controller.

For a pointing error of at most 0.05 rad and a speed of at most 0.003 rad/s, accumulate the rate error at a gain of 0.8 per second. Limit this correction to 0.06 rad/s. Stop accumulation at the torque limit. Clear the correction outside this range or when the steering reference changes. The mission stores a nonzero correction as three single-precision values. A separate flag keeps a selected velocity or target mode when SAS is off.

Use [attitude feedback](../src/sim/guidance.crs) for manual SAS modes and for a script that commands a direction or an angular rate. With SAS off, a free rotation alone requires no actuator commands. It permits an analytical coast if the inertia, structural loads and traffic permit one. The RCS switch controls the availability of the jets. The [release tests](../tests/game/assist.crs) check the roll rate and propellant use with both positions of each switch.

The [actuator solver](../src/sim/actuators.crs) uses the center of mass, the inverse inertia tensor and the engine thrust. For each gimbal axis, calculate the torque from the lever arm and the transverse force at maximum deflection. Let `c` be this torque vector. Add `c cᵀ / |c|` to the diagonal matrix of wheel torque limits. Ignore axes with zero torque. For direction and rate control, subtract the torque from the undeflected engines and direct commands from the requested torque. Solve the three simultaneous equations. Project the result onto each actuator axis and limit the gimbal command to a unit disk.

The [RCS allocator](../src/sim/jet_mix.crs) uses the current mass center and the direction of each nozzle pair. For a pair with thrust `f`, axis `u` and position `r` relative to the mass center, set `v = r × u`. Sum `f u uᵀ` to get the force matrix `F`. Sum `f v uᵀ` to get the torque matrix `T`. If all pairs act in one plane, project the translation command into that plane and restrict the inverse to it.

For translation, apply `F⁻¹` to the input vector. Scale the result so that the largest nozzle fraction equals the magnitude of the input. Subtract the resulting torque from the torque request. For rotation, use the lever `v − T F⁻¹ u` for each pair. The resulting forces cancel in a pure turn. Combine both commands before you limit the thrust. If a nozzle or wheel reaches its limit, decrease all fractions by the same factor.

The [flight checks](../tests/game/rcs.crs) measure translation and rotation with the liquid engine off. They check the last partial pulse, fuel events, separation, script conflicts and mission reload. The turn estimate uses the available jets at the start of the turn. The estimate assumes constant mass and sufficient monopropellant. The maneuver prediction uses liquid thrust for the burn.

For a fixed direction, the [turn controller](../src/sim/turn.crs) calculates the rotation axis in body coordinates. At 180 degrees, use the transverse spin axis if the vehicle rotates. Otherwise, use the negative Z axis. For each unit of angular acceleration, multiply the axis by the inertia tensor. Solve for the actuator demand. Reserve 22 percent of the torque for corrections. Limit the target rate to 0.65 rad/s. Reduce it to allow for braking distance, control response and gimbal travel. Include the gyroscopic torque in the command. The controller for a moving ascent direction continues to use rate damping.

For a turn estimate, keep the current inertia tensor and actuator limits. Use the same rate command and angular momentum equations as the flight. Limit each prediction step to 0.08 s and each query to 4,096 steps. Stop when the angle is below 0.0001 rad and the angular speed is below 0.0001 rad/s. The [turn tests](../tests/game/turn.crs) compare the prediction with flight for an asymmetric vehicle with initial spin and for two gimbal speeds. They also check ignition after a reversal with one and six tanks.

Each bell turns about a pivot 60 percent of the engine height above its base. Limit motion once per physics tick. Use the resulting angle for the force, mesh and exhaust. The allocator uses a linear approximation. The force calculation uses the actual rotation. A command can exceed the available torque. Check the angular rate and the pointing error before ignition.

The last pilot control field contains the [parachute states](../src/sim/recovery.crs)
in part order. Each parachute uses one byte. The values are 0 for packed,
1 for open, 2 for armed and 3 for spent. A vehicle without parachutes uses
one zero byte. The [recovery tests](../tests/game/recovery.crs) save and load
a flight after separation. They check the two landings and the state of
each parachute.

Save between simulation ticks after all controller tasks finish. The [controller records](../src/storage/flight.crs) include the source for each compiled program, its status and its callback registrations. The [runtime](../src/controller/runtime.crs) restores each live Crust instance with new host bindings and a new poll function. It skips global initialization. A trapped script has a diagnostic and no live instance. Retry starts a new instance from the saved source.

Use the private SDL preference file for local saves only. The file contains script source and Crust instance data. The file checksum detects accidental damage. It cannot verify the origin of the file. The [Linux adapter](../src/native/linux/mission.crs) checks the owner, access mode and link count on the open file. The [Windows adapter](../src/native/windows/mission.crs) checks the owner, access control list and link count. Both adapters reject symbolic links.

The [save tests](../tests/game/checkpoint.crs) compare a restored ascent with an uninterrupted ascent. They also check that the current flight can continue after a load fails in the last script snapshot.

The [mission replay](../tests/game/mission.crs) parks a rover, launches a rocket, changes focus during ascent and checks the orbit after a coast and a second drive. It also checks the pad interlock, map selection, controller deadlines, retry and flight removal.

### Docking

A [port reference](../src/sim/ports.crs) contains a launch ID and a part index. Symmetric copies have different indices. Each connected port identifies its mate. The flight target and the [selected ports](../src/game/ports.crs) can change independently of these connections.

The [assembly solver](../src/native/docking.crs) groups connected vehicles in launch order. Use the lowest launch ID to identify a group. Rebuild the groups after capture, release, loss of a port or mission load. For a contact search, omit pairs of main bodies in one group. Keep the tests for debris.

A vehicle can have one nose port and multiple radial ports. The [capture check](../src/sim/docking.crs) uses the position, velocity, normal and angular velocity of each port face. Include the motion of the mount. Apply the [capture limits](player-guide.md#dock-two-vehicles) after the contact step. Reject a separation speed above 0.005 m/s. Process the vehicles in launch order. Only the selected target can accept an armed port.

Each flight keeps its own parts, joints, debris and controller state. A [rigid constraint](../src/sim/dock_motion.crs) joins all main bodies in a group. Keep the relative pose at capture. Each physical step first applies the forces and contacts to each flight. Use the combined linear and angular momentum to calculate the motion of the assembly. Include the parallel-axis term for each body. Apply the same rotation to each pose and each offset from the mass center. The constraint transmits motion between the bodies. Each structural solver calculates the loads within one vehicle.

Run the [attitude controller](../src/native/dock_control.crs) once per group at the start of each tick. Use the axes of the selected pod or port for manual input and SAS. For a group without the active flight, use the flight with the lowest launch number. Keep the script inputs and commands in the pod frame. Calculate the combined center of mass and inertia from the current masses and poses. Use the combined orbital velocity for prograde and retrograde control.

Calculate the torque of each active engine about the combined center of mass. Include the reaction wheels of all vehicles. Use one [RCS calculation](../src/sim/jet_mix.crs) for all blocks with a local supply of monopropellant. Balance the torque from translation and keep the net force from steering at zero for the jets. If a nozzle reaches its limit, reduce the commands by the same factor on all vehicles. Convert the commands to the local axes of each vehicle. Apply the forces and consume the propellant on the vehicle that owns each part.

For a [transfer](../src/game/docking.crs), limit the mass by the supply and the free capacity of the receiver. Calculate the new mass properties of both bodies. Preserve the position and velocity of the combined mass center and the total angular momentum. For release, remove the selected connection. If the group divides, apply opposite impulses at the midpoint between the port faces. Include the rotational response of each section when you calculate the impulse.

Use a local physics step for all connected main bodies while the ports are locked. In vacuum, if the ports are locked or RCS is on, and the main engines are off, apply half of the impulse from the forces other than gravity before the orbital step. Apply the other half after the step. This keeps the gravity calculation consistent with that of a target in free flight.

The [docking test](../tests/game/docking.crs) launches two Tandems. It uses RCS to approach, checks capture without a collision, moves the pair, transfers both propellants and loads a saved lock. It then changes focus, releases the ports and checks the separation speed. The [control tests](../tests/game/dock_controls.crs) measure rotation during lateral thrust and the change in orbital velocity during a turn. They check the orbital path after a change of pod, attitude hold, operation with one empty tank, exhaust from the other vehicle and steering under engine power.

The [station tests](../tests/game/station.crs) connect two Tandems to adjacent radial ports. They check port selection, control axes, asymmetric thrust, transfer, mission reload, port failure and selective release. A separate test checks two connections between the same vehicles.

## Task execution

At startup, the application calls `available_parallelism()` to count the logical CPUs in the affinity mask. On Linux, Crust reads the mask of the calling thread. On Windows, Crust reads the process mask in the primary processor group. CPU time quotas can further limit the available CPU time.

By default, the game uses up to 16 logical CPUs and the forecast tool uses up to two. Each program reads the CPU affinity at startup. If this query fails, startup stops with an error. A subsequent change to CPU affinity leaves the pool width unchanged.

To specify the exact pool width, put `--workers N` before the other arguments. Use a positive decimal integer. The count includes the host. For example, `--workers 1` runs all tasks on the host. An explicit count takes precedence over the default limits and skips the affinity query. If the system cannot start the pool, the program reports an error. To set the count with Make, use a command such as `make test WORKERS=4`.

The host reads files, processes SDL events and controls the order of simulation steps. When the host joins a group, it can run ready tasks from the pool. It uses the results after all tasks in the group finish. Keep the input and output buffers until all tasks in the group finish. This rule also applies if the pool rejects a task.

- Each active script with scheduled work gets one task. The host checks all commands before it changes the vehicle.
- Each body has a range in the part index. The index lists the parts of each body in launch order. The simulation builds the index at assembly, after separation and when it loads a mission.
- Tasks calculate the forces on groups of parts. The simulation adds the forces in part order. Near the surface, the simulation finds the first contact time before it moves the bodies.
- Each motion task updates one body. After all motion tasks in a group finish, the host updates the fuel loads. Each ground contact task reads the world and uses a separate terrain cache. The host applies the results in body order.
- During a coast, tasks check [close passes](research/task-scheduling.md#close-passes-during-flight) between bodies. The host checks the results in body order.
- Tasks move groups of particles and generate the exhaust for each nozzle. The game keeps the order of the surviving particles. It adds new particles in part order.
- At startup, tasks build one indexed mesh for each part definition. They also build the turntable, launch site and open parachute. The GPU uses the same buffers after a window resize.
- For each frame, tasks prepare the object transforms, sky, exhaust, orbit paths and interface. The host groups the transforms by mesh. The part list and the vehicle can use the same mesh in one draw.

### Repeatable random samples

Assign each effect a unique stream number in [random_streams.crs](../src/sim/random_streams.crs). Keep the numbers stable for flight replays.

For each event, call `eventRng(tickId, source, stream)`. Use the tick of the event and a stable source number, such as the part index. Keep the generator local to the event. Changes to the particle count or task order must preserve the flight path.

For a continuous sequence, call `seededRng(seed)` once. Each audio voice keeps its own generator between calls to the mixer. Use `uniform` for values in [0, 1), `signedUniform` for values in [−1, 1), `randomAngle` for radians and `unitSphere` for unit directions. All four functions take a mutable generator and use single precision.

## Rendering

At startup, read the device name below `Vulkan device` in the terminal. A name that contains `llvmpipe` identifies software rendering on the CPU.

The host acquires a swapchain image. A task records changes to the [terrain buffer](terrain.md#terrain-buffer) and submits one Vulkan render pass. The pass uses five graphics pipelines.

1. Draw the opaque terrain in flight with one indexed draw. The vertex shader projects the terrain and adjusts its level of detail. Write its color and depth.
2. Draw the sky and planet with a full-screen triangle at maximum depth. Keep the terrain pixels.
3. Draw the opaque meshes. The vertex shader applies each transform, projection and selection color. The depth buffer stores the nearest surface.
4. Draw the exhaust from back to front. Test the particle depth and keep the depth buffer unchanged.
5. Draw the interface and orbit paths. The CPU builds this geometry each frame. The fragment shader calculates glyph coverage for each pixel.

Use a [procedural texture](../shaders/paint.crs) for surface markings. Each triangle has one [texture ID](../shaders/markings.crs). Set the U and V bits at each corner to select the ends of the texture axes. On round parts, use the local radius and direction for horizontal placement. The pressure solver uses the triangles of many part meshes. Extra polygons for markings can change the drag.

The [port camera](../src/ui/port_camera.crs) looks from the base of the active docking port along the normal of its face. The axes include the rotation of the mount. The camera uses the flight projection and the same view for the sky, terrain and vehicles. Omit the active main body from this view. Keep the detached parts visible.

The [docking instruments](../src/ui/port_instruments.crs) use the relative state of the two faces. Project the center of the target from the camera eye. Measure the lateral error from the active face. Use the opposite of the target normal as the desired direction. Resolve the shortest rotation into horizontal and vertical corrections. The length of this vector is the angle between the two opposing normals. The inner rings use the same limits as the capture check. The [camera checks](../tests/game/port_camera.crs) compare the sight line with the mesh projection and test translation, rotation, view changes and a wide viewport.

The [flight camera](../src/ui/flight.crs) sets one near plane for terrain, meshes and exhaust. Its distance from the camera is at most 40% of the distance to the target. Near the ground, the camera limits the distance to the farthest corner of this plane to half the clearance above the local surface. The [camera tests](../tests/game/camera.crs) check all four corners at the launch site and on a ridge.

The terrain shader uses metres for the near distance. The mesh shader and exhaust use the ratio of this distance to the target distance. For a flight mesh, the second lens component contains the negative ratio. A zero value selects the assembly view. A positive value sets the depth of a part in the catalog.

The host requests presentation and prepares the next frame. Two frame slots alternate. Each slot has a mapped buffer, command pool, command buffer, acquisition semaphore and fence. Before the upload tasks reuse a slot, the host waits for that slot's fence. It then signals a Crust external event. The tasks write to separate ranges in the buffer. Each swapchain image has its own depth buffer and presentation semaphore.

## Sound

The session owns one playback stream. SDL requests stereo samples at 48 kHz.
The [audio adapter](../src/native/audio.crs) keeps the callback data at a fixed address until the stream closes.
The callback reads only sound data. Keep game objects, file access and task waits out of the callback.

The host collects the [sound levels](../src/audio/flight.crs) after each update.
It groups engines by type and weights their pitch and direction by energy.
The flight log counts the entries that the host has not read. The host clears the count after each update. Mission files exclude this count.

The [sound scene](../src/audio/scene.crs) finds the part and body of each new log entry.
You hear events on the active vehicle through the structure, including in vacuum. A part that breaks off can touch the vehicle, so its sound also uses this path.
For other bodies and flights, the distance and the air density set the level. Their warnings do not sound the cockpit alerts.
The ignition and shutdown sounds follow changes in thrust on the active vehicle. The touchdown sound follows the first support force after a hop. The **LANDED** event occurs later, when the vehicle stops, and sounds a tone.

Three buffers hold the sound data. The host writes one buffer while the callback reads another.
Each side uses an atomic exchange to take the third buffer.
A counter for each short sound lets the callback detect events across skipped frames.
Multiple events of one type produce one sound per update. A new flight or a mission load resets the counters.

The [mixer](../src/audio/mixer.crs) generates eight continuous sounds and fourteen short sounds.
The warning has three beats and the caution has two. A notice rises in pitch. The map and pause levels do not apply to these sounds or to the menu click. Warnings and cautions reduce the flight sounds while they play.
The limiter comes before the master volume. The volume setting therefore has no effect on the timbre.
It processes a maximum of 256 stereo frames per block. The number of parts has no effect on the mixer cost.
The host adjusts the levels for the camera, the atmosphere and the active screen.
Time warp changes the rate of simulation updates. The playback clock stays at the device rate.

## Resource ownership

The game, forecast tools, tests and benchmarks use the [Crust LLVM backend](../tools/llvm/package.crs). Clang compiles the LLVM IR at [level 3](../tools/llvm/options.crs) (`-O3`) with standard floating-point rules. GCC links the executables. The Crust seed and runtime libraries use the Crust build settings. Flight scripts use the Crust JIT.

The Crust compiler checks ownership in the game sources and tests. The [source groups](../tools/build/sources.crs) specify the shared trusted adapters. Each target selects its adapters and passes them to [compile.crs](../compile.crs). The build compiles the JIT adapter separately with the Crust script API. The build uses `tools/vim.crs` to compile the CrVim library and its host adapter. Use `read` for shared access and `mut` for exclusive access. Use `move` to transfer a resource to a new owner. Use `Result!` to return a value or an error. Check the result before you use its contents.

The game owns the script instances and the source files in memory. Each pad entry creates one instance for each assigned file. The session owns the game, input and camera state separately. The display functions have read access to these values. `Graphics` owns the window, the Vulkan device, the pipeline layout and the mesh buffers. `Presentation` owns the swapchain, its attachments, the terrain buffer, the graphics pipelines and both frame slots. Before you release a presentation, wait for the device to become idle. Crust releases fields in reverse order. Put each owner before the resources that depend on it.

Crust generates resource cleanup for the trusted adapters. The adapters must keep raw pointers valid and obey the ownership rules of the checked code. Keep the handle fields private.

## Host contract and verification

The game owns the controllers. The host reads the selected files. The Crust task pool compiles changed scripts in parallel. At pad entry, each script has a separate initialization task. At each step, one task runs all callbacks for one script in sequence. The task can resume on another worker during a query. Keep persistent data in the script instance.

The host waits for all script tasks before it checks commands or releases an instance. The physics state and saved vehicle contain no JIT handles. The host retains the compiled module, source and callback data for the required lifetimes. It destroys the instance before it releases the module. Each script arena has an additional 4,096 bytes of private padding. Host transfers stay within the logical size.

The build embeds the interface, telemetry records and stage constants. The host and script use the same record declarations. The adapter checks input sizes and alignments. It writes the named inputs again before each handler. A script can change its input bytes through an alias. The host checks requests against its own measurements.

The adapter compiles separately with the pinned Crust API. Keep the typed dispatchers at the start of the interface. The JIT searches by name and argument count on each start. The dispatcher calls the opaque function value with a checked signature. A function value belongs to its module. Rebuild the adapter with the library when the API changes.

Run `make test` in the source tree with the supplied ascent program. The test runs eight copies of the event order program. Each copy must process both empty fuel sources in order. All eight copies must request the same stage and throttle. The vehicle must advance by one stage. Run `make smoke` with a display. For the JIT tests, run `make -C crust check-script`. For the proofs and emitter checks, run `make -C crust check-script-proof` with Lean.

The [ascent test](../tests/game/controllers.crs) checks release on the first fuel callback after depletion. The upper engine must fire and steer on the step that releases the core. Check for cutoff on the first guidance call after the orbit meets the target. The [orbit check](../tests/game/smoke.crs) uses a range for each apsis.

The [maneuver tests](../tests/game/burn.crs) compare position, velocity, timing and fuel use with the map. They also check cancellation and a load during a burn.

### JIT integration notes

Use `crust_script_input` for the offsets of `flight` and `incoming`. Reserve any additional transfer space from `crust_script_data_start`. Install the poll function and write the inputs before `crust_script_initialize`. Only `CRUST_SCRIPT_DONE` permits publication. The JIT rejects a second initialization. At the poll after a prediction request, the JIT returns `CRUST_SCRIPT_YIELDED`. Keep the script instance, dispatch position and pending commands. Release all borrowed views before the import returns. Use the script arena offset to write the result. Call `crust_script_resume` with the same simulation state. A yield from poll exhaustion terminates the script.

When several scripts are ready, the task returns the worker to the pool at a query. A single script task can continue on its worker. The game finishes all queries before it advances physics or saves the mission.

Use `crust_script_start` with `dispatch` for a periodic call or `dispatchEvent` for an event. Supply one handler value. The event dispatcher passes the address of the event copy in the script arena. A rejected import traps at its call site. Use `in_interface` on the error or result to select the source for the byte offset. The host retains both sources for diagnostics. Keep the raw API records in the separate adapter.

## Verification

### Tests and measurements

Run `make test-tasks` to check the Crust task library with the LLVM adapter and optimization level that the game uses. The `make test` command includes this check.

On Windows, install `mingw-w64-ucrt-x86_64-libatomic` in the UCRT64 terminal before you run either test. The Crust task test links with `-latomic`.

Run `make audit-scale` to measure launch mass, fuel use and transfer costs. See the [system scale audit](research/system-scale.md) for the vehicle configurations and assumptions.

Run `make audit-entry` for the [atmospheric return checks](flight-heat.md). Compare exposed and protected entries, a reload at physical warp and two passes with cooling between them.

Run `make audit-loom` for the [Loom round trip](player-guide.md#fly-to-loom-and-back). It checks the four burns, mission reload, change of focus, both landings and time acceleration.

Run `make audit-mission` to check the stock ascent at each site, contact across reference frames, time warp and the cost of fleet updates. Check the order of events and the final orbit against the flight objectives. See the [mission trials](research/mission-audit.md) for the test conditions.

Run `make audit-traffic WORKERS=8` to measure ship collision searches and full simulation ticks. See the [collision performance audit](research/collision-performance.md) for the test conditions.

Run `make bench-scheduling` to measure flight time with one script and with eight scripts. See [Flight task measurements](research/task-scheduling.md) for the test conditions and results.

Run `make experiment-power` to check [solar generation and battery events](solar-power.md) during time warp.

See [pressure loads in flight](aerodynamic-flight.md) for the game model and [air loads after separation](research/aerodynamic-debris.md) for the contact tests. Run `make bench-aero` to compare [CPU methods for aerodynamic exposure](research/aerodynamic-experiment.md). See the [flight accuracy audit](research/aerodynamic-audit.md) for effects on fuel, mount failure and tick time.

Run `make test` without a display. It runs the flight checks once with the default pool. The [map replay](flight-design.md#active-vehicle-on-the-map) checks the preset ascent, a 90-day coast, one hour of attitude hold, a retrograde burn and the displayed point of entry. The [stage tests](../tests/game/stage_clock.crs) check two simultaneous orbits, the first entry into air and the effect of a burn on the other stage. The [encounter tests](../tests/game/encounters.crs) check the map marker, the transition to individual ticks and close passes that start and end within one tick. The [impact tests](../tests/game/collisions.crs) check momentum, energy loss, contact after release and mount failure on the ground. The [wreck tests](../tests/game/wreck.crs) check the energy and momentum of the fragments, a save during motion, a collision after a change of focus and time warp after the last fragment stops. The [landing tests](../tests/game/landing.crs) check support loads, sliding, tipping, failure of the engine mount, a strike on a stationary vehicle and a second liftoff. The [leg tests](../tests/game/legs.crs) check symmetry, extension, load distribution, rebound, failure of one leg, retraction and the deployed models.

The controller checks include multiple scripts, private data, command conflicts, registration errors, fuel events for individual sources, poll limits, traps, retry and time acceleration. The tests check part selection, symmetry, vehicle files, mass changes, three-axis rotation, attitude control, pad contact, ignition, staging, inclined orbits, time acceleration and recovery. They also check that the compiler rejects conflicting borrows, access after a move, direct destructor calls, private handle access and access to an inactive result field.

Run `make test-audio` to check the mixer without an audio device.
The test writes a six-second flight to `build/launch.wav` and one sample of each voice to `build/voices.wav`. The voices are in the order of their constants in the mixer, 1.5 seconds apart. The test also reports the mean time per block with all voices active.
Use `SDL_AUDIO_DRIVER=dummy make smoke` to check the SDL callback without speakers. If you select a driver with `SDL_AUDIO_DRIVER`, the test requires a working audio callback. Run `make harness` and then `build/apsides-tests --list-audio-drivers` to list the drivers in the SDL library.

Run `make smoke` with a display. The test enters the bay from the main menu, installs four boosters, waits on the pad, launches into an inclined orbit and rotates the map. It draws each view through Vulkan. It also replaces the swapchain during flight. It drives the stock rover, saves the mission twice and loads the replacement file.

Run `make bundle` to build the package for your system.

| System | Archive |
| --- | --- |
| Linux | `build/apsides-linux-x86_64.tar.gz` |
| Windows | `build/apsides-windows-x86_64.zip` |

Each build replaces the complete package directory next to the archive. Keep your own files outside this directory. The package includes the player, controller, part and vehicle file guides. Run `make test-bundle` to check that the next archive excludes deleted files and keeps all other entries.

The [build workflow](../.github/workflows/build.yaml) builds both packages on each push and pull request. Each job checks the code layers, command line and archive contents. It extracts the archive and runs `--list-gpus` with the game. It then copies `apsides-tests` into the extracted directory and runs the flight test with software Vulkan. Download the package from the artifacts of the successful job.

The Linux job checks the game and SDL3 for symbols that require a glibc version later than 2.34. It tests the same archive on each target distribution. Each test checks the ALSA, PulseAudio and PipeWire drivers in SDL3 and uses the ALSA null device for playback.

### Publish a release

After both jobs pass, a push to `master` updates the [nightly prerelease](https://github.com/Hardcode84/11/releases/tag/nightly). The workflow moves the `nightly` tag to the tested commit. Reserve this tag for the workflow. The repository must permit changes to the nightly tag and its release assets.

To publish a version, push a new tag in the form `vMAJOR.MINOR.PATCH`, for example `v0.1.0`. Use a number for each field. The workflow creates a separate release with the two tested archives and release notes. Use a new version number for each release.

Each release includes `SHA256SUMS`. To check both archives on Linux, put them and this file in the same directory. Run `sha256sum -c SHA256SUMS` in that directory.

### Configure the planetary system

The build reads one Crust file per body from [planets](../planets). Use a directory relative to the project root to select a different system.

```sh
make PLANETS=my-system
make PLANETS=my-system run
```

1. Copy a file for a similar body. Give its functions unique names.
2. Set `name` and `parent` in the first declaration. Use unique uppercase names. Give the central star an empty parent, a zero semimajor axis and a positive `fluxDistance`. A planet orbits the star. A moon orbits a planet.
3. Set `semimajor` in metres with an `f64` literal. The build groups moons with their planet and sorts siblings by semimajor axis. Set `home` to `true` for one solid body.
4. Configure the body in the first function. Pass its name and semimajor axis to the [common constructors](../src/solar/catalogue.crs). Give each planet a positive region radius. Use zero for a moon. Select the terrain, seed, atmosphere, rotation and material for this body.
5. Put optional shader functions after the body function. Use the signatures in [Lyra](../planets/lyra.crs) for `sky` and `land` and [Veil](../planets/veil.crs) for `rings`. The prefix selects the shader stage. Use each prefix at most once per file. The sky vertex has six bits for custom programs. Up to 63 bodies can have custom functions. Other bodies can share the standard materials.

Run `make test-planets` to check the catalogue generator. The game and the forecast use the same generated catalogue. The build checks the shader inputs against the manifest. If the body shaders change, the build requires the shader tools below and puts the new modules in `build/shaders`. The bundle uses these modules. Use `make shaders` to update the modules and manifest in the repository.

### Rebuild the shaders

The repository contains vertex and fragment shaders in Crust and SPIR-V. The terrain and the opaque meshes have separate fragment shaders. The default build checks their hashes and the source hashes. To change a shader, build the [Crust shader toolchain](../crust/examples/shader/README.md) and install SPIRV-Tools. Use the LLVM build with the SPIR-V target from the pinned Crust instructions.

```sh
make shaders SHADER_LLVM="$LLVM_DIRECTORY" SPIRV_VAL="$(command -v spirv-val)"
make smoke
```

The shader build runs the Vulkan 1.2 validator on each module.

## Commit checks

Install pre-commit 4 or later. Run these commands once in each checkout.

```sh
make bootstrap
pre-commit install
pre-commit run --all-files
```

Run `make check-spdx` to check the license headers. Put `SPDX-License-Identifier: Apache-2.0` in a comment on the first line. Use `//` in Crust, an HTML comment in Markdown and `#` in configuration files and manual pages. For each `.ship`, `.spv` or `.json` file, put the identifier in a separate file with the suffix `.license`. For example, use `designs/Rocket.ship.license` for `designs/Rocket.ship`. Stage both files together.

The hooks format Crust files and check that each function has a cyclomatic complexity of 15 or less. Keep SDL calls in `host.crs`, `platform.crs`, `files.crs`, `device.crs`, `swap.crs`, `sort.crs` and `audio.crs` in `src/native/`. If a hook changes a file, check the change and stage the file again.
