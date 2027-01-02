<!-- SPDX-License-Identifier: Apache-2.0 -->

# Direct pressure on part meshes

[Research record](README.md) · Results apply to the test conditions in this report.

Use `make bench-aero`. Find "Mesh preparation" and "Mesh complete".

The [experiment](../../experiments/aero/mesh_tests.crs) uses one assembled
vehicle and a uniform flow direction. See the
[flight model](../aerodynamic-flight.md) for the calculation in the game.

## Geometry and pressure

1. Build the [catalog meshes](../../experiments/aero/catalog.crs) once.
   Use the same catalog for the vehicle and its mesh storage.
   Use the placements from the [vehicle renderer](../../src/render/mesh.crs)
   for each pass. This includes radial scale, flex, engine position,
   landing gear travel and parachute deployment. Assign the load from
   each auxiliary mesh to the part that owns it.
2. Assign consecutive placements to geometry tasks. Use a target
   of 256 triangles per task. Keep each placement in one task.
   Transform each indexed vertex once. Use the center of mass as
   the origin. Set the image bounds from all placements.
3. Give each [raster task](../../experiments/aero/facets.crs) a disjoint
   tile. Use the same 12,288 pixel target as the
   [cylinder test](aerodynamic-projection.md). Skip placements outside
   the tile. Sort the three vertices by row. Interpolate the depth
   at pixel centers between the two edge intersections.
4. Keep the highest depth and its triangle index. The first triangle
   wins at equal depth. Use the index to get the part and normal.
   Each pixel uses eight bytes. Ignore triangles with zero projected
   area. Use both faces of an open surface.
5. For a triangle with cross product `n`, use
   `-2 n.y n / dot(n, n)` per unit of projected area and pressure.
   The positive Y axis points upstream. The result is independent of
   vertex order. A continuous row of samples on one triangle has
   linear depth. Use its midpoint for the moment.
6. Sum the area, force and moment for each part. Use the
   [binary task tree](../../src/aero/native/reduction.crs).
   Rotate the loads into the vehicle frame and move the moment
   to the part center for the structural test.

A catalog script selects a model and supplies its dimensions.
The raster accepts indexed triangles for all models. The catalog
format still controls which models a script can select. The pass
includes raised bands and other details on the display meshes.
An open canopy contributes its geometric pressure. This experiment
excludes wake recovery, skin friction and a separate lift law.

## Precision checks

Use `f32` for projection, image bounds, depth, normals, pressure,
moments and reduction. Keep part coordinates relative to the center
of mass before conversion. The game state, structural solver,
analytical comparisons and separate surface and wake tests use
`f64` vectors. The depth map in the surface comparison uses `f32`.

Require equal components for serial and parallel runs with the
same tiles. For different sums of the same samples, compare the
sum of absolute errors with 64 single-precision epsilons times
the sum of magnitudes plus 1e-7. Use the root grid to calculate
sample positions in the adaptive test. A local grid origin can move
a sample across the end of a thin part.

For the cylinder reference, sum 16 rows at a time. Combine the sums
in pairs. On the transverse column of 130 parts, a single sum over
32,768 rows gave a peak equivalent moment arm error of 33.0 mm.
The tree gave 3.36 mm. The test limit is 5 mm.

## Mesh checks

Two square sheets intersect in front of a third sheet. Each front
sheet must receive 2 m² of projected area. Require opposite moments
of magnitude 2 per unit pressure and zero area on the rear sheet.
The test includes reversed vertex order and a degenerate triangle.
Check the load owner again with a deployed leg, wheel and canopy.

Use 37 views of the 12-part vehicle. Change pitch from 0° to 180°
in steps of 5°. Change azimuth by 27° and reset it every seven views.
Compare a 512² pixel budget with 2048² on the same triangles. Require
less than 1% error for the sums of part force and area errors.
Require coverage of each part that has a sample in the reference.

| Maximum over the views | Result |
| --- | ---: |
| Total force error | 0.647% |
| Sum of part force errors / reference force magnitude | 0.756% |
| Sum of part area errors / reference area | 0.821% |
| Moment error / reference force magnitude | 10.42 mm |
| Parts with lost coverage | 0 |

Use five speeds from 450 to 1,250 m/s in steps of 200 m/s. Apply the
same density, Mach correction and pressure scale to both grids.
In 183 of 185 tests, the same mounts failed. In the other two tests,
the vehicle survived only on the finer grid. The table gives the
effective pressure at first failure in a separate pressure sweep.

| Pitch | Speed, m/s | Part index | 512², Pa | 2048², Pa |
| ---: | ---: | ---: | ---: | ---: |
| 30° | 1,050 | 2 | 68,802 | 68,884 |
| 60° | 850 | 3 | 45,430 | 45,742 |

## Time per pass

Use a Threadripper PRO 7995WX, CPUs 48–55, eight workers and Crust
`7784a16`. Alternate three runs of the previous cylinder test and
the single-precision tests. Take the median of three results for
each column. Use one warm-up and 51 timed passes per case. Include
placements, projection, tile setup, waits and reduction. Exclude
catalog construction and structural checks. Both mesh cases used
22 tiles.

| Mesh case | Triangles | Preparation p50, µs | Complete p50, µs | Complete p95, µs |
| --- | ---: | ---: | ---: | ---: |
| 12 parts at 40° | 4,588 | 102 | 448 | 460 |
| 1,000 parts at 70° | 393,830 | 3,687 | 11,130 | 11,417 |

All 1,000 parts received pressure at 70°. The stack includes 996
[scripted spacers](../../benchmarks/parts/spacer.crs). Each spacer
uses a complete tank mesh. Projection alone exceeds the
[1 ms tick target](../vehicle-physics.md#timing-experiment-and-decision).
Keep this test separate from flight. See the [tank shell tests](aerodynamic-shells.md)
for the cost, coverage and mount failures with simpler geometry.

Use the cylinder control with 128 parts per range and tile culling
to isolate the effect of the precision change. The two large cases
show little change in total time.

| Cylinder case | Previous p50, µs | Single precision p50, µs |
| --- | ---: | ---: |
| 15 parts at 40° | 97 | 91 |
| 15 parts at 56° | 123 | 117 |
| 1,000 parts at 70° | 446 | 449 |
| 1,000 parts at 1° | 762 | 754 |

Across the six cylinder cases, the pressure at first failure changed
by less than 0.0007% from the double-precision result. The failed
part masks at 650 m/s were equal in both 15-part cases. In each of
the 15 grid and subdivision combinations, the counts of survival
and mount errors were equal to the previous counts over 455 states.
These counts compare each raster with its own span reference.
