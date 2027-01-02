<!-- SPDX-License-Identifier: Apache-2.0 -->

# Apsides player guide

[First flight](#first-flight) · [Rover](#drive-a-rover) · [Multiple flights](#operate-several-vehicles) · [Flight controls](#fly-the-vehicle) · [RCS](#use-the-reaction-control-system) · [Orbital map](#read-the-orbital-map) · [Solar chart](#explore-vesper) · [Rendezvous](#rendezvous) · [Docking](#dock-two-vehicles) · [Maneuvers](#plan-a-maneuver) · [Time warp](#time-warp) · [Assembly](#assemble-a-vehicle) · [Stages](#set-the-stages) · [Scripts](#assign-flight-scripts) · [Parts](#add-parts) · [Saves](#save-files)

## Start the demo

Use Linux or Windows on x86-64. Use a Vulkan 1.2 driver with 32-bit float controls. The display must support an RGBA8 or BGRA8 UNORM surface.

Extract the complete archive to a directory that you can write to. Keep the game files together.

- On Linux, use glibc 2.34 or later and the system Vulkan loader (`libvulkan.so.1`). Run `./apsides` in the package directory. For sound, use PipeWire, PulseAudio or ALSA.
- On Windows, open `apsides.exe`. Keep `SDL3.dll` next to it. If Windows cannot find `vulkan-1.dll`, install the Vulkan driver for your GPU.

On GNOME Wayland, install libdecor and its GTK plugin for the title bar and window borders. On Ubuntu, the packages are `libdecor-0-0` and `libdecor-0-plugin-1-gtk`.

### Build from source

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

The build initializes the Crust and SDL3 submodules. It builds the Crust seed and the local SDL3 library. Set `JOBS` to change the number of SDL build jobs. The default is eight.

To set the number of workers for the game, use `make run WORKERS=6` or `./build/apsides --workers 6`. Put `--workers` and the count before other options. The count includes the main thread. Use `--workers 1` to run on the main thread alone.

The first build downloads the LLVM release for [Linux](../tools/llvm/release.json) or [Windows](../tools/llvm/windows.json) and checks the SHA-256 digest of the archive. Use Python 3 with `tarfile.data_filter` to extract the archive. The tools use approximately 12 GiB on Linux or 4 GiB on Windows in `build/toolchains/llvm`. Subsequent builds use this local copy.

On Ubuntu 22.04, the system Python can reject the relative link to `liblldb.so` during extraction. If this occurs, use an updated Python 3.12 to extract LLVM. Run these commands in the repository root, then run `make run` again.

```sh
mkdir -p build/toolchains/llvm
cp tools/llvm/release.json build/toolchains/llvm/
python3.12 crust/tools/fetch_llvm.py release --profile linux_x64 --locked --directory build/toolchains/llvm
```

After you pull changes, run `git submodule update --init` before you build. This command selects the compiler and SDL3 versions for this revision.

On Wayland, use `wayland-scanner` 1.26.0 for a build without XML warnings. Version 1.22.0 generates the code but reports the `deprecated-since` and `frozen` attributes as unknown.

### Use the menus

Select an item with the mouse, or use **Up** and **Down** and press **Enter**.

- On the main menu, select **Vehicle Assembly** to enter the vehicle assembly building (VAB). Select **Quit** or press **Q** to close the game.
- In the VAB, select **Menu** to return to the main menu. The vehicle stays in the VAB.
- In flight or on the map, press **Esc** to pause. You can move the camera and press **M** to change the view while the flight is paused.
- Select **Main Menu** to suspend the flight. Select **Resume Flight** to continue from the same view. Before you quit, select **Save Mission** to keep your progress.
- Select **Return to VAB** to keep a launched vehicle in the mission and edit the design in the bay. If you have not pressed the stage button, this cancels the pad visit.
- Select **Retry from Pad** to restart only the selected flight with its original design and full tanks. The mission clock keeps its value.
- To remove the selected flight and its detached stages, select **Discard Flight** on the pause menu. Press **Enter** to confirm or **Esc** to cancel.

### Adjust the sound

Open **Options** with **O** on the main menu, in the VAB or on the pause menu.
Use **Left** and **Right** or click **−** and **+** to change the master volume in steps of 5%.
Set the volume to zero to mute the game. The game saves the setting in `volume.bin` in the SDL preferences directory.

In flight, you hear vibration from your vehicle. In an atmosphere, you also hear nearby engines and wind.
Move the camera to change the direction and level of external sounds. The map reduces the volume.
Time warp keeps the usual sound pitch. Pause stops the flight sounds.

If you see **AUDIO OFFLINE**, check the default playback device and restart the game.
The terminal shows the device error.

### Select a GPU

Select **Options** or press **O** on the main menu, in the VAB or on the pause menu. **Active** shows the GPU in use. Click a GPU name to save it, or use **Up** and **Down** and press **Enter**. Press **Esc** to return to the previous screen. Restart the game to apply the selection.

**Automatic** gives priority to discrete GPUs, then integrated GPUs. It uses software rendering last. For devices of the same type, it uses the first compatible device in driver order. If the saved GPU is unavailable, the game gives a warning and uses automatic selection for that run.

To select a GPU for one run, use `make run GPU=amd`, `make run GPU=intel` or `make run GPU=nvidia`. Use `make run GPU=auto` to ignore the saved selection for one run.

To select a specific device, run these commands from a terminal in your desktop session. Replace `1` with the number from the list. The numbers start at zero and can change when the driver order changes.

```sh
./build/apsides --list-gpus
./build/apsides --gpu 1
```

For the binary package, use `./apsides` on Linux or `.\apsides.exe` in Windows PowerShell.

The list includes only devices that can show the game on the current display. On a Wayland desktop, the game tries native Wayland before X11. If the list shows only `llvmpipe`, check for an X11 override in `SDL_VIDEO_DRIVER` or `SDL_VIDEODRIVER`. XWayland without DRI3 can prevent access to hardware GPUs.

### Display

Select **Full Screen** in **Options**, or press **F11** or **Alt+Enter** to switch between full screen and a window. The game saves the selection immediately and uses it at the next start.

You can resize the game window. The scene fills the display area. The controls stay at the edges of the window. A wider window shows more of the scene on each side. A taller window shows more above and below the vehicle.

Vulkan uses vertical synchronization. It selects mailbox mode when the display supports it. Otherwise, it uses FIFO mode. The game limits the frame rate to the refresh rate of the display that contains the window. If the display specifies no refresh rate, the game uses a limit of 60 FPS.

## First flight

Start on **Lyra** for this procedure. To change the launch site, press **B** in the assembly bay or click the body name next to **Enter Pad**. Check **Lift TWR** after you change the site. A vehicle needs more thrust than its weight to lift off. A retry uses the original launch site.

The preset ascent uses the local limits for a parking orbit. It selects a lower orbit on **Echo** and **Needle**. On **Hush**, it sets a periapsis target of 90 km to clear the atmosphere.

1. Select **Vehicle Assembly**. Keep the preset vehicle and its `ascent.crs` program. Press **]** twice to set a 30° inclination.
2. Press **Enter** to move the vehicle to the pad. Drag with the right mouse button to look around the rocket.
3. Press **Space** or click **Ignite**. Check that the mission clock starts and the altitude increases.
4. Press **M** to see the map. Press **.** three times for 10× time acceleration.
5. Watch the boosters and the core separate. The [ascent program](../controllers/ascent.crs) cuts thrust when the orbit is closed and the periapsis exceeds its target.
6. Find the lowest point (**PE**) and the highest point (**AP**). Check that **PE** is outside the thin blue circle for the atmosphere.
7. Press **Esc** to pause. Rotate the map to compare the orbit with the equator. Press **Esc** again to continue.
8. Press **/** for normal speed. Press **M** to see the rocket.

## Flight panes

Press **M** to switch between flight and the live map. The panes stay in position.
Click a button in the top row or press its function key to open or close
a pane. A line below a button shows that the pane is open.

Drag a pane by its title. Its edges snap to the sides of the screen and
to nearby panes. You can move each pane independently. Panes can overlap.
Click the visible part of a pane to bring it to the front. If a pane is
fully covered, close it and open it again. It returns to the same position.
Use the mouse wheel outside the panes to zoom.

| Key | Button | Instruments and controls |
| --- | --- | --- |
| F1 | LAND | Ground clearance, drift, slope and braking |
| F2 | NAV | Navball, altitude, speed, acceleration, SAS and RCS |
| F3 | LOG | Flight events and part failures |
| F4 | ORB | Orbit, close passes and the solar chart |
| F5 | SHIP | Propellant, temperature, battery, staging, guidance, gear and solar panels |
| F6 | TGT | Target, relative motion, closest approach and map reference frame |
| F7 | CMD | View, menus and scripts |
| F8 | NODE | Maneuver editor, burn helper and burn progress |
| F9 | DOCK | Ports, camera, alignment, capture and propellant transfer |
| F10 | SIM | Simulation time and limits on time warp |

The flight starts with **CMD** and **SHIP** on the left and **NAV** on the right.
Select a maneuver on the map to open **NODE**. You can then change the time
and velocity in either view. The port camera opens **DOCK**.

The top row shows the frame rate (**FPS**) at the right. After launch,
click **<** or **>** to change the warp speed. Click the multiplier to
return to 1×.

**T+** in the top row shows the time since launch. Read the clock as hours,
minutes and seconds. After 24 hours, the clock shows full days (**D**)
before the time. After 365 days, it also shows full years (**Y**).
For example, `1Y 12D 03:04:05.6` means 1 year, 12 days, 3 hours,
4 minutes and 5.6 seconds. All vehicles use the same time units on all bodies.
The map, the flight log and the maneuver editor use this clock format.

In **NAV**, **ALT M** gives the altitude of the centre of mass above the reference sphere of the current body. Near a solid surface, **AGL M** gives its height above the [local terrain](terrain.md). Both values are in metres. The feet or engine can touch the ground while **AGL M** is positive. The ocean supports a vehicle like solid ground.

**G** shows the acceleration that you feel in the vehicle. One g is 9.80665 m/s². On the pad, the reading depends on local gravity. In free fall, it is zero.

The graph shows the last 10 seconds of flight time. Each column gives the highest reading in 0.2 seconds. The grey line marks 1 g. The scale increases above 4 g. Hold **Tab** to see the maximum value. A new graph starts when you switch vehicles, retry a flight or load a mission.

## Fly to Loom and back

1. Start a new mission on Lyra. Use the first launch for this flight. In the assembly bay, press **L**, select **Stock Loom** and press **Enter**.
2. Keep the four fixed solar panels, saved heading, stages and three scripts. Press **Shift+Enter** in the bay. This activates the first stage at mission time zero. A delay on the pad will cause the program to miss the launch window.
3. Press **M**. Zoom out and hold **Alt** while you click the moon **Loom**. Select the moon before 610 s of flight time. Keep it as the target until the return burn ends.
4. Press **F3** to check for **LOOM TRANSFER**. Use **.** to accelerate time during coasts. Leave the maneuver nodes and controls unchanged. The [flight program](../controllers/loom.crs) uses the launch time and the stock parking orbit to set the departure.
5. Watch the lander enter low orbit around Loom and extend its legs. After landing, the vehicle waits until flight time 109,000 s before liftoff. It returns to Lyra and opens the parachute below 1 km above terrain.

If you see **MISSED LOOM WINDOW** or **SELECT LOOM BY T+610**, the flight program has stopped. Start a new mission to repeat the procedure.

## Read the orbital map

Press **M** to open the live map. Scroll out to see the moons and then the full Vesper system. Scroll in to examine a body. Drag with the right mouse button to rotate the view. The mission clock keeps its selected speed.

| Control | Effect |
| --- | --- |
| Right-click a point on your flight path | [Advance time to that point](#warp-to-a-point). |
| Middle-click a vehicle marker | Follow that flight. Keep control of the current vehicle and keep the current target. |
| Middle-click a body or click its name | Follow the star, planet or moon as it moves. |
| Click a diamond | Select a Lagrange point as the target. Click it again to clear the target. |
| Middle-click a diamond | Follow the point with the camera. |
| **Alt** + click a body, a diamond or a vehicle | Select the target. Repeat to clear it. |
| Click the violet **CA** ring | Follow the target and set the zoom to show the predicted pass. |
| Click **FRAME** in **F6 TGT** | Change the reference frame for the planned path. |
| **Alt+F9** | Show or hide nominal points in systems with several moons. |
| **Home** | Restore the orbit frame. Release the camera focus. Restore automatic zoom and the automatic forecast interval. |
| **Left / Right** | Halve or double the time to show after the last node on a system path. |
| **Alt+F8** | Pause the mission and open the [transfer preview](#preview-a-transfer). |

The camera keeps the selected object in the centre when you zoom. Flight instruments continue to show data for the vehicle you control. To edit a transfer, click its path at the applicable scale.

The solid line shows the vacuum coast from the current position and velocity. It starts in cyan and changes colour at each change of reference body. During thrust, **COAST IF CUT** shows the path for immediate engine cutoff. The prediction stops at **AIR** for atmospheric entry or **TERRAIN** for the terrain limit. The marker gives the speed in m/s relative to the centre of that body. The terrain limit is the maximum terrain height. The vehicle can travel farther before it touches the ground.

Move the pointer along the path to see the time to that point and the predicted speed in m/s. The speed indication can change where the path changes colour. Each section uses the centre of its reference body. Camera movement and the selected map frame have no effect on this value.

The blue dashed lines show the coast paths of released stages. A small amber dot marks the end of the coast. The thin blue circle shows the top of the atmosphere (**AIR LIMIT KM**). On an airless body, the circle shows the maximum terrain height (**TERRAIN KM**). Below this limit, only the stage marker stays on the map. The **PE M** and **AP M** readings are in metres. The gold dashed line shows the equatorial plane. The parts of a path behind the body are dark.

A coral ring marked **CA** shows the closest approach for the next pair of coasting bodies. **CLOSE PASS** shows the body numbers. Body 0 is the active vehicle. The numbers beside the stage markers identify the other bodies. Read the times to entry, closest approach and exit. **MIN M** gives the minimum distance between the centers of mass in meters.

The search covers up to two hours of coast inside the local gravity region. The warning distance is at least 25 m. It increases for large vehicles. The clock uses individual physics ticks throughout a close pass. The marker shows the closest approach if both bodies stay on their orbits. Parts can touch before the bodies reach the marker.

Watch for **VEHICLE IMPACT** if a part hits your vehicle. **DEBRIS IMPACT** indicates a collision between released bodies. An impact can change the orbit and spin of each body. **MOUNT FAILED** indicates that a load or an impact broke an attachment. The loose parts can hit the vehicle again immediately.

## Explore Vesper

In flight or on the map, press **Alt+F8** or click **SKY** in **F4 ORB**. The chart pauses the mission. On the pad and in the atmosphere, you can examine the bodies and their orbits.

The list starts with Vesper. Planets follow in order of increasing orbit size. The moons of each planet come directly after it.

Click a name or a marker to open a planetary system. Use **[** and **]** to select the previous or next body. Press **Backspace** to see all the planets. Drag with the right mouse button to rotate the view. Use the wheel to zoom.

| System | What to look for |
| --- | --- |
| Cinder | This airless planet always keeps the same side towards Vesper. The launch pad stays in twilight. |
| Flint | Pip follows a retrograde circle 6,200 km from the centre of Flint. Flint moves well above and below the orbit plane of Lyra. |
| Lyra | Loom goes around the home planet in about 27 hours. The distance between their centres is 9,000 km. |
| Reed | Reed and Bell orbit a point between them. Keel orbits the pair. |
| Veld | Kiln moves near the equator. Spindle crosses the poles. Rime travels in the opposite direction to Kiln. |
| Wisp | Echo follows a wide, inclined orbit around the ice world. |
| Veil | Needle orbits in the gap between the rings. Anvil turns once in 10 minutes. Hush has dense air. Exile follows a long retrograde orbit. |

Select a body to see its **Eccentricity**. A value of zero indicates a circle. Flint (0.24), Wisp (0.19) and Veil (0.30) follow ellipses about Vesper. Rime (0.23), Echo (0.34), Hush (0.06) and Exile (0.58) follow ellipses in their local systems. The speed is highest at the closest point of the orbit.

Select **Veil** and zoom in to see the rings. The rings cast shadows. A vehicle can cross them without damage.

To see the change in distance, select **Echo**. Press **Right** to advance the preview by one hour. Hold **Shift** and press **Right** to advance by one day. Watch the distance from Echo to Wisp.

The arrows show the direction of motion. The chart enlarges small bodies so you can select them. The solar view marks each planetary system at its centre of mass.

### Target a Lagrange point

Press **Alt+F8** and select a planet to see L1 and L2 for the star and the planetary system. L1 is between the star and the system. L2 is on the far side of the system. Both points are unstable. Use small burns to correct drift.

Select a moon to see its points with the bodies inside its orbit. Move the pointer over a diamond to see its number. Zoom in if the markers are close together.

- Cyan diamonds show exact solutions of the local gravity model. If the chart shows **UNSTABLE**, a small error can cause the vehicle to move away from the point.
- Press **F9** to show amber diamonds. These are nominal positions for the moon and the combined mass inside its orbit. Other moons can cause drift at these positions.
- The chart omits a point if its path can enter a gravity correction region or leave the local gravity field. For a planet, both points and their gravity transitions must fit between the local field and the neighbouring systems.

For a first flight, select **Loom**. Try L4 or L5. Small errors in position and velocity can cause the vehicle to move around these points. At L1, L2 and L3, check for drift and correct the flight path. For a more difficult flight, select **Pip**. All five points of the Flint and Pip pair are unstable.

Click a diamond to select it. For maneuver nodes, return to **M** and use [the approach display](#plan-an-approach). In the solar chart, press **R** to turn the chart axes with the selected planet or moon. For a planet, the positive X axis points away from the star. For a moon, it points towards the moon. The vehicle path uses the direction of this axis at each time on the path. On an elliptical orbit, the distance between the bodies changes. The points move along with the bodies. Press **R** again to return to inertial axes.

Use **END KM** and **REL M/S** to check the distance and relative speed at the end of a transfer. The target stays active when you close the preview. The live instruments use the current mission time. Press **O** to point at the target. Press **V** to change the velocity reference.

### Preview a transfer

Above the atmosphere, the chart starts with the position and velocity of the active vehicle. Each leg starts with an optional instantaneous burn. The vehicle then coasts. The preview ignores fuel limits, flight scripts and maneuver nodes on the live map.

| Control | Effect |
| --- | --- |
| **Right / Left** | Increase or decrease the leg duration by an hour. Hold **Shift** for a day or **Ctrl** for a minute. |
| **Up / Down** | Add or subtract 10 m/s along the initial velocity relative to **BURN FRAME**. Hold **Shift** for 100 m/s or **Ctrl** for 1 m/s. |
| **X** | Clear the burn and duration of this leg. |
| **Enter** | Use the predicted position, velocity and time to start the next leg. |
| **F8**, **M** or **Esc** | Discard the preview and return to the previous view. |

The chart starts the path in cyan. The colour changes when the vehicle enters or leaves the sphere of influence of a body. The cross marks the vehicle at the end of the path. Select the destination system to see the approach. For a stable local orbit, the chart shows up to one revolution before the selected time. The preview ends at the atmosphere, the terrain limit or the surface of the star. The cross shows the speed at this limit. Move the pointer along the chart path to see the estimated speed in m/s.

Live flight and the chart use the same [Vesper gravity model](forecast.md#use-the-vesper-system). Preview burns and elapsed time apply only to the chart.

### Fly a transfer

Press **M** to [plan a maneuver](#plan-a-maneuver). You can start in a parking orbit. Add prograde velocity until the path leaves the local gravity region. Scroll out to see the transfer around the star. Click the path to add a correction. Follow the destination body and zoom in to plan a burn on arrival.

Hold **Alt** and click a planet or moon to select it as the target. Repeat this action to clear the target. Use the middle mouse button to follow a body without changing the target.

### Plan an approach

Select a body, a Lagrange point or another vehicle. The violet **CA** ring marks your vehicle at the predicted closest approach. The violet diamond at the other end of the line marks the target at the same time. You can see a miss even if the path stays outside the sphere of influence (SOI).

Click the ring to examine the approach. Use **FRAME** in **F6 TGT** to change the view.

| Frame | Path |
| --- | --- |
| **ORBIT** | Each section moves with its reference body. |
| **TARGET** | The target stays at the centre. The axes keep their direction. |
| **PAIR** | The target stays at the centre. The axes turn with the planet and star or the moon and its primary. This frame is available for planets, moons and their Lagrange points. |

In each frame, you can insert, drag and adjust maneuver nodes. The burn directions and the predicted relative speed stay the same. Press **Home** to restore the orbit frame and keep the target.

| Reading | Meaning |
| --- | --- |
| **CA IN** | Time to closest approach |
| **MISS M** or **MISS KM** | Distance between the vehicle and the target at the indicated time |
| **CA M/S** | Speed relative to the target at closest approach |
| **SOI IN** | Time to the next predicted entry into the target SOI |
| **ALT KM** | Height above the nominal radius of a target body |

If the path stops at the atmosphere or terrain limit of the target, **ENTRY** gives the time and speed there. **END** gives the state at the forecast limit when the path has no complete pass. Press **Right** to extend a system path. The estimate for another vehicle covers up to two hours of coast.

**REL INC DEG** gives the angle between the two orbital planes. For a Lagrange point, use the plane of its pair. The map shows this angle when the two orbits have a common reference body. A value of 0° means that the orbits have the same plane and direction. A value of 180° means that the directions are opposite.

The violet **AN** and **DN** diamonds show where a coast crosses the target plane. **AN** is the ascending node. **DN** is the descending node. The map shows these marks only if the two orbits have different planes and a common reference body.

Click a diamond or its **AN** or **DN** label to add a maneuver at the crossing time. To decrease the inclination, start with **N-** at **AN** or **N+** at **DN**. When you change a burn, the map updates the crossings on the subsequent path.

The name beside **PATH** identifies the current reference body. In **ORBIT**, each section of the path stays with its own reference body when you zoom or move the camera. Two amber rings mark the same crossing, one in each reference frame. They can appear far apart because the bodies move before the vehicle reaches the crossing.

The map adds sections while **PREDICTING** is visible. You can edit the sections already on the map. If a coast repeats the same orbit, the map draws it once. The forecast continues to check for encounters and planned burns.

The map calculates the path through all reachable nodes. The automatic forecast then shows up to 730 days of coast. If the vehicle completes a revolution around a planet or moon, the automatic forecast ends there. If there are no nodes, the interval starts at the current time.

Press **Left** to halve the displayed interval or **Right** to double it. Use a longer interval to see more revolutions in a region where several bodies affect the flight. For a stable parking orbit, the map shows up to one revolution after the last burn. Read the interval in the [flight clock format](#flight-panes). **Home** restores the automatic interval and resets the camera. The forecast stops at the clock limit.

The flight display shows the present reference body, altitude in kilometres and speed in metres per second. The horizon and the prograde and retrograde holds use this body as their reference.

### Land on another body

You can launch and land on all 17 solid bodies. At low altitude, **AGL M** gives the height of the mass centre above the terrain. Extend the legs before contact. On a slope, wait for the vehicle to come to rest before you increase time acceleration.

| Bodies | Conditions |
| --- | --- |
| Lyra, Flint, Reed, Bell, Kiln, Spindle, Wisp, Hush | The atmosphere slows the vehicle. Check your speed during descent. Use thrust if the air is too thin for a parachute to slow the vehicle sufficiently. |
| Cinder, Pip, Loom, Keel, Rime, Echo, Needle, Anvil, Exile | There is no atmosphere. Use thrust to slow the vehicle. |
| Veld, Veil | Both giants have an atmosphere. You lose the vehicle if it reaches the lower limit of the cloud layer. |
| Vesper | Contact with the star destroys the vehicle. |

On **Anvil**, match the speed of the ground before landing. At the equator, the ground moves at about 1,047 m/s. A vehicle at rest on the pad has zero surface speed. The apparent gravity at the reference radius is 1.03 m/s² at the equator and 12 m/s² at the poles. **Lift TWR** uses the effective gravity at the pad. For an ascent in the direction of rotation, select a course of 180° in the bay. Check for a heading of 270°.

On an airless body, **Terrain Limit** marks the maximum terrain height. The solar chart stops at this height. Live flight uses the actual terrain. A hard impact can break the vehicle into parts. A vehicle at rest moves with the body until a force disturbs it.

### Use the landing instruments

Press **F1** or select **LAND** in flight or on the live map. Press **F1** again to close the pane. You can open the pane before descent. **NO RADAR** stays on until you enter radar range above a solid body.

- **VERT M/S** gives vertical speed. A negative value indicates descent. **DRIFT M/S** gives horizontal speed relative to the ground. The dial points north at the top and east at the right. The dot reaches the rim at 5 m/s.
- **CLEAR M** estimates the gap below the hull and the deployed feet. **SLOPE DEG** gives the terrain angle below the vehicle.
- The amber ring marks the estimated impact point if you cut thrust. An arrow points to a site outside the view in front of the camera. **IMPACT** gives the time to contact. **SITE DEG** gives the slope at the ring.
- **BRAKE M** gives the vertical distance to stop at full thrust. **NEED %** gives the throttle to stop at ground level if you start now. A value above 100% indicates insufficient power for this descent. **NEED KN** gives the required force when there is no common throttle estimate.
- **BURN IN** estimates the last time to start a full vertical burn. Reduce drift, point the thrust up and start early. Allow time to turn. Adjust throttle as you slow down. **TOO LATE** indicates that the stopping distance exceeds the estimated height.

The impact estimate uses gravity and surface rotation. It excludes drag, parachutes, structures and other vehicles. The brake estimate assumes constant mass and local acceleration. The panel gives guidance only. It never sends controls.

## Rendezvous

1. Launch two vehicles. Use **BAY** to keep the first flight when you prepare the second vehicle.
2. In the orbital map, hold **Alt** and click the other flight marker. A normal click transfers control to that flight. If markers overlap, press **Y** to go through the flights in launch order. After the last flight, **Y** clears the target. Each flight keeps its target when you switch vehicles or load a saved mission.
3. Find the violet dashed orbit. Read the angle between the two orbital planes in **REL INC DEG**. To decrease the angle, [plan a burn at a crossing](#plan-an-approach).
4. Adjust your [maneuvers](#plan-a-maneuver). The violet **CA** ring and diamond show your position and the target position at the predicted closest approach. Read the time from now in **CA IN**, the distance between the centers of mass in **MISS M** or **MISS KM**, and the relative speed at that time in **CA M/S**. Decrease both the distance and the speed.
5. For the final approach, press **/** for 1×. Check **REL M/S**. A positive **CLOSING M/S** means the range decreases. Press **O** to point the nose at the target. If a script controls steering, press **G** to stop the scripts first. The violet diamond on the attitude indicator gives the target direction. A bar across the diamond means the target is behind you.
6. Arm [RCS](#use-the-reaction-control-system) with **R**. Use short pulses to bring the cyan velocity ring toward the target diamond. Use **N** to brake when the nose points at the target. Reduce relative speed before the vehicles touch. A small closing speed can occur with a large sideways speed.

The estimate covers up to two hours. Both vehicles must be above the atmosphere. The calculation includes your planned burns and assumes the target coasts. It stops at atmospheric entry or the map limit. If a node blocks the plan, correct or delete that node. Check the estimate again after either vehicle changes course.

## Dock two vehicles

1. Launch two **Tandem** vehicles and complete a [rendezvous](#rendezvous) above the atmosphere. Each vehicle has RCS and one **DOCKING PORT** on top of the command pod. For a custom design, keep the top of the pod free for the port. Select **AUX** and install a pair of **RADIAL CHUTE** packs on the sides of the pod.
2. Select 1× with **/**. Press **X** to cut the throttle. Select the other vehicle with **Y**. Press **O** to point the nose at it. Use **[** or **]** to switch vehicles. Do the same on the second vehicle. Wait until both noses point at each other.
3. Press **Alt+F2** for the [port camera](#use-the-port-camera). Press **C** on one vehicle to arm its port. The instruments measure the distance and speed between the port faces. Positive **CLOSING M/S** means the ports move closer.
4. Switch on RCS with **R**. Use **J** and **L** to bring **RIGHT M** to zero. Use **I** and **K** to bring **UP M** to zero. Apply short pulses of **H** to approach and **N** to brake. Keep **PORT M/S** below 0.25 m/s.
5. Check for **DOCKED**. If the ports miss, use **N** to move back. Align the ports again. Press **C** to cancel an approach.

The ports lock automatically at a gap of 2.5 to 14 cm. The maximum lateral error at each port is 8 cm. The maximum angle is 4°. The maximum relative rotation rate is 0.05 rad/s. Both throttles must be at zero and all boosters must be off. A fast or incorrect approach can damage both vehicles.

### Launch with ports connected

1. Build one vehicle in the assembly building. Fit a **DOCKING PORT** on top of the pod or below a stack part. For a side connection, fit a **RADIAL PORT** to a cylinder. Use **X** to select symmetry.
2. Fit a second port of the same type to the first port. The two faces lock together. Fit a tank or a pod to the back of the second port. For a stack that is already complete, click an occupied lower socket with **DOCKING PORT** to insert both ports.
3. Save and launch the vehicle as usual. All sections use one name, one stage sequence and one set of flight scripts. Fuel can flow through the stack until you release the ports.
4. After liftoff, press **X** to cut thrust. Click either port or press **Alt+4** to select it. Check for **LOCKED TO PORT**. Press **C** to release this connection. For symmetric sections, release each pair separately.
5. Press **[** or **]** to switch flights. The section with the original pod keeps the name, flight number and scripts. The scripts switch off. The other section gets a new flight number and a name such as `Tandem-2`. It starts with zero throttle and no scripts.

Each section keeps its parts, remaining fuel and completed stages. When you retry a flight, only its section returns to the pad. You can save the mission before or after release.

### Select the ports

In the assembly building, install **DOCKING PORT** on the pod or **RADIAL PORT** on the side of a cylinder. Use **X** for symmetry. Each copy has its own part number. Leave space for approaching vehicles. To try a complete design, load **Station** with **L**. Press **Enter** to go to the pad. Press **Space** to start the ascent. The upper stage carries four radial ports and one nose port.

1. In orbit, select a flight with **Y**. The game selects the first free target port if one is available.
2. Open **F9 DOCK** to see the port rings. Click your port in the external view or press **Alt+4** to select the next one. The cyan ring and **FROM** identify the source.
3. Click a port on the target flight or press **Alt+F5**. The violet ring and **TO** identify the destination. An amber **TO** indicates an occupied port. You can also click **FROM** or **TO** in either view. A change of port cancels an armed approach.
4. Press **Alt+F6** for **CONTROL FROM HERE**. The selected port sets the axes for steering, SAS, the attitude indicator and manual RCS. **H** moves the vehicle out along the port axis. For a radial port, the top of the camera points toward the nose. Press **Alt+F6** again to return to the vehicle axes. On the original vehicle, you can also click the pod.
5. With pod control, **O** points the nose at the target vehicle. With port control, **O** aligns your port with the opposite of the target port axis. Use translation to bring the centers together.

### Use the port camera

Select a free source port above the atmosphere. Press **Alt+F2** or select **CAM** in **F9 DOCK**. This action also selects port control. Press **Y** to select a flight with a port. You can inspect the approach before you arm the port. Both ports must be above the atmosphere for capture.

The white crosshair shows the axis of your port. The green brackets show the center of the other port. If the target moves outside the central area, an amber arrow gives its direction. If **TARGET BEHIND** appears, check the approach direction in the external view.

| Instrument | Action |
| --- | --- |
| **TRANSLATE** | Switch on RCS with **R**. Use **J** or **L** to move left or right. Use **K** or **I** to move up or down. Tap the key on the side of the green dot. Brake with the opposite key. The inner ring is 8 cm from the center. |
| **ROTATE** | Use **A** or **D** to turn left or right. Use **S** or **W** to point up or down. Turn toward the amber dot. The inner ring shows a total angle of 4°. |
| **GAP M** and **CLOSING M/S** | Use **H** to move forward and **N** to brake. A negative closing speed means the distance increases. |
| **DRIFT M/S** and **PORT M/S** | Reduce sideways motion. Keep the total relative speed at or below 0.25 m/s. |
| **SPIN DEG/S** and **ROLL DEG/S** | Reduce the relative rotation rate to less than 2.86°/s. The roll rate is the signed component about your port axis. The ports can lock at any roll angle. |

For small corrections, press **Caps Lock**. Check for **FINE** next to the RCS controls. Each manual rotation or translation command has 10% of its usual strength. Press **Caps Lock** again for full control.

Keep both dots near the center. At large errors, the dot stops at the outer edge. Use the numbers to monitor the correction. Check the message below the crosshair. The target must also face your port.

Press **Alt+F2** to return to the external view. The camera switch keeps the selected reference and arm state. Capture on the selected port returns you to the external view automatically.

### Plan a rendezvous

Use [rendezvous.crs](../controllers/rendezvous.crs) for two nearby vehicles in vacuum orbits. The script plans a departure burn and an arrival burn. Both burns can change the orbital plane. The target must coast at a constant rotation rate. The script assumes that the path is clear.

1. Cut thrust on both vehicles. Use **T** on the target to stop rotation. Press **T** again to release the hold. Select the chaser. Use **Y** to select the target. For docking, select the ports with **Alt+4** and **Alt+F5**.
2. Remove future nodes. Switch off `maneuver.crs` with its number key if you want to review the plan before execution. An active burn controller follows new nodes automatically.
3. Press **Alt+F7**. Select `rendezvous.crs` and press **Enter**. Close the manager with **Esc**. Check **F3** for **TRANSFER PLANNED** or the reason for a stop.
4. Press **M**. Check **TOTAL DV M/S**, the distance at final cutoff (**ARRIVE M**) and the relative speed (**ARRIVE M/S**). **MISS M** gives the minimum distance during the closest approach search. It can differ from the distance at cutoff.
5. Check both nodes with **PgUp** and **PgDn**. The first burn is centered 60 seconds after planning starts. Check fuel, ignition times and clearance. The map uses the actual burn duration. A long burn can cause a large error in the transfer.
6. To fly the plan, enable or load [maneuver.crs](../controllers/maneuver.crs) before the turn starts. To continue directly to docking, switch on **RCS** with **R**, arm capture with **C** and load `docking.crs` after the nodes appear. It waits until two seconds after the predicted final cutoff. A node edit during this wait cancels the approach.

The aim point is 50 m from the target center in the predicted direction of the port. The chaser matches the velocity of that point. Without a port, the script uses the initial direction from the target to the chaser. If the target maneuvers, stop the burn controller, delete future nodes and restart the planner. Use **X** to stop thrust. Check the [final approach requirements](#fly-the-final-approach-with-a-script) before you arm capture.

### Fly the final approach with a script

Use [docking.crs](../controllers/docking.crs) after rendezvous. Start in front of the target port, within 100 m. Check that the approach path is clear. The script uses the two port faces for guidance. It cannot plan a route around an obstruction.

1. Select the target with **Y**. Use **Alt+4** and **Alt+F5** to select the two ports. Check **FROM** and **TO**. Point the ports approximately at each other.
2. Cut main thrust on both vehicles. Stop any other guidance script. Switch on **RCS** with **R**. Check the monopropellant supply. Use a layout that can translate on all three axes.
3. Press **C** to arm capture. Press **Alt+F7**, select `docking.crs` and press **Enter**. Close the manager with **Esc**.
4. Use **Alt+F2** to monitor the approach. The script turns your port toward the target and corrects sideways drift. It reduces the closing speed as the gap decreases. The usual speed, angle and offset limits apply.
5. Check **F3** for **DOCK COMPLETE** or the reason for an abort. To cancel before capture, press **C**. Use manual controls to brake if necessary. After capture, **C** releases the connection.

A change of target or port cancels the approach. Manual translation also stops the script. If the target spins faster than 0.04 rad/s, the script disarms capture and tries to brake for up to eight seconds. If the jets lose authority, take manual control. To restart, select the ports, arm capture and press the script number.

### Operate a docked assembly

All connected vehicles move and turn as one unit. Press **[** or **]** to select a flight. The game cuts thrust and releases the attitude hold on the vehicle you leave. Each vehicle keeps its own control reference.

* Press **R** to switch RCS for the assembly. If any vehicle has RCS on at capture, RCS stays on. Each set of jets uses its own tanks. **MONO KG** shows the total supply on vehicles with jets.
* Use **W S**, **A D** and **Q E** to turn. All reaction wheels assist the turn. Press **T** to hold the attitude. Orbital speed, prograde, retrograde and the orbital path use the center of mass of the assembly.
* Use **H N**, **J L** and **I K** to move with RCS. Press **Caps Lock** for small corrections. The throttle controls the engines on the selected vehicle.
* To add another vehicle, select a free port and a new target. You can change targets without releasing any connections. For an incoming flight, select the station and a free station port from that flight.
* Select a connected **FROM** port to transfer propellant. Check the vehicle name under **DOCKED**. Press **Enter** for up to 100 kg of fuel and oxidizer or **Backspace** for up to 10 kg of monopropellant. The pump divides the load in proportion to the free space for each liquid. Each liquid goes into its own compartment. The transfer stops when the supply is empty or the matching compartments are full. Switch vehicles to reverse the transfer.
* Cut thrust with **X**. Press **C** to release only the selected connection. If this divides the assembly, the ports push the two sections apart at 0.20 m/s. Loss of a port releases its connection. Atmospheric entry releases the connections to other flights.

A burn or a fast rotation can overload a connection. **DOCK OVERLOAD** in the flight log identifies the port on each flight. A failed lock opens without a push. If another lock holds the vehicles together, it takes the load.

You can use physical time warp and save the mission while docked. Each flight keeps its launch number. Docking stops script control. Scripts that subscribe to [connection events](flight-controllers.md#docking-telemetry-and-events) show **WATCH**. Disconnect the vehicle before you activate a stage, retry a launch or discard the flight. After release, use the number keys to start the scripts you need.

## Plan a maneuver

1. When the vehicle is above the atmosphere, press **M**. Move the pointer near the path. A ring in the colour of the path surrounds a plus sign where a click will add a node. **T-** shows the time to that point in the [flight clock format](#flight-panes). The value to its right gives the predicted speed in m/s. Click to add the node. Drag the numbered center along the path to change the time.
2. Drag a handle away from the node to increase the change in velocity in that direction. One display unit changes the velocity by 1 m/s. For fine adjustment, hold **Alt** when you start the drag. Each display unit then changes the velocity by 0.001 m/s. Drag back to decrease it.
3. Check the solid yellow line. It shows the path from ignition to cutoff. The next coast starts at cutoff. Each planned coast has a different colour. Dashed lines show these coasts at all zoom levels.
4. Click a coast segment to add another node. Each node uses the orbit that results from the previous maneuver. Drag a node between its neighbors to change its time. Changes to an earlier node keep the times of the later nodes.
5. Click a numbered center or use **Page Up** and **Page Down** to select a node. Press **Delete** to remove it. Click empty space to hide the handles.

| Handle | Direction at the node |
| --- | --- |
| P+ / P- | Along the velocity / against the velocity |
| N+ / N- | Orbit normal / opposite orbit normal |
| R+ / R- | Outward / inward in the orbital plane, perpendicular to the velocity |

For precise changes, select a node and use the **F8 NODE** pane in either view. Use the **<** and **>** buttons at the bottom of the panel to set the velocity step on the left and the time step on the right.

- Use **−** or **+** on **PROGRADE**, **NORMAL** or **RADIAL OUT**. Each click moves that component to the next multiple of the step. For example, with a step of 0.1 m/s, **−** changes 0.035 m/s to zero. A second click gives −0.1 m/s. Click **0** to clear only that component.
- Use **−** or **+** on the **T+** row to move the node earlier or later by the selected time step. The other node times stay fixed. Keep the node in the future and between its neighbours.
- You can also turn the mouse wheel over a row. Scroll up to increase the value or down to decrease it.

The initial steps are 0.1 m/s and 1 s. The velocity steps range from 0.001 to 100 m/s. The time steps range from 0.1 s to one day.

Drag the centre or the number of a node along the incoming coast. The node stays on that section when two paths cross. On a closed local orbit, drag past the start of the orbit to move to the next revolution. Drag back to return to the previous revolution.

On a system path, **REFERENCE** identifies the body that determines the handle directions at the selected node. A drag stops at a break between reference frames. To plan a burn on the other side of a crossing, select that section of the path.

Read the values for the selected node.

| Label | Value |
| --- | --- |
| IN or AGO | Time to or since the centre of the burn |
| T+ | Time from launch to the centre of the burn |
| DV M/S | Requested velocity change in m/s |
| IGN IN | Time to ignition |
| IGN SUN REQ | Time to ignition. The vehicle needs solar energy before cutoff. |
| BURN | Time from ignition to cutoff |
| PROP KG | Total mass of fuel and oxidizer necessary for this burn in kg |
| FINAL AP KM, FINAL PE KM | Predicted altitudes after the last burn in km |
| AIR IN | Time to atmospheric entry |
| TERRAIN IN | Time to the maximum terrain height on an airless body |

The prediction uses the active liquid engines at full thrust. It reduces thrust on the last step if necessary. It includes gravity and the decrease in mass. Each burn uses the fuel that remains after the previous burn. The vehicle must point in the specified direction at ignition and keep that direction through cutoff.

The map checks the charge from the current time through each cutoff. **NO ELECTRIC POWER** means that the present configuration cannot supply power through the burn. Move the node to an earlier time or extend the panels. For a new flight, add a battery, an RTG or solar panels in the bay.

**NEEDS SUN** means that the batteries alone cannot supply the full interval. The map keeps the planned path. The available sunlight depends on the panel direction, distance from the star and eclipses. Check the charge again before ignition. If the maneuver script stopped scheduling after a power warning, edit the node or switch the script off and on after you restore power.

You can fly manually or use a script. The map uses the actual vehicle state after the node time. Check the orbit after each burn.

### Monitor a burn

Open **F8 NODE** to monitor the burn. The helper starts 60 s before predicted ignition. If the engine has no burn solution, the panel uses the node time. The vehicle must be in free flight above the atmosphere. The node must have a nonzero velocity change and a valid orbital plane.

To change the helper for one maneuver, select the node on the map. Use **PgUp** or **PgDn** to select a node without a visible marker.

- Select **HELPER ON** to start now or to resume a measurement. Only one helper can measure thrust on a vehicle at a time. If you switch to another node, the previous helper stops.
- Select **HELPER OFF** or **DISMISS** to stop measurement, remove the yellow ring and disable the manual warp alert for that node. The maneuver and its script stay active.
- If neither button is highlighted, the helper starts automatically. A node with zero velocity change has no helper.

1. Read **IGN IN** for the time to ignition. **T-** and **T+** give the time before and after the centre of the burn.
2. Point the nose at the yellow ring with three lines. A cross in the ring shows the opposite direction. Turn until the ring has no cross. Keep the ring at the centre of the navball.
3. Compare **SPENT M/S** with **PLAN M/S**. The first value includes engine thrust and RCS translation only while the helper is on. **LEFT M/S** gives the size of the necessary correction. The bar fills as this correction decreases.
4. Decrease thrust as **LEFT M/S** approaches zero. If you thrust in the wrong direction or go past the target, the correction increases. The ring shows the new direction. Check the orbit after cutoff.

The map keeps a yellow ring at the node after the vehicle passes it. Click the ring to select the node. You can resume a dismissed helper after the node time if it had a target. It keeps the original target and the measured velocity change. If you edit the node, the old measurement is cleared. A disabled helper stays off. To cancel the maneuver, delete the node.

The panel changes to the next maneuver when its countdown starts. It waits until the predicted cutoff of the previous burn. Use **PgUp** or **PgDn** to see the result for an earlier node. Each vehicle keeps its own readings when you change vehicles or save the flight. Measurement stops while the vehicle is docked.

### Execute a maneuver with a script

1. In the assembly bay, press **G**. Keep `ascent.crs` on the preset rocket. Select [maneuver.crs](../controllers/maneuver.crs), press **Space**, then press **Enter**.
2. Launch and wait for the ascent script to cut thrust. Open the map. For a first test, put the node 150 s ahead and add 24 m/s prograde, 15 m/s normal and 5 m/s radial out.
3. Check that the maneuver script is on. The script calculates when to start the turn from the ignition time on the map. A heavy vehicle can start much earlier than a light vehicle. Watch the flight log for alignment, ignition and cutoff.
4. To cancel a planned burn, delete the node or switch off the maneuver script. If the burn has started, press **X** to cut liquid thrust and switch off all active scripts.

Allow time to turn and stop the rotation between burns. The script cuts liquid thrust for the turn. It checks the direction and rotation rate before it starts the engine. **NO TURN SOLUTION** indicates that the script cannot calculate the turn or that ignition time has passed. **ALIGNMENT ERROR** indicates too much rotation at ignition or a pointing error during the maneuver. Move the node to a later time and check the new plan. It can execute subsequent nodes. It keeps the same stage.

**BLOCKED AT NODE** gives the first node with no solution. For **INSUFFICIENT PROPELLANT**, decrease the velocity change. For **BURNS OVERLAP** or **IGNITION PASSED**, move the node to a later time. The path ends at atmospheric entry, the terrain limit or the forecast clock limit. The calculation excludes collisions with other vehicles. If a node is beyond that point, change the previous maneuver or delete the node.

Each flight keeps its plan in the mission save. Retry clears the plan for that flight.

## Heat during flight

Open **F5 SHIP** to see the part closest to its temperature limit.
The display gives the part number, the hottest region, the temperature
and the limit in kelvin. **K/S** gives the change in peak temperature
per second during the last simulation interval. A negative value
indicates cooling. Point to the reading to mark the part in pink.
On a command module, **BASE**, **WALL** and **NOSE** identify the three
surface regions. **SKIN** indicates a single surface. **CORE** indicates
the interior. A custom part can have different region names. The bar
shows the rise from 290 K to the limit.
It turns amber at 75% and red at 90%.
Select **HEAT** in the pane header to see the temperature of each
surface region on the vehicle in flight view. Blue indicates a cold
surface. The color changes through cyan and yellow to red as the
surface approaches its limit. Check the reading for the core.
Select **HEAT** again to restore the usual colors.

Open **F3 LOG**. Look for **HOT** at a warning or **FAILED** at a thermal
failure. Each entry gives the part number, region and main heat source
at the event. **AIR** indicates airflow, **THRUST** indicates propulsion
and **STAR** indicates sunlight. **INTERNAL** indicates a rise from
a heat source in the vehicle or from heat transfer. **STORED** indicates
no new rise from these sources.

During a fast atmospheric entry, a bright arc forms in front of the vehicle.
The wake points downstream. The plasma fades when aerodynamic heating
decreases. A hot surface can still glow red after the wake disappears.
Use the temperature bar to check the margin to the part limit.

### Select a heat shield

Fit a **HEAT SHIELD** below the command module. Use **AUTO** to match
the 1, 2, 3 or 4 m stack diameter. You can also set the diameter manually.
Put the separator below the shield and the parachute above the module.
Keep the shield attached when you release the propulsion stage.

Select **COATING** in the assembly bay. The table gives the masses for
a 2 m stack. Double the diameter to get four times the mass.

| Setting | Initial mass | Coating | Use |
| --- | ---: | ---: | --- |
| REUSE | 220 kg | None | Repeated shallow passes |
| LIGHT | 135 kg | 20 kg | Low mass for a single return |
| STD | 175 kg | 60 kg | More margin on a fast return |
| HEAVY | 255 kg | 140 kg | Fast, steep entries |

Open **F5 SHIP**. **COAT P** identifies the coated part that receives
the most heat from the air. Read the remaining mass in kg and the loss
rate in kg/s. **LOWEST** shows the region with the smallest percentage
of coating left. Point to these readings to mark the part in pink.

Select **COAT** in the pane header. Aqua indicates a full supply,
yellow indicates half and red indicates an empty region. Gray marks
surfaces that had no coating at launch. Select **COAT** again to see
the scorch marks. Each region darkens as it loses coating.
**F3 LOG** shows **COATING SPENT** when the last region runs out.
Cooling between passes cannot replace the coating.

- Retract the legs. Hold retrograde so the shield faces the airflow.
  Parts outside its outline can still overheat. For a shallower approach,
  allow time for another orbit. The vehicle cools between passes.
- If the engine core gets too hot, reduce thrust or press **X** to cut
  the throttle. The surface can continue to get hotter after cutoff.
- Near Vesper, sunlight heats all parts equally. Neither a shield nor a
  change in attitude blocks this heat. Move farther from the star or
  enter the shadow of a planet or moon to cool the vehicle. Beyond
  3.2 Gm from Vesper, sunlight still supplies power to the panels.
  The stellar heat input is zero there.

On Cinder, the star stays in the same position in the sky. To try a launch,
press **B** in the assembly bay until you see **CINDER**. On the pad you
can see part of the star. In full sunlight a cold pod reaches its failure
temperature in about 13.5 minutes. Land on the dark side to cool the
vehicle. Check the battery before descent. The panels cannot recharge
there.

At 1,000× warp or faster, a new temperature warning or a heat failure
on the active vehicle returns the clock to 1×. Check the flight log before you resume
warp.

Ordinary parts fail at 1,100 K. The reusable shield fails at 1,800 K.
The coated plate fails at 1,250 K. Its coating starts to wear at 950 K
when the air heats the surface.
An overheated part can break away with the parts attached to it.
If the command module fails, you lose control.

## Nuclear transfer stages

Select **LIQ** in the bay. Use a nuclear thermal rocket (NTR) for a
long burn in space. Each engine has a specific impulse of 897 s.
Set the connected tanks to **AUTO**. The engine uses only fuel
(hydrogen). Oxidizer stays in the tank.

| Engine | Mass | Length | Thrust | Heat at full power | Recommended pair |
| --- | ---: | ---: | ---: | ---: | --- |
| 2M NTR ATOM | 1,600 kg | 4.8 m | 64 kN | 20,275.2 kW | 2 × HEAT WING |
| 3M NTR QUARK | 3,600 kg | 7.2 m | 144 kN | 45,619.2 kW | 2 × HEAT WING XL |

The ATOM has yellow panels. The QUARK has orange panels. Both have
a black diamond between two jaws above a band of diagonal stripes.
For a pair of engines, select **2X** and click the tank wall.
The reactor jacket attaches at the selected height. Allow space below it for the nozzle. Use the radiator
quantity in the table for each engine.

Use an uncooled engine only for short corrections. In a test with a
cold engine at 290 K and full throttle, the warning came after 30 s.
The engine failed after 40 s. A folded pair on the engine added
thermal mass. The warning then came after 47 s and the engine failed
after 63 s. Folded wings on a tank gave no extra time. A hot restart
gives you less time.

1. Select the engine. Read **TARGET W/K** for the cooling rate at full power.
2. Select **AUX** and set symmetry to **2X**.
3. Attach the wings to the upper engine casing or to a tank or
   structural section in the same stack. Keep the wings on the
   engine side of a docking joint.
4. Press **P** to check clearance. Keep the wings folded during launch.
5. In space, press **0** to deploy the wings before a long burn.
6. Monitor the core temperature in **F5 SHIP**. The warning starts at
   770 K. Reduce throttle or press **X** to stop heating. The engine
   fails at 930 K. Leave the wings open to cool the engine after cutoff.

| Radiator | Mass per wing | Span | Travel time | Cooling per open wing |
| --- | ---: | ---: | ---: | ---: |
| HEAT WING | 450 kg | 9.6 m | 8 s | 23,040 W/K |
| HEAT WING XL | 1,012.5 kg | 14.4 m | 12 s | 51,840 W/K |

The target assumes 290 K surroundings. It gives the radiator capacity
that removes the full heat input at the warning temperature.
Allow more capacity near the star. Cooling increases with the exposed
area. A folded wing adds thermal mass and gives zero radiator cooling.
The wings stay parallel to the vehicle axis. They work in shadow.

**COOL VIA STACK** means the engine can circulate coolant through
the connected interior. The pump runs automatically while the stack
has active radiator capacity. It continues after cutoff. It uses no
battery power. Tanks and structural parts on this circuit get hot.
The pump cannot use wings across a docking joint or an insulated
mount. When a stage separates, its radiators leave the circuit.

## Electrical power

Each stock command module starts with 60 Wh of charge and uses 10 W.
It can operate for six hours without sunlight. Add a **BATTERY** in
the stack for 300 Wh more. The battery starts full.

For continuous power, install an **ISOTOPE RTG** in the stack.
It has a mass of 15 kg. It supplies 30 W and produces 500 W of heat,
even in shadow or with a full battery. One stock pod leaves 20 W
to charge the battery. Damage to the generator stops both outputs.

For a small probe, select the RTG and attach a **RADIATOR** to its side.
This 18 kg part removes 20 W per kelvin above the local temperature
from sunlight and ambient conditions. The RTG mount conducts only
1 W per kelvin. A radiator on the other side of that mount has less
effect. Check **F5 SHIP** during a long coast. The RTG gives a warning
at 710 K and fails at 850 K.

For more cooling, select **AUX** and then **FIN RADIATOR** in the bay.
Set **HEIGHT** along the hull and **LENGTH** out from the hull.
Each fin supplies 20 W/K per square meter of height times length.
The size controls show the mass and cooling rate for one fin.
Use symmetry to install a group. You can change both dimensions
for the full group after installation.

For example, set the height to 0.4 m and the length to 2 m.
Install four fins on the RTG for a total of 64 W/K.
Allow space for the fins between the tank and any side boosters.
Long fins increase drag and can hit other parts.

Attach panels to the side of a tank. Use symmetry to put fixed panels
on opposite sides. The table gives full output at the orbital distance
of Lyra with the cells toward the star.

| Part | Mass | Output | Extension | Travel time |
| --- | ---: | ---: | ---: | ---: |
| SOLAR PANEL | 12 kg | 200 W | Fixed | — |
| SUN TRACKER | 32 kg | 320 W | 2.4 m | 3 s |
| LARGE ARRAY | 80 kg | 1,000 W | 4.8 m | 5 s |
| ORBIT ARRAY | 220 kg | 3,200 W | 9.6 m | 8 s |

Press **P** in the assembly bay to see all folding panels at full extension.
Solar arrays and radiator wings start folded on the pad.
Press **9** to select each panel in turn and return to **ALL PANELS**.
**SOLAR** identifies an array. **COOL** identifies a radiator.
Press **0** to deploy or retract the selection. If the selection has
mixed positions, **0** deploys all selected panels. The bar shows mean
extension. Panel motion and battery use start on the pad.
A script can change the setting on its next call. Use **1** to **8**
to stop the applicable script before manual control.

Retract the panels before atmospheric entry. Air loads can break the
mounts. Springs can deploy the panels with an empty battery. If power
fails during retraction, the springs open the panels again.

The folded plates move out of the housing together. Then the array
unfolds and turns toward the star. Each plate keeps its full width.
During retraction, the plates align with the housing before they enter it.
Press **0** during travel to reverse the selected array.
Output increases in proportion to the exposed area.
The game uses individual ticks during movement. Output decreases
with the square of the distance from the star. Planets and moons can
block sunlight. Vehicle parts cast no shadows on the panels.

Read **BAT %** for charge and **NET W** for generation minus demand.
A positive value at full charge indicates unused power. Each connected
stack shares its batteries. After separation, each battery stays with
its part. Vehicles that dock in flight keep separate circuits.

At **NO POWER**, the liquid engines stop. The vehicle loses steering,
staging, RCS and powered controls. Solid motors continue to burn.
The orbit and the clock continue. Scripts can monitor the vehicle.
When the panels supply more than the load, controls return. Set the
throttle again and enable the required attitude controls.

## Time warp

### Warp to a point

1. Press **M** to open the live map.
2. Right-click a point on your path. To select an event, right-click its marker. You can select **AP**, **PE**, **AN**, **DN**, **CA** or an amber ring at a change of reference body.
3. Check **WARP T-** in the top row for the time remaining. Press **/** to cancel.

The game selects the speed and returns to 1× at the last tick at or before the selected time. The stop time stays fixed if the vehicle changes course. A second right-click on the path sets a new stop time. Use **,** or **.** to take manual control of the speed.

### Warp to ignition

Select a maneuver with a nonzero velocity change. Use the arrows beside **WARP TO BURN** to set the time before ignition. For example, **−30 S** gives you 30 seconds to prepare. Select **WARP TO BURN**. The initial setting is 60 seconds. If the stop time has passed, select a shorter interval.

This setting replaces the manual warning for the selected burn during this warp. Earlier manual warnings for other burns still pause the mission. If you or a script change or delete the selected node, the game cancels the warp. The burn helper and flight scripts keep their settings.

If you save during either type of automatic warp, the saved mission resumes at 1×.

### Set the speed manually

Press **.** to increase the time multiplier and **,** to decrease it. Press **/** to return to 1×. At 2×, the game requests 120 physics ticks per second. Each tick still advances the simulation by 1/60 s. The same rule applies if only a released stage needs physics.

A **red multiplier** shows the rate achieved when the last update fell short. The selected rate stays in effect. The game tries to reach it again on the next frame. Pause to check the selected rate.

Above 1×, the game pauses 60 seconds before the first manual ignition on any flight. If less time remains, the game pauses immediately. Check the flight number and the node number. Select **Resume at 1×**. Switch to that flight if necessary. The selected rate stays on the display until you resume.

Press **.** again to increase the speed. The game gives one warning per node and keeps the burn helper active. If you move the node to a different time, the game gives a new warning. You can adjust the velocity without a second warning. The mission file stores which warnings you received.

The pause applies to a free vehicle under manual control. An active flight script controls the flight clock through its callbacks. Disable all active scripts to get the manual warning.

A docked assembly can coast after the joints settle. Each flight must have one body in a parking orbit. Release attitude hold and stop thrust. Steering, thrust or a close approach starts detailed simulation again.

For a long coast, cut thrust and release attitude hold. Keep the active vehicle at low spin. The game can advance directly along the orbits when all bodies in flight can coast and turn freely. At 1,000× and above, the update ends when a coast changes to detailed flight. For a predicted close pass, it ends just before entry. The next update uses the same selected rate. Reduce the rate before a maneuver or landing.

### Diagnose slow time warp

Press **F10** in flight or on the live map. The panel collects data after
ignition. It keeps up to 4,096 frames from the last 10 seconds of real
time in flight. Press **F10** again to stop collection and clear the data.

The panel shows the slowest simulation update in the last 200 ms.
Press **F12** to inspect the slowest update in the full history. The
simulation continues while the display is frozen. Press **F12** again
to resume collection.

1. Compare **ACTUAL X** with **REQUEST X**. **TICKS** shows the number
   of completed ticks and the number due. **DEADLINE** means that the
   update ran out of time with ticks left. **OVER BUDGET** means that
   the last batch finished late. **COAST EXIT** marks a switch to
   detailed physics at high speed.
2. Check **BATCHES** and **SINGLE TICK**. The simulation can advance
   many ticks in one batch during a coast. The table shows up to three
   of the shortest limits that the scheduler found during the update.
   Check the flight number. A different flight can limit the entire
   mission. **BODY 0** is the main vehicle. **DEBRIS** identifies a
   detached body. **PAIR** gives both body numbers for a close pass.
   Use **F7** to identify a script by its slot number.
3. Check **SIM MS** against **BUDGET MS**. Each row gives the elapsed
   time for one part of the update, including waits for workers.
   Rendering is separate. **AVG**, **P95** and **MAX MS** give the
   mean, the 95th percentile and the maximum for the full history.

Read the graphs from left to right. Each column covers 100 ms. The top
graph shows the slowest update in each column. The colors match the
timing rows. The red line shows the budget for the selected update.
The other graphs show the time multiplier and the mean number of ticks
per batch on logarithmic scales.

## Fly the vehicle

The controls use the vehicle axes. The camera moves independently. The attitude indicator shows the sky in blue and the ground in orange. The amber mark at the center shows the nose direction. The green circle shows the direction of travel. If the velocity points behind the vehicle, a red cross shows the opposite direction. The pink mark shows the guidance target.

| In flight | Action |
| --- | --- |
| W or S | Pitch down or up |
| A or D | Yaw left or right. At launch, D turns the nose east. |
| Q or E | Roll left or right |
| Left Shift or Left Ctrl | Increase or decrease liquid engine throttle |
| X or **X CUT** in **F5 SHIP** | Set liquid engine throttle to zero and switch off automatic control. Solid motors keep burning. |
| Z | Set full throttle. |
| Space or the stage button | Activate the next numbered group |
| T | Switch the stability assist system (SAS) on or off. Keep the selected mode. |
| Hold F | Temporarily reverse the SAS setting during manual flight |
| HOLD, PRO, RET, TGT in F2 NAV | Select the attitude reference and switch SAS on. |
| 1 to 8 | Switch one script on or off |
| Alt+F7 | Open or close the script manager for this vehicle |
| Alt-click a flight marker | Select that target or clear the same target. |
| Y | Select the next target or clear the last target. |
| V | Switch the speed display, velocity ring and prograde and retrograde holds between orbital and target-relative velocity. |
| O | Select TGT to point at the target or align the selected ports. |
| Caps Lock | Switch manual rotation and RCS translation between full strength and 10% (**FINE**). |
| Alt+F2 | Switch between the port camera and the external flight view. |
| Alt+4 or Alt+F5 | Select the next source or target port. |
| Alt+F6 | Switch control between the selected port and the pod. |
| C | Arm or disarm the selected pair of ports. Release the selected connection after capture. |
| Enter while docked | Take up to 100 kg of fuel and oxidizer. |
| Backspace while docked | Take up to 10 kg of monopropellant. |
| R or the RCS button | Arm or disarm the reaction control system (RCS). |
| H or N | Move forward or backward along the control axis. |
| J or L | Move left or right. |
| I or K | Move down or up. |
| U | Extend or retract the legs and wheels on the main vehicle. |
| G | Switch all active scripts off. If all scripts are off, switch on all available scripts. |
| M | Switch between the vehicle and the orbital map |
| F3 or **F3 LOG** | Open or close the flight log. |
| F10 | Open or close [simulation diagnostics](#diagnose-slow-time-warp). |
| F12 | Inspect the slowest recorded update or resume collection. |
| Hold Tab | Show flight data and key controls. On the map, also show the color key. |
| Right drag or mouse wheel | Rotate the view or change the zoom |
| , or . | Select a time multiplier from 1× to 1,000,000× |
| / | Return to normal speed |
| Esc | Pause or resume |
| [ or ] | Select the previous or next launched vehicle in flight or on the map. |
| R while paused or after a crash | Return to the pad with full tanks. A vehicle without RCS blocks also accepts this command at rest on the ground. |
| B while paused or after a crash | Return to the bay. On a vehicle without wheels, you can also use B at rest on the ground. |
| F11 or Alt+Enter | Switch between full screen and a window |

### Use the reaction control system

1. In the assembly bay, press **L**. Load **Surveyor** from the stock list.
2. Press **Enter**, then **Space**. Let the ascent script put the vehicle in orbit.
3. Select 1× with **/**. Press **R**. Check for **RCS ON** and 320 kg of monopropellant.
4. Hold **H** briefly. The jets move the vehicle toward its nose. Release **H** to stop the thrust. Use **N** to decrease the added speed.
5. Use **J/L** and **I/K** for transverse motion. The directions stay fixed to the vehicle when you rotate the camera.

Each flight starts with full manual control. The **FINE** setting stays with the vehicle when you switch flights or load a saved mission. Throttle, rover controls, SAS and script commands keep their usual strength.

### Select a direction for SAS

Open **F2 NAV** in flight or on the map. Select a mode to switch SAS on. The first mode is **HOLD**. Press **T** to switch SAS off. Press **T** again to use the same mode.

| Mode | When you release the steering keys or a script releases steering |
| --- | --- |
| HOLD | Keep the direction and roll angle at release. |
| PRO | Point along the velocity vector. |
| RET | Point against the velocity vector. |
| TGT | Point at the selected target. With port control, align the two ports if a target port is available. |

Use **V** to change the velocity reference for **PRO** and **RET**. Below 0.1 m/s in that reference frame, SAS changes to **HOLD**. If you clear a target, **TGT** and target-relative velocity modes change to **HOLD**.

**T SAS WAIT** indicates that a script controls steering. The selected mode starts when the script releases steering. Press **G** to stop all active scripts.

**T** controls automatic stabilization. **R** controls the jets. The two switches are independent. The same rules apply to a docked assembly.

| SAS | RCS | When you release the steering keys in space |
| --- | --- | --- |
| Off | Off | The vehicle continues to rotate freely. |
| Off | On | The vehicle continues to rotate freely. The jets remain ready for manual turns and translation. |
| On | Off | The reaction wheels and available engine gimbals stop the rotation and hold the attitude. |
| On | On | The jets also help stop the rotation and hold the attitude. |

SAS uses the available torque and the inertia of the vehicle to turn to the selected direction. For docked vehicles, SAS uses the inertia of the full assembly.

Hold **F** to reverse the SAS setting temporarily. Release **F** to restore it. To stop a turn with SAS off, apply the opposite steering command.

Manual steering, SAS and flight scripts can use the jets when RCS is on. The liquid engine throttle has no effect on RCS. Press **R** again to conserve monopropellant. The wheels continue to work when **MONO KG** reaches zero.

To build your own vehicle, add **MONO TANK** to the stack. Select **4×** symmetry and attach **RCS BLOCK** to the side of a cylinder. Each block has two pairs of nozzles. One pair acts along the vehicle axis. The other pair acts along a tangent to the cylinder. A single block cannot push directly toward its mount. Install blocks near the center of mass to reduce the fuel necessary to hold attitude during translation.

### Read the flight log

Press F3 in flight or on the map. The log shows the time since launch to the nearest 0.01 s.
Each vehicle keeps its last 128 events, including events that occurred while
the window was closed. A mission save includes the log for each launch.
A retry starts a new log.

Use the mouse wheel over the log to scroll. Use the arrow buttons to move one page. Select **LIVE** to follow new events.

Each failed mount has a separate red row. The number after **P** is the
part index that flight scripts use. The first part is P 0. The row gives
the part name and the type of load that broke the mount. **IMPACT** means
that a collision broke the mount. **LOAD** means that the force or torque
on the mount exceeded its structural limit. **STRUT COLLAPSED** identifies
a failed leg or wheel strut. A commanded stage release appears as **SEPARATION**.

### Drive a rover

1. In the bay, press **L**. Select **Rover** in the **Stock** list and press **Enter**.
2. Press **Enter** to go to the pad. Press **Space** to release the rover.
3. Hold **W** to drive along the road. Use **S** for reverse. Use **A** and **D** to turn. Decrease speed before a sharp turn.
4. Hold **B** to brake. Press **P** to set the parking brake. Press **P** again to release it.
5. To return to the bay, click **BAY** or press **Esc**, then **B**. On a vehicle with wheels, **B** operates the brakes during normal operation.

To build this rover, start with a pod. Add a **PAYLOAD** cylinder. Select four copies and attach **ROVER WHEEL** to the cylinder. Keep the wheels below the other parts. A vehicle without an engine starts with the gear down. A rocket starts with the gear up. Press **U** in flight to move the gear. You cannot retract a wheel under load.

To land a rocket on wheels, fit the wheels low on the engine. If the wheels are on the tank above a **VECTOR** engine, the engine will touch the ground first. Select the wheel group and press **M**. Click near the bottom of the engine. Keep the vehicle upright and decrease the vertical speed before touchdown.

The wheel motors use no propellant. The wheels can slip. A steep slope can cause a slide with the brakes on. When the vehicle is stable, you can increase the time multiplier. Release the parking brake before you drive again.

### Operate several vehicles

1. Drive the rover along the road until it is clear of the pad. Apply the parking brake with **P** and wait for the vehicle to stop.
2. Select **Bay**. Press **L**, load **Rocket** and press **Enter** to go to the pad. If you see **Pad occupied**, press **F** in the bay and select the vehicle that blocks the pad. Move it away or discard its flight.
3. Press **Space** to launch the rocket. Leave its guidance script on. Press **[** to control the rover. The rocket continues its ascent.
4. Press **M** to open the map. Click an amber marker to select another vehicle, or press **]**. The number beside the vehicle name is its flight ID.
5. In the bay, press **F** or click **Flights** to see all flights. Click a row to resume that flight. You can also use **Up**, **Down** and **Enter**. Press **Esc** to keep editing the design.

The mission clock runs on the pad, in flight and on the map. It stops in the bay and in menus. **T+** shows the time since liftoff for the selected vehicle. A change of vehicle sets the time multiplier to 1×. If any vehicle needs individual physics ticks, the same time limit applies to all vehicles.

The pad must be clear of other vehicles and detached stages before launch. Vehicles and loose parts from different launches can collide. An impact can move a parked vehicle or break a mount. These checks continue when you select a different vehicle. Time warp switches to individual physics steps before a close pass.

Use [Save Mission](#save-files) to keep all flights and the design in the bay for another session.

### Launch and staging

Gravity, contact forces, electrical loads and heating start when you go to the pad. A vehicle without clamps rests on its lowest parts. It can tip over or break before ignition.

To hold the vehicle above the pad, select **FIT** in the bay. Select **LAUNCH CLAMP** and click the side of a cylinder. Use **X** for symmetry. Each tower extends to the ground. The bottom of the vehicle is 1.5 m above the pad. Keep the path below each clamp clear.

Press **V** to see the stage list. Each clamp has a **DROP** action in the first group. To run the engines before release, move all clamp actions to a later group. The engines use propellant while the clamps hold the vehicle. Each connection opens immediately. The arm then retracts into the tower. The last clamp releases the vehicle without a push. If thrust is too low, the vehicle falls. Each tower stays on the pad as fixed debris. A new vehicle must clear these towers. To remove the towers, discard their flight.

Press **Space** or click the stage button to activate the next group. You can set the throttle and select guidance before ignition. The engines use no fuel before ignition. The bay shows the first group’s TWR in amber if it is 1 or less. If thrust is too low after ignition, increase the throttle or activate more engines. **T+** stays at zero until liftoff.

Each exhaust plume follows the nozzle as it turns. A larger nozzle produces a wider plume. Liquid engines have blue flames. Solid motors have orange flames and emit sparks. As air density decreases, the plume expands and the smoke becomes thinner. Above the atmosphere, the engines produce no smoke.

On the pad, select SAS to cancel automatic control. The first stage command keeps your program selection. In flight, manual steering, throttle changes and subsequent manual stage commands cancel automatic control. Solid motors burn until the fuel is gone. A released booster continues to fly. Each separator releases all parts below it. Liquid engines use the current throttle setting. The stage button controls the parts that stay with the pod. A released stage can deploy its own parachutes. An unsafe manual deployment blocks its entire group. Reduce speed and altitude before you try again.

### Land and launch again

For a short recovery flight, use manual control.

1. Press **C**, **8**, **1**, **3** in the bay. This adds a parachute, a tank and an engine to the pod.
2. To land on four legs, press **X** until the indicator shows **4X**. Press **Page Down**. Press the number next to **LANDING LEG**. To land on the engine, omit this step.
3. Press **Enter**, then **Space**. Press **X** after five seconds to cut thrust. If you installed legs, press **U** or click **GEAR UP** to extend them. Check for **GEAR DOWN**.
4. Press **Space** near the top of the flight. Deploy the parachute at or below 6 km and 290 m/s. Keep the vehicle upright. Reduce sideways speed before touchdown.

Allow 1.5 seconds of flight time for full extension or retraction. The panel shows **EXTENDING** or **RETRACTING** during travel. Press **U** again to reverse direction. Pause stops the movement. Time warp increases its speed.

The legs need clearance to extend. A foot can touch the ground during extension. The available suspension travel increases as the leg extends. You cannot retract the legs under load. Each leg has its own spring and damper. Excess force or travel causes that leg to collapse. Scorch marks appear on its housing. The other legs can still operate.

Friction can tip the vehicle onto its side. If a rigid part of the main vehicle hits the surface at 11 m/s or more perpendicular to the surface, **WRECK** appears. You lose control of that vehicle. Guidance stops and the throttle goes to zero. A solid motor that still has fuel continues to burn. A mount can break at a lower speed.

A hard surface impact leaves scorch marks and exposed metal on all parts of the section that hits the ground. A hard collision between vehicles marks the parts that touch. A broken mount leaves marks on both connected parts. Each intact part keeps its battery charge and draws power from its own section. Normal staging and undocking keep the paint intact. The mission file keeps the damage. A retry restores the original finish.

The clock keeps running. Detached sections can bounce, roll and hit other vehicles. Use the usual camera and time controls to watch the debris. Press **[** or **]** to select another vehicle. Press **R** to retry from the pad or **B** to keep the wreck and return to the bay. To clear a blocked pad, select the wreck, press **Esc** and select **Discard Flight**.

Cut thrust and wait for **LANDED**. You can leave SAS on if the vehicle holds its attitude without a correction. The parachute collapses and the flight clock continues. The vehicle stays at rest until you apply thrust, steer, separate a stage or receive an impact.

Press **/** to select 1×. If the vehicle is upright and the engine still has fuel, press **Z** to lift off again. Press **U** to retract the legs after liftoff. The vehicle keeps its remaining fuel and stage assignments. You can use the parachute only once.

## Assemble a vehicle

### Select a size

Select **TANK** for fuel and monopropellant tanks, **LIQ** for liquid
engines, or **SRB** for solid boosters. **FIT** contains adapters,
decouplers and docking ports. **AUX** contains command modules, cones
and other equipment. Select **ALL** to return to the first page of
the complete list. Hold **Tab** to compare the parts on a page.

Click a part in the list. If the part has size options, use the arrows
in the **NEW** panel. All dimensions are in meters. The panel shows
the dry mass and fuel capacity in kilograms.

| Part | Diameter at each end (m) | Length (m) |
| --- | --- | --- |
| Fuel Tank | 1, 2, 3, 4 | 1.5, 3, 6, 9 |
| Mono Tank | 1, 2, 3, 4 | 0.8, 1.5, 3 |
| Structure | 1, 2, 3, 4 | 1.5, 2.25, 3, 6, 9 |
| Solid Motor | 1, 2, 3, 4 | 3, 6, 9 |
| Separator | 1, 2, 3, 4 | 0.5 |
| Light Side | — | 0.5, 3, 6, 9 |
| Side Decoup. | — | 0.9, 3, 6, 9 |
| Heavy Side | — | 1.8, 3, 6, 9 |
| Nose Cone | Automatic or 1, 2, 3, 4 at the base | 1, 2, 3 |

* **LINKED** changes the two ends of a tank or structure together.
  Click **LINKED** to select **SPLIT**. Set **UPPER** and **LOWER**
  separately. Click **SPLIT** to give both ends the upper diameter.
* If the ends have different diameters, click **STRAIGHT** to select
  **FLUSH**. The flat side faces the parent on a side stack. On the
  main stack, it faces the negative X direction (left in the initial
  view). The other end moves by the difference between the two radii.
  Click **FLUSH** to put the centers on the same axis again.
* **AUTO** selects a matching diameter at a stack socket if available.
  In **SPLIT**, only the end at the socket changes. Set a diameter
  or a profile manually to select **FIXED**. Click **FIXED** to use **AUTO** again.
* Click the vehicle or a vehicle row to open **EDIT**. A change applies
  to all copies in that group. The editor moves attached parts and
  rejects a change that causes an overlap. Press **U** to undo.
* The parts list keeps your settings for the next copy. On the first
  **ALL** page, press **1** to add a fuel tank. Set **LENGTH** to 6
  for a long tank. Key **2** adds a payload.

| Diameter | Command module | Lift engine | Upper stage engine |
| --- | --- | --- | --- |
| 1 m | Probe | Kestrel, 52 kN | Wren, 11 kN |
| 2 m | Crew Pod | Vector, 190 kN | Apogee, 52 kN |
| 3 m | Cabin | Anvil, 460 kN | Zenith, 118 kN |
| 4 m | Bridge | Titan, 850 kN | Horizon, 215 kN |

Select a command module to replace the first row. Lift engines have
an orange band. Upper stage engines have a blue band and use less
propellant for the same impulse. The parts list shows the exhaust speed
of each liquid engine and the burn time of each solid booster.

You can connect parts of different diameters directly. To make an
adapter, select **FIT**, then **Structure**. Select **SPLIT** and set
**UPPER** to 2 and **LOWER** to 4. Install the part between a 2 m
upper stage and a 4 m tank. Fuel can flow through the adapter. Use
a separate decoupler to release the lower stage. To store fuel in
the adapter, use a **Fuel Tank** with the same dimensions.

### Set the tank mixture

Select a liquid engine to see the mass percentages of **FUEL** and
oxidizer (**OX**) that it uses. Lift engines use 14% fuel and 86%
oxidizer. Chemical upper stage engines use 16% fuel and 84% oxidizer.
[Nuclear engines](#nuclear-transfer-stages) use 100% fuel.

Select a fuel tank. Keep **AUTO** below the colored bar to match
the connected engine. If engines share a tank, **AUTO** uses their
combined flow at full thrust. It rounds the fuel percentage to the
nearest whole number. For a mix of nuclear and chemical engines,
it rounds up and keeps at least 1% oxidizer. The nuclear engines
can use the remaining fuel after the chemical engines stop.
A tank without an engine shows 14% fuel.
For example, a 4,000 kg tank on an Apogee holds 640 kg of fuel and
3,360 kg of oxidizer. The compartment capacities stay fixed in flight.

Click the bar to set the fuel percentage. Use the arrows to change it
by one percentage point. The blue-green section shows fuel. The amber
section shows oxidizer. The total load stays constant. A change applies
to all copies in the selected row. To use separate tanks, set one to
100% fuel and the other to 0%. Connect both to the same engine.

The engine stops when it runs out of either required liquid.
**EXCESS FUEL OR OXIDIZER** indicates that some mass will remain in
the tanks at cutoff. In flight, **PROP KG** includes both liquids
and solid propellant. **ACTIVE KG** shows the mass that the active
engines can use. Open **F5 SHIP** and hold **Tab** to see the mass of each liquid.

### Try the heavy launcher

1. Press **L**, select **Venture** and press **Enter**.
2. Select **Lyra** as the launch site. Press **Enter** to go to the pad.
3. Press **T** to switch on SAS. Keep full throttle and press **Space** to launch vertically. Without stabilization the vehicle can tumble.
4. When the four solid boosters stop at approximately 78 s, press **Space** to release them.
5. When the Titan stops at approximately 137 s, press **Space** to release the core and start the Apogee. Press **X** to stop thrust.

### Build a center stack

Start at the crew pod. Each copy
in a symmetry group counts as one part. The counter above the vehicle
list shows the total. If the list has more than 16 rows, turn the mouse
wheel over it to see the other rows.

Large vehicles use more memory. If the computer cannot complete all
physics steps at the selected speed, the game slows the simulation.
You can put a separator below the pod or below an unpowered payload.
Read the amber warnings before you press **Enter**. You can take a
vehicle to the pad with an empty side decoupler, a part below an engine,
or an engine that has no propellant supply. The bay also warns you if the
vehicle has no ignition sequence or releases an engine at or before
ignition. The lift TWR includes only engines in the first group
that have all the necessary propellants.

Parts must fit together. An overlap, an obstruction at the launch site
or a vehicle on the pad can prevent launch.

To build a recoverable capsule, select **ALL**. Press **C**, **5**, **1**, **3**, **8**.
This installs a separator, a tank, an engine and a parachute. To insert
a separator above a tank already attached to the pod, select **Separator**
and click the pod. At separation, the tank and engine leave with the
separator. The parachute stays with the pod.

To recover the lower stage, press **8** again. This adds parachutes to
the tank. To select a different position, select **Parachute** and
click the side of a cylinder. Use **X** to change the number of copies.
Use **M** to move a group. Click the pod to put one parachute on top.

To keep the top socket free, select **AUX** and then **RADIAL CHUTE**.
Click the side of a pod, tank or booster. Press **X** to change the
number of packs. Press **Q** or **E** to turn the group. On a group
of side tanks or boosters, the number applies to each tank or booster.
Two radial packs have the same total mass and drag area as one standard
parachute. Open opposite packs together to keep the load in balance.

Press **V** to set the action for each parachute.

* **Open** deploys the parachute with its group. You can put it in
  the same group as a separator.
* **Auto** appears if the parachute group comes after the release
  of its stage. Separation arms the parachute. It opens when the
  released stage descends at or below 6 km and at or below 290 m/s.
* **Off** keeps the parachute closed after separation.

Use **F3** to check the part numbers in the flight log. Allow three
seconds for the parachute to open. The lines extend first. At high
speed, the canopy stays narrow. It gets wider as the vehicle slows
down. Each parachute applies drag at its mount. A single parachute on
one side can turn the vehicle.

Keep the pod clear of the lower stage during descent. The parachutes
on each body collapse when that body comes to rest.

### Select a separator

Select a separator or a side decoupler. Use **STYLE** in **NEW** or
**EDIT**. The setting applies to all copies in the group.

* Use **SOLID** between stages when the lower engines push on the
  upper stage. This is the default.
* Use **FRAME** to save half the mass when the load pulls on the
  joint. Check the compression limit before launch.

| 2 m separator | Mass | Tension | Compression | Shear |
| --- | ---: | ---: | ---: | ---: |
| SOLID | 140 kg | 1250 kN | 1500 kN | 220 kN |
| FRAME | 70 kg | 1250 kN | 300 kN | 220 kN |

The limits of a stack separator change with the square of its
diameter. The panel shows the continuous limits in kN. **CRUSH**
is the compression limit. **SHEAR** is the limit for force across
the joint. Press **F3** to see which load broke a joint.

### Build a side stack

Select a tank, a booster or a liquid engine in the parts list.
Move the pointer up or down the curved wall between the rings.
The mount snaps to one of five heights, even if the part is longer
than the cylinder. The mount is on the upper casing of a liquid
engine and at the center of a tank or booster. Use **X** to change the number
of copies. Click to attach all copies at the same height.
These joints stay closed during staging.
To release a side stack in flight, install a side decoupler first.

Select **Side Decoup.**, **Light Side** or **Heavy Side**. Use **LENGTH**
in **NEW** or **EDIT** to change the length of all copies in the group.
A longer decoupler adds mass. It can reduce the movement of the ends
of a flexible side tank toward and away from the core. For best results,
select a length greater than the tank diameter. Only the length that
fits on both parts gives support.

Thrust along a side tank puts a shear load on the decoupler. Longer
rails can carry more shear. **NEW** shows the rating for the full
rail. **EDIT** shows the lower rating of the two mounts after you
attach the side tank. A heavy rail can carry more load than the
mount on the tank.

On a tapered tank or adapter, each side decoupler follows the slope
of the wall. The same rule applies to fins, legs, wheels, solar panels,
RCS blocks, radial ports and parachute packs. A side tank, booster or engine
stays parallel to the main stack. If the wide end of the core is too
close to a side tank, move the mount or use a shorter tank.

To extend a side stack upward, select a tank or an adapter. Click the
top ring of a side tank, adapter or flat solid booster. The editor
raises the parts above the joint. The side mount stays at the same height.
Use the bottom ring to install another tank or an engine below the
stack. The editor makes the same change on each matching stack.

To install four boosters with side decouplers, do these steps.

1. Press **L**, select the stock **Rocket** and press **Enter**. Press **Backspace** three times to remove the fins, boosters and side decouplers.
2. Select **Side Decoup.** on the first page. Point at the large tank on the lower stage.
3. Press **X** until the indicator shows **4X**. Use **T** to turn the group in 15° steps. Move the pointer up or down to select one of five heights.
4. Click the tank. Select **Booster** and click one of the four side decouplers. The editor installs a booster on each decoupler. You can also press **6** while the decoupler row is selected.
5. Check the top view and the thrust-to-weight ratio (TWR). A red preview shows an invalid position. An empty side decoupler gives an amber warning.
6. Press **Enter** to go to the pad. Press **Space** to launch.

You can attach a side decoupler to any cylindrical part. Fit one cylinder to its outer face. You can then install another side decoupler on that cylinder. To try two side tanks with two outer boosters, select **ALL**. Press **C** and **1**. Set both diameters to 2 m and the length to 6 m. Press **3**, **9**, **1**, **9**, **6**.

To cover a side stack, select **AUX**, then **Nose Cone**. Set **OFFSET** to **CENTER** for a centered tip or **FLUSH** for a straight inner edge. Set **BASE** to **AUTO** to fit the top diameter. Click the top tank, adapter or flat solid booster. Each matching stack gets a cone. The pointed **Booster** already has a nose. Select a flush cone and press **Q** or **E** to turn it. Hold **Shift** for 15° steps.

Each row represents one group. The number in the vehicle list gives the total number of copies. On a side branch, **X** changes the number of copies on each parent. For example, two decouplers on each of three tanks give six decouplers. Turn or move the parent to move all attached parts. The editor rejects an overlap on any copy.

Side tanks supply the liquid engine in their section. For each liquid, the engine uses side tanks first. It takes equal quantities from the copies in the selected group that still have that liquid. An engine on the core wall shares the core tanks with the engine below the core. To give each side tank its own engine, select the engine and click the bottom ring of the side tank. Use **Esc** to clear the selection before you add a part to the center stack with a number key.

### Fit an engine cluster

Press **L** and load **Cluster** to try a two-stage rocket. The Titan
starts at launch. Press **Space** again to release the lower stage
and start nine Kestrels.

For one center engine, select the engine and click the bottom socket.
For a ring of engines, do these steps.

1. Select the engine. Click **I RING** or press **I**.
2. Click the bottom socket of the tank or other base.
3. Press **X** or **Shift+X** to change the number of engines on each base.
4. Move the pointer in **BOTTOM VIEW**. The distance from the center sets
   the radius. The direction sets the angle in steps of 15°. Use **T**
   for one more step. Use **Q** or **E** for a quarter turn.
5. Check the preview. Gray circles show installed engines. Red circles
   show an invalid position. **OVERHANG** shows when an engine extends
   past the rim. Click in the view to install the group.

Repeat the steps to add another ring. You can use a different engine
type and a different number of engines. On a 4 m tank, try one center
Kestrel and eight Kestrels at a radius of 1.50 m. For two rings, try
two Wrens at 0.54 m and four Kestrels at 1.50 m. Turn the outer group
45° from the inner pair.

Select the row and press **M** to move a ring. Press **I** to go back
to normal placement. Press **Esc** to cancel. Use the stage list to
set the ignition stage for each engine.

To add a lower stage, select a separator. Click the bottom socket of
the upper engine. For an engine ring, you can also click the base.
Use the diameter of the base, even for one small engine. Attach the
next tank to the bottom of the separator.

A frame extends around the upper engines. It protects them from air
pressure and aerodynamic heating until separation. Both **SOLID** and
**FRAME** separators give this protection. At separation, the frame
splits into petals that move away from the engines. After seven seconds
of flight time, the petals start to fade. They disappear one second
later. The petals have no effect on collisions or air pressure. The
game excludes them from saved flights.

### Edit a stack

Select a part in the left list. Rings show the attachment points. To
insert a separator between a tank and an engine, click the ring at
their joint. The engine moves down. On a side stack, the editor makes
the same change on each copy.

Select a tank and press **M** to move its section. The section includes
the parts below the tank and all parts attached to their sides. To make
a copy, hold **Alt** and click the tank or its row. Check the highlighted
parts. Click a ring to install the section. Press **Esc** to cancel.
The section keeps its symmetry groups and manual stage settings.
With automatic staging, the editor calculates the stages again.

The amber **R** identifies the assembly root. The crew pod is the first
root. To keep a lower stage in place, select it and press **R**. If you
select a cylinder above the root in the same stack, the section extends
up to the pod or the side decoupler. The pod and the side decoupler stay
in place. To move or remove a branch that carries the root, first set
the root outside that branch. The pod always controls the vehicle in flight.

The editor keeps the last 16 edits. If you make a new edit after an
undo, you cannot redo the discarded edits.

### Assembly controls

| In the assembly bay | Action |
| --- | --- |
| B | Select the next launch site. |
| Hold Tab | Show part data, height, mass center, top view, thrust, fuel and camera controls |
| Move the pointer over a part in the list on the left | Show the data for that part |
| Click a part in the list on the left | Start a placement preview |
| I with an engine selected | Switch between normal placement and engine rings. |
| Click a ring during placement | Insert a part at the joint. |
| Click a cylinder wall during placement | Attach a tank, engine, booster or surface part to the side. |
| Wheel over the vehicle list | Scroll the rows. |
| Click empty space in the bay during placement | Add an axial part to the bottom |
| Page Up or Page Down, arrows above the list, or wheel over the list | Change the page of parts. |
| 1 through 9 | Add the specified part on the current page. For a side part, select its parent first. With no selection, a side decoupler goes on the last center tank. |
| Click the rocket or a row in the vehicle list | Select a part or group |
| X or Shift+X | Cycle forward or backward through 1, 2, 3, 4, 6 and 8 copies. For an installed group, the editor skips counts that do not fit. |
| Q or E | Turn a radial group by 90°. Hold Shift for 15° steps. |
| T | Turn the radial preview or selected group by 15° |
| M | Move the selected section. Click the new attachment point. |
| Alt+click a part or a vehicle row | Copy the section. Click to install the copy. |
| R | Set the selected row as the assembly root. |
| Delete | Remove the selected section. |
| Click the X on a vehicle row | Remove the row and its side branches. For a center row, connect the lower stack to the part above it. |
| Backspace | Remove the last row |
| Ctrl+Z or U | Undo an edit |
| Ctrl+Y or Ctrl+Shift+Z | Redo an edit |
| Esc | Cancel placement, clear the selection or close the stage list. When no tool or selection is active, return to the main menu. |
| Right drag, middle drag, wheel | Rotate, move the view vertically or zoom |
| [ or ] | Change the course in 15° steps around a full circle. Zero is east. Positive angles turn north. **HDG** gives the heading from north. **INC** gives the planned inclination from the zero-course orbit. |
| F | List and resume flights in this mission |
| C | Start a new vehicle with one pod |
| S | Save a design by name |
| L | Preview and load a stock or saved design |
| V | Switch between the vehicle list and the stage list |
| G or Shift+G | Open the script picker or select manual control |
| Enter or Space | Move the vehicle to the launch pad |
| Shift+Enter | Move the vehicle to the pad and activate the first stage immediately |

## Set the stages

Press **V**. The first column gives the activation order. One command activates all actions with the same number. **Row** refers to the vehicle list. Select an action to highlight its part. Use **<** and **>** above the list to change pages.

* **Earlier** and **Later** move the selected action into the adjacent group.
* **Split** puts the action in a new group after the current group.
* **Off** removes the action from the sequence. **On** puts it in a new group at the end.
* **< Stage** and **Stage >** exchange complete groups. **Reset** restores automatic assignments.

For example, select **Fire Apogee** on the preset and click **Split**. The separator now operates one command before the upper engine starts. To try the sequence manually, press **Shift+G**, then **Enter**. Use **Space** for each group. Each booster has an ignition action. Each side decoupler has a release action. The automatic sequence releases outer branches first. You can change the order for each copy. An inner decoupler releases all the parts that remain attached to it.

After a manual stage edit, new launch clamps go in the first group. Other new parts from the catalog start with their actions off. Copied sections keep their action groups. New copies use the stage settings of the first copy on that parent. The editor removes empty groups and keeps the remaining groups in order. **U** undoes an edit.

## Assign flight scripts

The preset uses [ascent.crs](../controllers/ascent.crs) for guidance and staging. To try two independent scripts, use [staging.crs](../controllers/staging.crs) for separation and [soft-start.crs](../controllers/custom/soft-start.crs) for throttle. The second script increases the throttle from half to full in two seconds and then switches itself off.

Put your own `.crs` files in `controllers/` or its subdirectories. Press **G** in the bay to [assign scripts](flight-controllers.md#assign-scripts). Highlight a file and press **E** to [edit it in CrVim](flight-controllers.md#edit-a-script-in-the-bay). Press **F1** for the editor manual.

Assign up to eight scripts. On the pad, in flight or on the map, press **1** to **8** or click a script row in **F7 CMD** to switch that script on or off. Each script has private data. The game calls its handlers only while the script is on.

Press **G** to switch off all active scripts. When you switch off one or all scripts, the main throttle stays at its current setting. Press **X** to cut liquid thrust and switch off all active scripts. Solid motors continue to burn.

If scripts request different values for one control in the same step, the game rejects all commands from those scripts and shows **Conflict**. You can switch them on again. A trap stops the failed instance. Reload the file to start a new instance. The other scripts continue.

Press **Alt+F7** or click **Manage Scripts** in **F7 CMD** to [manage scripts on this vehicle](flight-controllers.md#manage-scripts-in-flight). The simulation pauses. Select a file or press **1** to **8** to select a loaded script. Press **Enter** to load the file or restart it from disk. Press **Delete** to unload it. Changes take effect immediately. Press **Esc** or **F7** to return to the flight.

Press **E** to edit the selected file. In flight, save the file, close CrVim and press **Enter** to run the new code. In the bay, the game reloads an assigned script when you close CrVim after a save. See the [flight controller guide](flight-controllers.md) for `eachNthTick`, `onEvent`, measurements and commands.

## Add parts

Put Crust files in `parts/custom/` and start the game again. See the [part guide](parts.md) for the registration functions and model names. Press **Page Down** in the bay to see the [example tank and kick stage](../parts/custom/expedition.crs).

## Save files

### Save or load a mission

1. Open the main menu or press **Esc** during flight.
2. Select **Save Mission** (**S**) or **Load Mission** (**L**).
3. Press **Enter** to confirm or **Esc** to cancel. A save replaces the previous save. A load replaces all flights and the design in the bay.
4. If you saved during flight or on the map, press **Esc** to resume. Check the time multiplier first. If you saved from the bay, the game opens the bay.

The game has one mission file, `mission.bin`, in the SDL preferences directory. It contains the mission clock, the vehicles, their detached parts and the state of each flight script. Each flight keeps the script versions in use when you saved the mission. This build requires mission format `APSMIS29`. The game rejects earlier missions. Version 29 stores the engine heat factor, pump conductance, thermal ratings and rounding remainders for heat transfer. It stores the temperature and remaining coating of each skin region. It identifies celestial bodies by name. It stores separate limits for tension and compression. It stores the common origin of all flight coordinates. It stores stellar heat for each vehicle and each detached section. It also stores part temperatures, warnings, thermal damage, array selection and the position, hinge angle and requested direction of each array. New vehicle designs use [format I](vehicle-files.md). Earlier designs use **AUTO** for each tank. A load leaves your script files unchanged. The game resets the camera, exhaust particles and undo history.

Keep this file private. Load only missions that you saved on this computer. The game can reject a save if a required part changed or the Crust runtime cannot restore a script. If the load fails, you keep your current mission.

### Save or load a vehicle design

In the assembly bay, press **S** or click **Save**. Type a name and press **Enter**. Use 1 to 32 letters (A–Z or a–z), digits, spaces, hyphens or underscores. Do not start or end the name with a space. To replace a saved design, select its name and press **Enter**. Press **Enter** again to confirm or **Esc** to go back. To save a copy, type a different name. **Ctrl+A** selects the name.

Press **L** or click **Load**. Click a row or use **Up**, **Down**, **Page Up** and **Page Down** to select a design. Check the model, part count, mass and script count. Press **Enter** to load it or **Esc** to keep the current design. Press **U** after a load to restore the previous design.

The **Stock** rows include **Cluster**, **Loom**, **Rocket**, **Rover**, **Station**, **Surveyor**, **Tandem** and **Venture** from `designs/`. You can save a copy with the same name. The copy has the **Saved** label. If you have a `vehicle.txt` file from an earlier version, select **Previous vehicle** with the **Import** label. Save it under a name to create a separate `.ship` file.

The game stores each [design file](vehicle-files.md) in the SDL preferences directory. On Windows, open `%APPDATA%\FlightWorks\Apsides`. On Linux, look in `$XDG_DATA_HOME/FlightWorks/Apsides/`. If you did not set `XDG_DATA_HOME`, use `~/.local/share/FlightWorks/Apsides/`. When you share a design, include the required custom parts and flight scripts.

For a mission, vehicle design or flight script, the game writes a temporary file in the destination directory. A failure before the rename leaves the original file in place.

- Linux uses `fsync` on the file before the rename and on the directory after the rename. If the directory sync fails, the new file is visible but a power failure can cause data loss. Save again.
- Windows uses `FlushFileBuffers` before the rename and requests a write-through rename. The new file gives access only to your account. Keep missions on a file system that supports Windows access control lists, such as NTFS.

Use a regular file that you own and can write. The game rejects symbolic links, files with multiple hard links and files with special permission bits.
