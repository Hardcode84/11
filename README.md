<!-- SPDX-License-Identifier: Apache-2.0 -->

# Apsides

Apsides is a 3D spaceflight game for Linux and Windows. Build a rocket, launch it from a solid planet or moon and track its orbit on the map. Fly by hand or use Crust scripts for guidance and staging. Land on another world with engine thrust or a parachute.

The game and its shaders use [Crust](https://github.com/Hardcode84/9). SDL3 handles the window, input and audio output. Vulkan draws the scene.

## Start the demo

Download the [nightly build](https://github.com/Hardcode84/11/releases/tag/nightly) for [Linux](https://github.com/Hardcode84/11/releases/download/nightly/apsides-linux-x86_64.tar.gz) or [Windows](https://github.com/Hardcode84/11/releases/download/nightly/apsides-windows-x86_64.zip). See [all releases](https://github.com/Hardcode84/11/releases) for specific versions.

Use an x86-64 computer with Vulkan 1.2. Extract the package and run `./apsides` on Linux or `apsides.exe` on Windows. To build from source, install the [build dependencies](docs/development.md#build-from-source) and run `make run` from the repository root.

For your first flight, select **Vehicle Assembly** and keep the preset rocket on Lyra. Use **B** to select another launch site. Press **Enter** to go to the pad, **Space** to launch and **M** to open the map. Press **Alt+F8** on the map to [explore Vesper](docs/player-guide.md#explore-vesper).

## Documentation

- [Player guide and controls](docs/player-guide.md)
- [Write flight scripts](docs/flight-controllers.md)
- [Add custom parts](docs/parts.md)
- [Vehicle design files](docs/vehicle-files.md)
- [Forecast orbits from the command line](docs/forecast.md)
- [Development guide and tests](docs/development.md)

## License

Apsides uses the [Apache License 2.0](LICENSE).
