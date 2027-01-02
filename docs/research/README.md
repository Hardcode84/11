<!-- SPDX-License-Identifier: Apache-2.0 -->

# Research records

These reports describe experiments at the time of each test. A report can refer to an earlier catalogue, solver or command.
Use the revision and test conditions in the report to reproduce a result.
Use the [development guide](../development.md) for the game build and test commands.

## Atmospheric flight

Use `make bench-aero` to compare pressure, exposure and flight behaviour.

- [Adaptive sampling for direct pressure](aerodynamic-adaptive.md)
- [Aerodynamic accuracy for flight](aerodynamic-audit.md)
- [Flight calibration and the cost of exposure](aerodynamic-calibration.md)
- [Air loads after separation](aerodynamic-debris.md)
- [Depth tests on retained tank ends](aerodynamic-depth.md)
- [CPU test of aerodynamic exposure](aerodynamic-experiment.md)
- [Direct pressure on part meshes](aerodynamic-facets.md)
- [Shared pressure mesh projections](aerodynamic-instances.md)
- [Direct pressure from a high resolution raster](aerodynamic-pixels.md)
- [Parallel geometry for direct pressure](aerodynamic-projection.md)
- [CPU depth maps for aerodynamic loads](aerodynamic-raster.md)
- [Pressure geometry for repeated parts](aerodynamic-shells.md)
- [Four-lane SIMD for the pressure mesh](aerodynamic-simd.md)
- [Empty spans in the pressure raster](aerodynamic-spans.md)
- [Task size for direct pressure](aerodynamic-tiles.md)
- [Pressure mesh flight trials](pressure-trials.md)

## Gravity and missions

Use `make test-forecast` for event order. Use `make bench-forecast` and `make bench-planning` for search costs.

- [Orbit and encounter trials](forecast-trials.md)
- [Interplanetary flight audit](interplanetary-audit.md)
- [Flight readiness before thermal damage](flight-audit.md)
- [Mission audit after the addition of Veil](mission-audit.md)
- [System scale and rocket size](system-scale.md)
- [Transfer from Lyra to Keel](keel-experiment.md)
- [Departure windows from a parking orbit](transfer-experiment.md)
- [Live map forecast time at 60 FPS](map-forecast-timing.md)
- [Local reference frames](reference-frames.md)
- [Sensitivity to rounding in flight replays](sensitivity.md)

## Power and heat

Use `make experiment-power`, `make experiment-islands` and `make experiment-star-heat` for the component tests. Use `make audit-entry` for the return flights.

- [Solar power and battery trials](power-trials.md)
- [Flight heating trials](heat-trials.md)
- [Uniform stellar heating tests](star-heat.md)
- [Thermal connections during time warp](thermal-islands.md)
- [Thermal flight experiment](thermal-experiment.md)

## Vehicles and terrain

Use `make bench-vehicle`, `make audit-traffic` and `make audit-terrain` for the size, contact and surface checks.

- [Joint convergence and vehicle cost](vehicle-trials.md)
- [Ship collision performance](collision-performance.md)
- [Terrain and contact trials](terrain-trials.md)
- [Surface colour during descent](terrain-audit.md)

## Task scheduling

Use the same CPU affinity and worker count for each comparison.

- [Flight task measurements](task-scheduling.md)
- [Cache locality during ascent](scheduler-locality.md)
