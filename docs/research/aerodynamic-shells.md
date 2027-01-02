<!-- SPDX-License-Identifier: Apache-2.0 -->

# Pressure geometry for repeated parts

[Research record](README.md) · Results apply to the test conditions in this report.

Keep the exterior detail for the [mesh experiment](aerodynamic-facets.md).
Remove two end caps only when their tank ends coincide. This change
reduced the median time for the 1,000-part stack from 11.13 to 7.05 ms.
The fastest plain shell took 1.36 ms. It changed which mounts failed
in 10 of 185 tests on the mixed vehicle.

Keep the experiment separate from flight. All cases on the large
stack exceeded the [1 ms target for a complete physics tick](../vehicle-physics.md#timing-experiment-and-decision).

## Procedure

Run `make bench-aero`. Find "Remove shared caps" and "Keep all caps".
The number after "Sides" is zero for the original display geometry.

- Use the complete display mesh at a 512² pixel budget as the control.
  Fit each candidate to the same budget. The [resolution test](aerodynamic-facets.md#mesh-checks)
  compares two different pixel budgets.
- For each tank model, test a [closed polygonal shell](../../src/aero/native/shells.crs)
  with 32, 16 or 8 sides. Use the radius and height from the catalog.
  The display model has 32 sides, raised bands and panels.
  The 32-sided shell isolates the effect of removing those details.
  Keep all other part meshes and their placements.
- For each geometry, repeat the test without shared caps.
  Check each axial joint on each pass. Require the same mesh,
  radial scale, transverse position and orientation. Require the
  tank axes to point along the positive vehicle Y axis. Remove
  both caps only when the upper end of one tank has the same
  position as the lower end of the other tank in single precision.
  Keep the original order of the remaining triangles.
- Use the same geometry tasks, raster tiles and binary reduction
  for each case. Require the same loads for serial and parallel
  calculations with the same geometry. Exclude wake recovery.
- Run the [structural checks](../../experiments/aero/shell_tests.crs).
  Require the same exposed parts and failed mounts on the mixed
  vehicle. On the stack, require the same exposed parts and less
  than 1% change in the first failure pressure. For both vehicles,
  keep the sums of part force and area errors below 1%.

## Timing

Use a Threadripper PRO 7995WX, CPUs 48–55, eight workers and Crust
`7784a16`. Use one warm-up and 51 timed passes for each case.
Take the median of three runs. Include preparation and reduction.
Exclude catalog construction and the structural checks.
Use 40° pitch and 135° azimuth for the 12-part vehicle.
Use 70° pitch and 15° azimuth for the 1,000-part stack.

| Geometry | Shared caps | 12 parts p50, µs | Stack triangles | Stack preparation p50, µs | Stack p50, µs | Stack p95, µs |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Display | Keep | 448 | 393,830 | 3,691 | 11,125 | 11,278 |
| Display | Remove | 440 | 330,726 | 3,080 | 7,046 | 7,175 |
| 32 sides | Keep | 385 | 128,628 | 1,174 | 5,678 | 5,875 |
| 32 sides | Remove | 375 | 65,524 | 746 | 1,880 | 1,907 |
| 16 sides | Keep | 375 | 64,820 | 698 | 3,730 | 3,803 |
| 16 sides | Remove | 367 | 33,268 | 505 | 1,542 | 1,558 |
| 8 sides | Keep | 363 | 32,916 | 475 | 2,789 | 2,820 |
| 8 sides | Remove | 354 | 17,140 | 383 | 1,362 | 1,383 |

The stack includes 996 scripted spacers. The test removed 986 pairs
of caps. Each pair contained 64 triangles on the display model.
The remaining cap pairs did not meet the exact position test.
The end caps cover a large projected area on short parts.
Their removal reduced the number of triangles by 16% and the total
time by 37% on the display model.

## Mixed vehicle

Use the [37 views and five speeds](aerodynamic-facets.md#mesh-checks).
Divide the sum of part force errors by the magnitude of the reference
force. Divide the sum of area errors by the total reference area.
Use the maximum over the views. Count each change of the set of
failed mounts once per state. These counts include survival changes.

| Geometry without shared caps | Part force error | Area error | Changed survival | Changed mount sets |
| --- | ---: | ---: | ---: | ---: |
| Display | 0.0000% | 0.0000% | 0 | 0 |
| 32 sides | 3.1399% | 2.2497% | 1 | 5 |
| 16 sides | 4.4254% | 4.1211% | 1 | 5 |
| 8 sides | 13.2299% | 10.3267% | 4 | 10 |

The plain shells gave the same counts with the caps in place.
The two coarser shells exposed a previously hidden part in five
views. With the display model, bend the middle tank by 0.12 rad.
Check that the two caps return and the loads match the complete mesh
exactly. Close the joint and check the triangle count again.

## Stack

Use pitches of 1°, 70°, 90° and 179° at 15° azimuth. Compare the
maximum errors over these views. Apply pressure until the first
mount fails. Use the same pressure search for both meshes.

| Geometry without shared caps | Part force error | Area error | First failure pressure change |
| --- | ---: | ---: | ---: |
| Display | 0.0116% | 0.0009% | 0.0024% |
| 32 sides | 3.3006% | 4.3281% | 0.9343% |
| 16 sides | 9.9507% | 5.8792% | 3.8449% |
| 8 sides | 23.8450% | 9.0078% | 4.3113% |

The 8-sided shell lost one exposed part at 1°. At 70°, the
32-sided shell changed total force by only 0.48%. The sum of
part force errors was 3.30%. Use individual loads for this check.

With the display model, every covered pixel stayed covered.
The depth test selected an internal cap at three samples at 1°,
four at 70°, none at 90° and one at 179°. The largest depth change
was 15.26 µm. At 179°, one sample changed owner at equal depth.
Check that each changed sample previously selected a removed cap.

See the [shared projection test](aerodynamic-instances.md) for the
cost of one projection per group of matching parts.
