<!-- SPDX-License-Identifier: Apache-2.0 -->

# Adaptive sampling for direct pressure

[Research record](README.md) · Results apply to the test conditions in this report.

Keep [uniform strips](aerodynamic-tiles.md) as the control for direct
pressure. The rectangular tree reduced changes in torque error during
rotation. It also increased the maximum force error across parts.
Both trees increased the time for the 1,000-part stack at 1°.
The [flight model](../aerodynamic-flight.md) uses uniform strips.

## Test and decision rule

Run `make bench-aero`. Find "Single booster" and "Damage tests".
The [test](../../experiments/aero/refinement.crs) uses the same
[pressure law](aerodynamic-experiment.md#test-conditions) for each grid.
Use parallel cylinders and one velocity. Apply pressure to the first
surface on each ray. Omit wake recovery, friction, fin lift, spin and
deformation.

Compare the grids at equal nominal pixel counts. Then compare them
at similar elapsed times on the 15-part vehicle. To replace the strips,
require a decrease in mount errors without an increase in peak force
error across parts or peak torque error between steps. Also check the
[time target for a complete tick](../vehicle-physics.md#timing-experiment-and-decision)
on the large stack. Stop if the pressure pass alone exceeds this target.

## Grid and task tree

The output field `Fan` identifies the grid.

- **0** uses the uniform grid with strips and a binary reduction.
- **2** divides a rectangle in half along one axis.
- **4** divides a rectangle into four equal quadrants.

For each adaptive grid, start with the full projection. Use the
[uniform image dimensions](aerodynamic-pixels.md#image-size-and-reduction)
to get the pixel count. Divide this count by 12,288 and round up to
get the target number of leaves. Split the leaf with the highest score
until the tree reaches or exceeds this count. Each split adds one or
three leaves. Discard empty leaves. Divide the pixel budget equally
between the other leaves. Use the aspect ratio of the full image for
the pixel array of each leaf. Round to whole columns and rows within
the budget. Use the physical pixel area of each leaf for its loads.

The [score](../../experiments/aero/adaptive.crs) estimates the effect of
a change in sample spacing. For each part, use the narrowest and widest
chords within the tile to find possible intersections.

- Along the columns, count the height of the intersection if a rim or
  a transition between cap and wall can cross the tile.
- Across the rows, use the displacement of the rim, limited to the
  overlap width. Add the overlap area divided by the cylinder radius
  to estimate the effect of changes in the wall normal.
- Weight both terms by the maximum incidence and by one plus the
  distance from the part center to the center of mass divided by the
  diagonal of the full image. Sum over parts. Multiply each sum by
  the estimated pixel spacing on its axis.
- For a binary split, use the larger term and split along that axis.
  For four children, use the sum. Divide by the column count plus the
  candidate part count to account for work per row.

The score can include surfaces that another part hides. Only the depth
test determines which surface receives the load.

Use one task per occupied leaf. Each parent task waits only for its
occupied children. Add the loads in child order. Store one sum for
each candidate part in each node. A child entry gives the index of
the corresponding parent entry. Copy the root sums to the vehicle
load array. The deepest tree in the six tests at 512² had six splits
along one path.

For each projection, compare a single split with an undivided grid
at the same sample spacing. Require a summed absolute difference
of at most 1e-7 across part areas, forces and moments. For each timed
pass at a fixed attitude, require exact agreement with a serial run
of the same tree. All checks passed. Each grid sampled every part
with positive reference area in the 54 tests at fixed attitudes.

## Time at fixed attitudes

Use a Threadripper PRO 7995WX and Crust `7784a16`. Use eight workers
on CPUs 16–23. Rebuild the projection and tree for every pass. Reuse
the storage. Include task submission, rasterization, reduction and
waits. Exclude the reference, comparison and structural solver.
Use one warm-up and 51 timed passes. Take the median of three runs.

Use budgets of 256², 384² and 512². The table gives median times in
microseconds at 512². Use 15° azimuth except for the diagonal column
of tanks at 45°.

| Vehicle and pitch | Strips | Rectangles | Quadrants |
|---|---:|---:|---:|
| 15 parts, one booster, 70° | 134 | 155 | 135 |
| 11 parts, six boosters, 10° | 122 | 165 | 177 |
| 1,000 parts, 70° | 615 | 722 | 696 |
| 1,000 parts, 1° | 1,286 | 2,149 | 1,955 |
| 34 parts, diagonal column, 0° | 60 | 89 | 84 |
| 131 parts, 128 thin sections, 70° | 258 | 264 | 267 |

At 1°, the stack took 180, 458 and 319 µs for preparation in table
order. The 95th percentiles for the complete pressure pass were 1,304,
2,200 and 1,995 µs. All three exceeded the 1 ms target. With one worker
on CPU 32, the medians were 6,841, 8,428 and 8,830 µs.

Count the candidate parts in each leaf times its row count. At 1°,
the strips checked 350,000 part and row pairs. The rectangles checked
469,050 and the quadrants checked 511,200. A single adaptive task
could check 66,450 pairs. The largest strip checked 16,000. A part
can occur in several leaves at the same transverse position. Fewer
entries in the reduction tree can still give more work in the raster.

For the stack at 1°, the sum of part force errors decreased from
0.167% for strips to 0.118% for rectangles and 0.130% for quadrants.
At 70°, the errors increased from 1.52% to 1.62% and 2.05%.
For the diagonal column, the rectangles decreased the net force
error from 0.255% to 0.012%. The part force error decreased from
0.335% to 0.283%.

## Rotation and damage

Use the 15-part vehicle. For the reference, use exact spans along
each row and two Gauss points per interval across 1,024 rows.
For each attitude, divide the sum of the magnitudes of the part
force errors by the magnitude of the reference net force.
Use the same denominator for the net force and moment errors.
The moment ratio gives an equivalent arm length.

For the [damage test](../../experiments/aero/pixels.crs), use 91 pitch
angles from 0° to 90°. Cycle through azimuths from 0° to 162° in
steps of 27°. Apply each set of loads at 450, 650, 865, 1,010 and
1,300 m/s at 1 km altitude. The reference broke at least one mount
in 282 of 455 states. Count states with a different survival result
and states with a different set of failed mounts. The second count
includes the first.

Test five budgets from 256² to 512² in increments of 64 per side.
Use the mean pressure pass time over the 91 attitudes. Take the
median of three runs. The first three rows compare equal nominal
budgets. The last two use the closest measured times to strips at
512². Force and arm columns give maximum errors.

| Grid | µs | Net force % | Part sum % | Arm mm | Survival changes | Mount set changes |
|---|---:|---:|---:|---:|---:|---:|
| Strips 512² | 142 | 0.149 | 0.175 | 21.8 | 2 | 7 |
| Rectangles 512² | 176 | 0.107 | 0.329 | 24.3 | 0 | 5 |
| Quadrants 512² | 156 | 0.093 | 0.178 | 28.8 | 2 | 9 |
| Rectangles 448² | 143 | 0.113 | 0.614 | 21.1 | 1 | 7 |
| Quadrants 448² | 133 | 0.129 | 0.251 | 24.8 | 0 | 6 |

The rectangles at 448² gave the largest part error at 87° pitch
and 81° azimuth. Compare the pixel spacing in each leaf with uniform
448² spacing. Along the projected stack, the spacing was 2.11 to
4.21 times as large. Across the stack it was 0.25 to 0.51 times
as large. The score gave more samples to the curved walls. This
left fewer samples to locate the boundaries between parts.
A separate check with 4,096 reference rows gave 0.6135% at this
attitude. The maximum difference between the two references over
91 attitudes was 0.00021% for the part sum.

For the rotation test, hold the azimuth at 15°. Increase pitch from
30° to 60° in steps of 0.125°. At each step, subtract the previous
error vector from the current error vector. Divide its magnitude by
the current reference force magnitude. This removes the change in
the reference load during rotation.

| Grid | Peak force step % | RMS arm step mm | Peak arm step mm |
|---|---:|---:|---:|
| Strips 512² | 0.080 | 6.03 | 25.75 |
| Rectangles 512² | 0.039 | 2.31 | 10.25 |
| Quadrants 512² | 0.088 | 3.75 | 29.11 |
| Rectangles 448² | 0.038 | 2.31 | 6.60 |
| Quadrants 448² | 0.092 | 5.11 | 30.10 |

At almost equal cost, the rectangles reduced the peak arm step by
74%. They gave the same count of mount set changes as the strips.
The quadrants gave one fewer mount set change and a larger peak
arm step. Neither grid met the selection criteria.
