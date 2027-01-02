<!-- SPDX-License-Identifier: Apache-2.0 -->

# Direct pressure from a high resolution raster

[Research record](README.md) · Results apply to the test conditions in this report.

**Decision.** Use approximately 512² pixels for the next direct pressure
test. Fit the image dimensions to the projection. This gave a median
of 105 µs for a 15-part vehicle with one booster on eight workers.
The 1,000-part stack at 1° took 1,095 µs for the pressure pass alone.
Keep flight unchanged until a complete tick meets the
[time target](../vehicle-physics.md#timing-experiment-and-decision).

Run `make bench-aero`. Find "Pixel budget side" in the output.
The [test](../../experiments/aero/pixels.crs) uses the
[pressure law and parallel cylinders](aerodynamic-experiment.md#test-conditions).
Use one velocity for the vehicle. Apply pressure only to the first
surface along each projection line. Omit wake recovery, friction,
rotation, deformation and fin lift. These results apply to the
cylinder test. The [depth map trial](aerodynamic-raster.md) used
different surfaces and a separate set of pressure samples.

See [task size for direct pressure](aerodynamic-tiles.md) for the
current tile sizes and reduction tree. The timings below used the
original bands with a serial sum.

## Image size and reduction

Let `a` be the projected width divided by the projected height. For
a budget of `n²` pixels, round `n √a` columns and `n / √a` rows up to
whole numbers. Use the same rule for all part counts and attitudes.

The original test divided the [raster](../../experiments/aero/host.crs)
into at most eight bands of rows. Each task reuses a single row of
depth and surface indices. Each index gives the part and the normal
for the cap or wall.
Combine consecutive pixels with the same index and normal. Split at
the transition from cap to wall. On each interval the force per pixel
is constant. The position varies linearly with the column. Thus the
force at the mean position times the pixel count gives the same
moment as the sum over the pixels, to roundoff. Add the results for
each part in band order.

For the mount test, rotate each force and moment into the body frame.
Subtract the moment of the force about the vehicle center to get the
torque at the part center. The [flight solver](../../src/sim/forces.crs)
adds that moment when it sums the forces on the body.

## Time per pressure pass

Use a Threadripper PRO 7995WX, CPUs 16–23, and Crust `7784a16`.
Use `make bench-aero WORKERS=8` for eight workers.
For two and four workers, the trial builds set the pool width in
[the entry point](../../src/native/entry.crs). Keep the same bands.
Use one warm-up and 51 timed passes. Include projection, bin assignment,
task execution, waits and reduction. Exclude the mount check and the
rest of the physics tick.

Use a 512² budget and an azimuth of 15°. Times are in microseconds.
The last column uses the original reduction with one force calculation
per visible pixel. Both reductions use the same grid and depth tests.

| Vehicle and pitch | Columns × rows | 1 worker median | 2 | 4 | 8 | 8 workers p95 | Original median on 8 |
|---|---:|---:|---:|---:|---:|---:|---:|
| One booster, 70° | 3,045 × 87 | 669 | 328 | 191 | 105 | 232 | 510 |
| 1,000 parts, 1° | 752 × 350 | 6,471 | 3,430 | 1,981 | 1,095 | 1,165 | 1,257 |
| 1,000 parts, 70° | 4,044 × 65 | 2,362 | 1,376 | 840 | 515 | 679 | 838 |

At 1°, all 1,000 cylinders overlap each row of the core. The test
calculates 350,000 cylinder cross sections for 263,200 pixels. Many
parts have short visible intervals. Combining adjacent pixels saves
little work here. At 70° the grid requires only 65 rows.

At a 1,024² budget the medians on eight workers increased to 367,
2,677 and 985 µs in the same order. Larger images remain practical
for the booster vehicle. The image area alone gives a poor estimate
of the cost on long stacks.

## Structural checks

Use the [stack](../../benchmarks/stack.crs) at 70°. Compare a fixed
512 × 512 grid with the grid of 4,044 × 65 pixels. Use 256 transverse
intervals with the [span method](aerodynamic-experiment.md#integration-and-tasks)
as the reference. Both grids hit all exposed parts.

| Measurement | Fixed dimensions | Dimensions from aspect ratio |
|---|---:|---:|
| Median on eight workers, µs | 1,583 | 515 |
| Sum of part force errors / net force | 50.97% | 1.52% |
| Equivalent moment arm error | 39.03 mm | 3.04 mm |
| Change in pressure at first mount failure | −0.01236% | −0.01190% |

To find the last value, increase the common pressure multiplier until
a mount fails. Bisect the interval to a relative width of 10⁻⁷.
The reference limit was 170.66 Pa with the pressure law alone.
Opposite errors on adjacent sections can cancel in the load at a
joint. A large sum of part errors can give a small change in the first
failure. At 1°, the 512² budget also hit all parts. The 64² and 128²
budgets missed 275 and 44 parts, respectively.

### One booster

Use 12 long tanks, one capsule, one engine and one side booster.
Use the [91 attitudes](aerodynamic-experiment.md#test-conditions) and
1,024 transverse reference intervals. Apply the Mach multiplier and
the [trial scale](aerodynamic-calibration.md#select-the-force-scale)
at 1 km altitude. Test speeds of 450, 650, 865, 1,010 and 1,300 m/s.
The reference broke at least one mount in 282 of 455 states.

| Budget | Maximum sum of part force errors / net force | Maximum arm error | Changed survival | Changed set of failed mounts |
|---|---:|---:|---:|---:|
| 64² | 3.301% | 213.66 mm | 8 | 65 |
| 128² | 1.081% | 108.40 mm | 4 | 31 |
| 256² | 0.496% | 58.73 mm | 1 | 26 |
| 512² | 0.175% | 21.83 mm | 2 | 7 |
| 1,024² | 0.073% | 13.55 mm | 1 | 3 |

At 650 m/s and 40°, both larger grids missed a failure at part 7.
At 56° and the same speed, the 512² grid also broke parts 9 and 10
when the reference kept all mounts intact. A repeat with 4,096
reference intervals gave the same counts for the three largest grids.
The counts describe the selected states. They give no estimate of
the frequency of breakups in flight.
