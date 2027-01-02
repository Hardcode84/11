<!-- SPDX-License-Identifier: Apache-2.0 -->

# Shared pressure mesh projections

[Research record](README.md) · Results apply to the test conditions in this report.

Use the [cap removal test](aerodynamic-shells.md) as the control.
Keep the display mesh, the 512² pixel budget and the pressure law.
Compare the cost of one projection per placement with the cost of
one projection per group. Include the pressure loads on each part.
Keep this experiment separate from flight.

## Procedure

Run `make bench-aero`. Find "Shared mesh checks".

1. Get the placements from the assembled vehicle. Check the end caps
   at each axial joint. If the two caps stay in the mesh, project
   both parts at their original positions.
2. [Group the other placements](../../experiments/aero/instances.crs)
   by mesh, radial scale and all nine components of the linear
   transform. Require exact equality. Make new groups for each pass.
   If each group has one placement, use the direct raster.
3. Project each group in a geometry task. For each placement, keep
   its projected offset and the original range of triangle IDs.
   Skip the removed caps when the raster reads the group.
4. Calculate the intersections of triangle edges with each image row.
   Use the same intersections for consecutive placements with the
   same group, row offset and removed caps.
   Calculate the depth slope once for each span. Move each span to its
   column and depth. At equal depth, select the lowest triangle ID.
5. For each visible span, get the part from the placement and the
   pressure direction from the projected triangle. Use the same
   raster tiles and binary reduction as the control.

The order of operations affects the result in single precision.
In the first test, all placements used a separate translation
after projection. At a shared plane, a depth change of 1 µm could
move a load from one part to its neighbor. The maximum sum of
part force errors reached 6.37% on the 12-part vehicle. At 179°
on the stack, the first failure pressure changed by 7.89%.
Step 1 keeps the original order of operations at these joints.

## Accuracy

Run the [projection checks](../../experiments/aero/instance_tests.crs).
For each view, compare the shared calculation with a serial calculation
that projects each copy separately in the same coordinate system.
Also compare the serial and parallel results with sharing enabled.
Require equal triangle IDs and depths at every pixel. Require equal
area, force and moment for each part. Check the owner of every triangle
against the direct projection.

For the comparison with the direct projection, use the
[error definitions and limits](aerodynamic-shells.md#mixed-vehicle).
Require the same exposed parts. Keep the sum of part force errors,
the sum of area errors and the change in first failure pressure
below 1% each. The table gives the maximum error for each test.

| Vehicle | Part force error | Area error | First failure pressure change |
| --- | ---: | ---: | ---: |
| 12 parts, mixed vehicle | 0% | 0% | 0% |
| 14 parts, side tanks and fins | 0.0026% | 0.00002% | 0.00643% |
| 34 parts, changes of pose and scale | 0.0001% | 0.00000% | 0.00032% |
| 1,000 parts, axial stack | 0.0099% | 0.01865% | 0.00073% |

- On each of the first two vehicles, test 37 views at five speeds.
  All 370 states gave the same set of failed mounts. The 12-part
  vehicle had no reusable projections. The 14-part vehicle used
  seven projections.
- On the 34-part vehicle, turn one side tank by 0.12 rad. Restore
  its orientation and set its radial scale to 0.75. Restore the
  original scale. Check that the adjacent tanks share a projection
  throughout the test. Check that the changed tank leaves the group
  and then joins it again.
- On the stack, use 1°, 70°, 90° and 179° pitch at 15° azimuth.
  Four pixels changed coverage and 52 changed owner across the
  four views. The same parts stayed exposed in each comparison.

## Timing

Use a Threadripper PRO 7995WX, CPUs 48–55, eight workers and Crust
`7784a16`. Use one warm-up and 51 timed parallel passes per case.
Take the median of three runs. Include placement, grouping, projection,
rasterization and reduction. Exclude catalog construction, the serial
control and the structural checks.

| Parts | Pitch | Azimuth | Projection | Triangles projected | Preparation p50, µs | Total p50, µs | Total p95, µs |
| ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 12 | 40° | 135° | Direct | 4,524 | 95 | 474 | 491 |
| 12 | 40° | 135° | Check groups, then direct | 4,524 | 94 | 472 | 479 |
| 1,000 | 70° | 15° | Direct | 330,726 | 2,881 | 7,481 | 7,698 |
| 1,000 | 70° | 15° | Shared | 9,680 | 388 | 2,483 | 2,504 |
| 1,000 | 1° | 15° | Direct | 330,726 | 2,914 | 16,472 | 17,185 |
| 1,000 | 1° | 15° | Shared | 9,680 | 416 | 6,355 | 6,461 |

The stack used 26 projections. Each pass still had 330,726 logical
triangles. The shared pass took 33% of the direct time at 70° and
39% at 1°. The earlier [cap removal test](aerodynamic-shells.md#timing)
took 7,046 µs at 70°. Use the direct time in the table for the
comparison in the same executable.

## Raster work

Count the operations in a separate serial pass. Count each span
with different left and right coordinates once per placement.
Count a depth test for each sample in the clipped span. Exclude
these counters from the timed passes.

| Pitch | Image pixels | Spans before translation | Spans after translation | Spans with samples | Depth tests |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 70° | 264,382 | 60,380 | 1,347,820 | 430,183 | 719,773 |
| 1° | 262,772 | 323,246 | 7,168,942 | 468,998 | 2,767,942 |

At 1°, 93.5% of the translated spans contained no sample.
The raster calculated both column limits for these spans.
The remaining spans required 10.5 depth tests per image pixel
on average. Preparation took only 416 µs of the 6,355 µs total.
Both stack views exceeded the [1 ms target for a complete physics tick](../vehicle-physics.md#timing-experiment-and-decision).

See the [empty span test](aerodynamic-spans.md) for a method to skip
copies that contain no sample.
