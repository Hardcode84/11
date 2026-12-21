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

## First flight

1. Keep the preset vehicle and guidance on. Press **Enter**.
2. Press **M** to see the map. Press **.** three times for 10× time acceleration.
3. Watch the booster release and the stage separation. Guidance cuts the engine when the periapsis exceeds 24.5 km.
4. Check the lowest point (PE) and the highest point (AP). Keep PE above the atmosphere at 18 km.
5. Press **,** three times for normal speed. Press **M** to see the rocket.

The cyan line shows the predicted path with gravity alone. Thrust and drag change this path. The dashed lines show the paths of released parts. The thin blue circle shows the top of the atmosphere. The orange needle shows the vehicle direction. The green circle shows the velocity direction.

## Controls

| In the assembly bay | Action |
| --- | --- |
| Click a part or press 1 through 9 | Add the part |
| Click a stack row | Remove that part |
| Backspace | Remove the last part |
| C or R | Start a new vehicle or restore the preset |
| S or L | Save or load one vehicle in the SDL preferences directory |
| G | Switch ascent guidance on or off |
| Enter or Space | Launch |
| Drag with the right mouse button | Rotate the view |

Start at the crew pod. Add a tank and an engine for each stage. Put a separator between stages. Add boosters and fins after the last engine. Attach a parachute for recovery. The bay accepts 16 rows. One booster row adds two parts.

| In flight | Action |
| --- | --- |
| A or D | Turn left or right |
| W or S | Increase or decrease liquid engine throttle |
| X or Z | Cut thrust or set full throttle |
| Space | Release boosters, separate the next stage or deploy the parachute |
| G | Switch ascent guidance on or off |
| Q or E | Point against or along the velocity vector. Press the same key again to release the hold. |
| M | Switch between the vehicle and the orbital map |
| Mouse wheel | Change the zoom |
| , or . | Decrease or increase time acceleration from 1× to 200× |
| P | Pause or resume |
| R or B | Launch again or return to the bay |
| F11 | Switch between full screen and a window |
| Esc | Exit |

Manual flight commands cancel ascent guidance. Solid motors burn until the fuel is gone. A released booster continues to fly. Each separator releases all parts below it. The next liquid engine uses the current throttle setting.

For a short recovery flight, press **C**, **8**, **1**, **3** in the bay. Switch guidance off. Launch and cut thrust after five seconds. Press **Space** near the top of the flight. Deploy the parachute at or below 6 km and 290 m/s. Keep touchdown speed below 11 m/s.

## Simulation

The [vehicle design](docs/vehicle-physics.md) specifies the equations. This demo uses the fixed attachment tree and the planar form of the equations. Flight has two translation axes and one rotation axis. The vehicle models are three-dimensional. Each connected set of parts has one rigid body. Each part keeps its own applied forces. The solver calculates the force and bending moment at each mount. The axial, shear and bending limits are 500 kN, 220 kN and 650 kN·m.

The active step is 1/60 s. Fuel depletion and ground contact can divide a step. At separation, each new center gets the local rigid velocity. The ejectors apply opposite impulses at a common point. Ground contact ends the flight of each body. Released bodies pass through each other. The demo has no docking, hinges or braces.

Lyra has a radius of 180 km and a surface acceleration of 8 m/s². The atmosphere is stationary. Free flight above the atmosphere uses a two-body solution with universal variables. The solver limits each coast interval before atmospheric entry.

The flight state and the orbital solver use the native Crust `f64` type. Controls, display values and shaders use `f32`. The build uses the standard Crust C backend.

## Resource ownership

The Crust compiler checks the ownership of values in `src/*.crs`. Use `read` for shared access and `mut` for exclusive access. Use `move` to transfer a resource to a new owner. Use `Result!` to return a value or an error. Check the result before you use its contents.

The session owns the game state. `Graphics` owns the window, the Vulkan device and the drawing resources. `Presentation` owns the swapchain and its attachments. Before you release a presentation, wait for the device to become idle. Crust releases fields in reverse order. Put each owner before the resources that depend on it.

The files in `src/native/` contain the trusted adapters. The list is in `compile.crs`. Crust generates resource cleanup for these files. The adapters must keep raw pointers valid and obey the ownership rules of the checked code. Keep the handle fields private.

## Verification

Run `make test` without a display. The tests check flight behavior and vehicle files. They also check that the compiler rejects conflicting borrows, access after a move, direct destructor calls, private handle access and access to an inactive result field.

Run `make smoke` with a display. The test draws the bay, flight and map through Vulkan. It also replaces the swapchain during flight. Run `make bundle` to make the binary package in `build/`.

The repository contains the SPIR-V files from the two Crust shaders. The default build checks their hashes and the source hashes. To change a shader, build the [Crust shader toolchain](crust/examples/shader/README.md) and install SPIRV-Tools. Use the LLVM build with the SPIR-V target from the pinned Crust instructions.

```sh
make shaders SHADER_LLVM="$LLVM_DIRECTORY" SPIRV_VAL="$(command -v spirv-val)"
make smoke
```

The shader build runs the Vulkan 1.2 validator on both modules.

## Commit checks

Install pre-commit 4 or later. Run these commands once in each checkout.

```sh
make bootstrap
pre-commit install
pre-commit run --all-files
```

The hooks format Crust files and check that each function has a cyclomatic complexity of 15 or less. Keep SDL calls in `platform.crs`, `files.crs`, `device.crs` and `swap.crs` in `src/native/`. If a hook changes a file, check the change and stage the file again.
