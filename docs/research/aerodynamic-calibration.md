<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight calibration and the cost of exposure

[Research record](README.md) · Results apply to the test conditions in this report.

This report describes an earlier experiment. Its reference is the
[fixed area model](../../experiments/aero/default.crs). See the
[pressure mesh](../aerodynamic-flight.md) for the model in the game.

This test used a separate build. The trial gave a useful
match to the stock ascent. The cheaper surface calculation met the
1 ms target on a rigid stack. It exceeded that target on a flexible
stack and changed three breakup results.
See the [depth map trial](aerodynamic-raster.md) for a test with a
shared projection on each body.

Run `make bench-aero` for the [calibration checks](../../experiments/aero/calibration.crs)
and the [numerical tests](aerodynamic-experiment.md). The benchmark
includes the powered steering test below. It runs the flight solver
with the current forces and samples the experimental loads at two
states. The full flight comparisons used temporary Crust builds with
the force replacement from the [accuracy audit](aerodynamic-audit.md#powered-ascent).
The timing tables include those separate builds.

## Select the force scale

The stock rocket had effective drag areas of 1.470 and 12.070 m² in
the two models at 150 m/s. Use their ratio rounded to two decimal
places, 0.12, as a trial scale. Multiply the surface force and moment
by this factor before adding the canopy force. Keep the exposed areas,
Mach multiplier and mount strengths unchanged. Keep a scale of one
for the original numerical tests.

Use the current stock flight as the design reference. The following
limits are proposals for comparing models in this game.

- Keep the stock axial drag area at 150 m/s within 5% of the current
  value. Require an increase at Mach one. Require less drag with a cone
  on a side tank than with an exposed end.
- Reach the [mission limits](../../tests/game/orbit.crs) with both
  separations in order and all mounts intact. Keep the final fuel
  reserve within 2% of 1,781 kg and cutoff within 1% of tick 14,049.
- With fixed controls, keep the pitch response in the commanded
  direction. Compare height and speed at 55 s to within 2% of the
  current values. Check damping and recovery separately.
- Record every change in the set of failed mounts. Repeat the load
  calculation and separate the vehicle at the same state on finer
  grids. Keep the [physics time target](../vehicle-physics.md#timing-experiment-and-decision)
  for the complete tick.

At 150 m/s the scaled stock area was 1.4484 m². At 340 m/s it was
1.9087 m². The bare test stack gave 0.8218 m². A side tank increased
this to 1.6035 m². A cone on that tank reduced it to 0.9883 m².

With a side tank above a control fin at 450 m/s, the mounts survived
neutral and opposite 0.12 rad commands. The changes in pitch moment
were −8,711 and +8,711 N m. In a separate two-second tumble with
zero initial translation, the vehicle retained 99.60% of its initial
kinetic energy. The test checks the sign of the power at each tick.
The deployed canopy still adds 600 m² at 14 m/s.

## Powered flight results

Use the [stock controller](../../controllers/ascent.crs) for 18,000 ticks.
The standard grid uses 32 × 6 cells for a round surface and 8 × 4
for a fin. Both surface builds use the trial scale.

| Method | Height at 60 s, m | Second separation, tick | Cutoff, tick | Fuel, kg | Periapsis, m | Apoapsis, m |
|---|---:|---:|---:|---:|---:|---:|
| Reference | 20,227.07 | 5,736 | 14,049 | 1,781.083 | 80,007.92 | 93,548.24 |
| Scaled standard grid | 20,117.02 | 5,727 | 14,065 | 1,777.652 | 80,009.99 | 93,544.14 |
| Cheaper calculation | 20,116.83 | 5,727 | 14,065 | 1,777.633 | 80,009.34 | 93,544.78 |

All three released the boosters on tick 3,523. All reached orbit
without a mount failure. Compare the last two rows with the unscaled
result of 841.522 kg. Most of the fuel difference came from the
choice of coefficients.

For a separate replay, disable guidance and apply full throttle.
Apply full positive pitch for six ticks after 30 s. Release the stick
and continue to 55 s. Leave the other control settings unchanged.

| Method | Pitch rate after pulse, rad/s | Incidence at 31 s, ° | Height at 55 s, m | Speed at 55 s, m/s |
|---|---:|---:|---:|---:|
| Reference | 0.041980 | 2.3745 | 16,829.06 | 702.408 |
| Scaled standard grid | 0.042002 | 2.2928 | 16,623.39 | 692.788 |
| Cheaper calculation | 0.042002 | 2.2927 | 16,623.20 | 692.778 |

The cheaper build also flew the [recovery sequence](../../tests/game/recovery.crs)
without the save and reload step. The released tank descended at
6.065 m/s at 36 m altitude. Both bodies landed intact and the three
canopies collapsed.

## Test of a cheaper calculation

Use one rule for all part counts. Prepare the geometry in the existing
part force tasks. Reuse the scratch storage of the world. Give each
worker a range of parts. Keep the force and moment of each part for
the structural solver.

1. For a clear cylinder, evaluate two cross sections at height fractions
   `(1 ± 1/√3) / 2`. At each section use the local velocity, including
   rotation, elastic motion and travel. Integrate the pressure around
   the windward half of the circle. For transverse velocity `u`, radius
   `r` and section length `h`, the result before the Mach multiplier
   and trial scale is `−(4/3) ρ r h |u| u`. Use the mean square speed
   around the rim for skin friction and include its spin moment.
   Sample each exposed end at eight angles and two radii.
2. Where there can be an obstruction, use the original patch rule
   with 16 × 3 cells on round surfaces and 8 × 4 on fins. Keep the
   patch rule for cones and fins. Skip a whole tree branch when all
   its parts belong to the same continuous wall as the sample.
3. Add each moment at the displaced center and transfer it to the
   nominal part center. Retain the game's own force evaluation times.

A first trial used eight angles and two heights even under partial
shielding. It changed 181 survival decisions. Shifting the angles by
half an interval still changed 59. Reject that rule.

### Failure near a strength limit

Repeat the [4,525-state sweep](aerodynamic-audit.md#effect-of-the-grid-on-damage)
with the trial scale. Use 450, 650, 865, 1,010 and 1,300 m/s to cross
strength limits again. The double grid gave 1,438 states with a failure.
The cheaper calculation changed the set of failed mounts in three
states. Two changed survival. All three used the side tank.

| Tank slot | Speed, m/s | Pitch | Affected check | Demand / limit, double grid | Bodies after release, cheaper / double / quadruple |
|---:|---:|---:|---|---:|---:|
| 1 | 1,010 | 81° | Part 1 shear | 1.000276 | 2 / 3 / 3 |
| 1 | 1,300 | 140° | Part 2 bending | 0.998571 | 2 / 1 / 1 |
| 2 | 1,010 | 175° | Part 4 shear | 0.998222 | 2 / 1 / 1 |

At 81° both methods broke part 2 in bending. A check of the largest
demand alone would miss the extra failure at part 1. At 175° the
standard grid also broke part 4. The two finer grids agreed on all
three separations. They share the same force law.

## Timing and flexure

Use a Threadripper PRO 7995WX, Crust `7784a16`, eight workers, and
60 Hz. Measure one `flightBatch` call per tick. Exclude drawing and
exhaust effects. For each [rigid stack](../../benchmarks/stack.crs), fly
17 launches of 600 ticks each. Include ignition transients. Require
each stack to stay intact and separate it after tick 600. Measure
separation separately. Use CPUs 16–23 for both builds. Times are in µs.

| Parts | Method | Median | 95th percentile | Maximum | Separation, 95th percentile |
|---:|---|---:|---:|---:|---:|
| 100 | Reference | 32 | 62 | 118 | 11 |
| 100 | Cheaper calculation | 76 | 108 | 202 | 11 |
| 1,000 | Reference | 407 | 592 | 4,099 | 108 |
| 1,000 | Cheaper calculation | 741 | 928 | 4,583 | 99 |

No tick accumulated a backlog at normal speed. The 1,000-part stack
reached 75.15 m/s in the reference run and 174.34 m/s in the trial.
The reference model adds a fixed drag area for each spacer. The trial
uses the exposed wall. A stock ascent match cannot guarantee the same
balance on other designs.

### Six ticks of pitch on a flexible stack

Replace the short tank with the stock long tank. This adds one flexible
mount. Give the same pitch command after 60 ticks and continue to tick
120. Use CPUs 16–23. The table gives complete tick times over this
short stress test. The last row is a control for geometry cost.

| Method | Median, ms | 95th percentile, ms |
|---|---:|---:|
| Reference | 1.138 | 1.158 |
| Cheaper calculation before joint correction | 46.862 | 61.810 |
| Correct joint faces only | 38.925 | 63.846 |
| Correct joint faces and group continuous walls | 2.131 | 2.603 |
| Hold all obstruction shapes at rest | 1.411 | 1.468 |

The [elastic solver](../../src/sim/elastic.crs) moves centers with the
linear displacement `shift + turn × offset`. The shape calculation
uses a finite rotation. Comparing the rotated end positions opened
all 2,000 end faces after the pitch command. Each section could then
obstruct the other sections in the same rigid wall.

The [reference calculation](../../experiments/aero/surface.crs) now checks
the joint in the displacement model of the solver. Equal cylinders
with a closed rigid joint form one wall for obstruction checks. Each
part retains its own velocity, pressure, force and moment. The test
keeps 998 rigid joints closed, with four end faces before and after the
turn. It also checks that a real gap of 10 nm exposes both faces.
The elastic joint remains separate. Holding all the shapes at rest
would remove the change in exposure at that joint.

Both methods exceed 1 ms in the flexible stack test. The gap between
the grouped walls and the fixed shapes is 1.14 ms at the 95th percentile.
Measure the remaining time in the elastic solver and in the search
across the joint separately. Test one obstruction per continuous wall
while retaining the individual load locations. Repeat the pitch test,
the three separations and the timed launches before any change to
flight physics.
