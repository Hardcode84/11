<!-- SPDX-License-Identifier: Apache-2.0 -->

# CPU depth maps for aerodynamic loads

[Research record](README.md) · Results apply to the test conditions in this report.

This report describes an earlier experiment. Its reference is the
[fixed area model](../../experiments/aero/default.crs). See the
[pressure mesh](../aerodynamic-flight.md) for the model in the game.

For direct reduction without wake recovery, see the [high resolution
raster test](aerodynamic-pixels.md).

**Decision.** Keep the 32 × 32 map as an experiment. It preserved the
loads on thin parts and met the stock ascent limits. It also broke
a vehicle that stayed intact on two finer reference grids. The flexible
stack exceeded the [tick time target](../vehicle-physics.md#timing-experiment-and-decision).

Run `make bench-aero`. The [raster tests](../../experiments/aero/raster.crs)
start with "Depth map exposure". They compare pressure coverage, check
staging, compare mount failures and separate a vehicle.

## Separate pressure from visibility

Use the [1,000-part stack](../../benchmarks/stack.crs) with 996 thin sections.
Set the pitch to 1° and the azimuth to 15°. Use the projected spans as
the list of parts that must receive pressure. Set skin friction to zero
in the depth map test. This prevents friction from hiding a loss of
pressure.

The original raster assigned the force of each pixel to the part at
its center. With 32 pixels across the short dimension, this method
missed 547 parts. The error in total force was 0.77%. The
[depth map](../../experiments/aero/shadow.crs) missed zero parts.

1. Make a separate projection for each body along its velocity relative
   to the air. Fit the grid to the projected bounds. Join cylinders of
   equal radius across closed rigid joints for this projection.
2. Assign rows to workers. For each shape, test the pixel centers in
   its projected bounds. Keep the nearest depth and wall number.
   Use the analytic intersection of each shape with the projection line.
3. Assign parts to workers. At each surface sample, compare its depth
   with the four adjacent pixels. Ignore the same wall. Interpolate
   the four results to get the blocked fraction. Multiply this fraction
   by the square of the positive component of the local flow direction
   along the projection axis. At zero translation, use full exposure.
4. Calculate each part's force and moment with its own local velocity.
   Use two Gauss points along a cylinder and eight angles on the
   windward half at each point. Normalize the angular weights to give
   the [clear cylinder force](aerodynamic-calibration.md#test-of-a-cheaper-calculation).
   Integrate wall friction around the full cylinder. Use 16 angles and
   four radial or axial samples for ends and cones. Use 4 × 4 samples
   for each fin. Apply the trial scale of 0.12 before the canopy force.

This replaces the obstruction search at each surface sample with four
depth tests per view. The cost of the projection still depends on the
sum of the projected shape bounds. Many overlapping shapes can cover
the same pixels. A single depth gives no distance to the downstream
end of the obstruction. The reference uses that distance for wake
recovery. The map also uses one flow direction for the whole body.

## Change of projection axes

At 1,010 m/s, set the Z component of the unit velocity to 0.9 ± 10⁻¹⁰.
Turn the other two components through a circle in 2° steps. Include
both endpoints. Test the five vehicles below.

An abrupt change of projection axes changed the set of failed mounts
in 49 of 905 pairs. The largest change in the ratio of load to limit
was 0.185. Aligning the grid with the projected stack removed that
change. It introduced a failure at axial flight when the transverse
velocity of 10⁻⁷ m/s changed direction.

Use the body Z axis to orient the grid up to an absolute Z component
of 0.80. Use the X axis from 0.95. Between these limits, draw both
views. Blend their blocked fractions with the cubic function
`t² (3 − 2t)` over the interval. This gave zero changed sets in
the 905 pairs. The test covers the original change of axes.
An individual pixel can still change its wall number at a silhouette.

## Effect on damage

Use the [five designs](aerodynamic-audit.md#effect-of-the-grid-on-damage)
at 1 km altitude with zero spin. Test the fin stack, the three side
tank positions and the mixed vehicle. Use 181 pitch angles at 1°
intervals from 0° to 180°. Multiply the pitch by 137.507764 to get
the azimuth. Test 450, 650, 865, 1,010 and 1,300 m/s.

Use the [reference calculation](../../experiments/aero/coverage.crs) with
64 × 12 cells on each round surface and 16 × 8 on each fin.
It broke at least one mount in 1,438 of 4,525 states. Compare the
result of the flight load solver at the same state each time. Count a
change in survival if only one method broke a mount. Also compare the
complete set of failed mounts.

| Method | Changes in survival | Changes in the set of failed mounts |
|---|---:|---:|
| Full exposure with closed joints | 304 | 533 |
| 32 × 32 depth map | 45 | 106 |
| 64 × 64 depth map | 64 | 114 |

The 32 × 32 map added 31 breakups and missed 14. In order of increasing
speed, the numbers of changes in survival were 0, 4, 10, 27 and 4.
These counts measure agreement with the reference on the test grid.
They give no probability of failure in play.

### A separation at 865 m/s

Use tank slot 2 and a pitch of 50°. Apply the calculated loads. Release
the failed mounts without a staging impulse.

| Method | Peak demand / limit | Bodies after release |
|---|---:|---:|
| Double reference grid | 0.9100 | 1 |
| Quadruple reference grid | 0.9100 | 1 |
| 32 × 32 depth map | 1.0351 | 2 |
| 64 × 64 depth map | 1.0342 | 2 |

Both maps broke the mount of part 2. In a separate test, change only
the number of axial samples on each cylinder from two to four. The
ratio fell to 0.8940 with the 32 × 32 map. The two samples along the
wall can miss a change in exposure between them. More pixels cannot
correct that error. Four axial samples still gave 42 survival changes
over the sweep with the original choice of projection axes.

## Flight trials

The following measurements used temporary Crust builds with the
[flight calibration procedure](aerodynamic-calibration.md). The regular
benchmark uses the saved test conditions above. For the flight trials,
prepare surfaces in the part tasks. Reuse the world scratch storage.
Draw the 32 × 32 map for each active body in air. Apply each load at
the part center and include the moment from elastic displacement.
Keep the flight integrator, guidance and mount strengths unchanged.

- The stock flight separated at ticks 3,523 and 5,771. Cutoff occurred
  at tick 14,056 with 1,779.051 kg of fuel. The orbit had a periapsis
  of 80,012 m and an apoapsis of 93,539 m.
- With guidance off, apply six ticks of positive pitch after 30 s.
  The pitch rate reached 0.041982 rad/s at release. At 55 s the
  height was 16,595 m and the speed was 691.25 m/s. Both were within
  2% of the reference flight.
- Both recovery bodies landed. The tank descended at 6.065 m/s near
  36 m altitude.

Use the [same test lengths and processor](aerodynamic-calibration.md#timing-and-flexure)
as in the calibration. Measure complete physics ticks without rendering
or exhaust effects. Times are in microseconds.

| Stack | Depth map median | Depth map 95th percentile | Reference 95th percentile | Earlier surface trial 95th percentile |
|---|---:|---:|---:|---:|
| 100 rigid parts | 71 | 104 | 62 | 108 |
| 1,000 rigid parts | 677 | 860 | 592 | 928 |
| 1,000 parts with a flexible joint | 1,453 | 1,547 | 1,158 | 2,603 |

The flexible test has only 120 ticks. The reference flight also exceeds
1 ms in that test. Measure the elastic solver separately before changing
the projection for speed. For damage, compare two and four axial samples
at a shadow boundary with the same depth map. Use the separation above
and the complete sweep to check the effect.
