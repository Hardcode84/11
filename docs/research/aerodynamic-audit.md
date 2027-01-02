<!-- SPDX-License-Identifier: Apache-2.0 -->

# Aerodynamic accuracy for flight

[Research record](README.md) · Results apply to the test conditions in this report.

This report describes an earlier experiment. Its reference is the
[fixed area model](../../experiments/aero/default.crs). See the
[pressure mesh](../aerodynamic-flight.md) for the model in the game.

See the [flight calibration results](aerodynamic-calibration.md) for the
scaled force law, the powered steering test and the cost of flexure.

The test used the reference model. Keep the CPU surface model as
a comparison tool. Stop work on finer shadow edges until a flight test
shows that an edge error changes a decision. The tests give no basis for
a general limit of 0.1% on peak angular impulse error.

The [flight requirements](../flight-requirements.md) specify the effects of
attitude, exposure and changes in shape on motion and loads (F3), damage
(F5), continuity (F6) and time warp (F11). Three results determine the
order of work.

1. With the stock rocket, the surface model used 940 kg more fuel.
   Halving the cell counts in both directions used 0.067 kg more.
2. With the smaller grid, two of 4,525 test states changed from survival
   to failure. Both were close to a mount limit. The usual grid agreed
   with both finer grids on every failed mount.
3. With 1,000 parts, even the smallest grid took 5.70 ms per tick at the
   95th percentile. The [target for the complete physics tick](../vehicle-physics.md#timing-experiment-and-decision)
   is less than 1 ms.

## Scope of the tests

These measurements use separate Crust builds of revision `68c0860` with
Crust `7784a16`. Use the default task pool on a Threadripper PRO 7995WX
with CPU affinity 8–15. Use 60 ticks per second. The tests exclude the
display and exhaust effects. The [CPU benchmark](aerodynamic-experiment.md)
runs with `make bench-aero`. The flight replacements and load probes below
were temporary tests. The benchmark command runs the original tests only.

For each grid, change the two initial cell counts for each type of
surface in [the integration code](../../experiments/aero/coverage.crs).
Keep the same subdivision rules and five interior checks. Use the same
grid for all vehicles in a run.

| Grid | Round surface | Fin |
|---|---:|---:|
| Small | 8 × 2 | 4 × 2 |
| Half | 16 × 3 | 4 × 2 |
| Standard | 32 × 6 | 8 × 4 |
| Double | 64 × 12 | 16 × 8 |
| Quadruple | 128 × 24 | 32 × 16 |

## Powered ascent

Launch the [stock rocket](../../designs/Rocket.ship) with its
[ascent controller](../../controllers/ascent.crs). Use the same input as
[the orbit test](../../tests/game/orbit.crs). Call `flightBatch` for one
tick at a time for 18,000 ticks. Record each change in body count, pilot
state and failure state. Read the fuel of the active stage and the
apsides at the end of the run.

For the surface tests, omit only the call to
[`aero`](../../experiments/aero/default.crs) in `partForce`. After the force tasks
finish in [`prepareForces`](../../src/native/motion.crs), run `flowRun` with
`flowModel()` at the current state if an active body has air. Use a new
store for all bodies on each such call. Add each active part's force and
moment. Add the moment of that force about the nominal part center from
the elastic displacement. Keep the flight code for thrust, gravity,
flexure, damage, scripts and detached stages. Keep the fins fixed.
This test uses the game's force evaluation times. The separate steering
test uses a midpoint estimate.

| Method | Height at 60 s, m | Second separation, tick | Engine cutoff, tick | Fuel, kg | Periapsis, m | Apoapsis, m |
|---|---:|---:|---:|---:|---:|---:|
| Reference | 20,227.07 | 5,736 | 14,049 | 1,781.083 | 80,007.92 | 93,548.24 |
| Small | 11,453.51 | 5,585 | 17,013 | 841.098 | 80,017.23 | 92,200.52 |
| Half | 11,453.90 | 5,585 | 17,011 | 841.455 | 80,007.08 | 92,199.32 |
| Standard | 11,454.44 | 5,585 | 17,011 | 841.522 | 80,012.14 | 92,197.68 |
| Double | 11,454.51 | 5,585 | 17,011 | 841.495 | 80,007.46 | 92,201.44 |
| Fixed 256 samples per face | 11,465.75 | 5,585 | 17,017 | 839.905 | 80,020.14 | 92,192.52 |
| Standard with 1% more force and moment | 11,409.68 | 5,585 | 17,054 | 830.552 | 80,004.33 | 92,274.80 |

All runs released the boosters on tick 3,523 and reached the target
orbit without a reported mount failure. The controller burns until it
gets the required periapsis. This hides much of the change in drag.
Engine cutoff occurred 49.37 s later with the standard model. Peak dynamic pressure fell from 33.17 to 14.53 kPa.
Even a 1% change in the surface loads cost 10.97 kg and 43 ticks.

The [smoke test](../../tests/game/smoke.crs) checks both current apsides to
within 1 m. Keep this check for regressions with the same model. Use the
orbit test's mission limits and check the fuel reserve and timing
separately when comparing different models.

### Cause of the change in drag

Keep the 15 parts on the rocket. Set the altitude to 1 km, the spin to
zero and the velocity along the rocket axis. Divide the opposing axial
force by dynamic pressure to get the effective drag area.

| Speed, m/s | Reference, m² | Standard, m² |
|---:|---:|---:|
| 150 | 1.470 | 12.070 |
| 340 | 1.470 | 15.906 |
| 450 | 1.470 | 13.583 |

At 150 m/s, the pod, packed parachute and two boosters contribute
4.331, 2.174 and 5.134 m² respectively in the surface model. Their
current values are 0.650, 0.040 and 0.460 m². The
[collision shapes](../../src/sim/hulls.crs) give these parts flat end
faces. The [pressure law](aerodynamic-experiment.md#test-coefficients)
gives an exposed face normal to the flow a coefficient of two before
the Mach correction. The reference model assigns drag areas by part type.
Neither calculation establishes the intended flight balance. Select the
drag areas and attitude response for the game before tuning integration.

## Mount failure

Use the eight-part vehicle with aft fins, the nine-part vehicle with
a side tank in each of slots 0, 1 and 2, and the 12-part mixed vehicle
from [the steering test](../../experiments/aero/steering.crs). Keep the
displaced port fixed. Use air loads alone at 1 km with zero initial
spin. Call `forceLoads` before advancing the body. Compare each mount's
axial, shear, bending and torsion demand with its own limit. Include
elastic bending as in [the flight check](../../src/sim/loads.crs).
A ratio above one indicates failure. The displayed peak
force alone misses bending and torsion.

### Initial state of the steering tests

| Vehicle | Maximum ratio at 450 m/s | Maximum ratio at 225 m/s |
|---|---:|---:|
| Eight parts | 1.412 | 0.334 |
| Nine parts, slot 0 | 1.909 | 0.451 |
| Twelve parts | 1.425 | 0.337 |

At 450 m/s, all three vehicles failed the axial check at part index 1
with neutral fins, before the first command. The original steering test
advances an intact body without this check. Keep these cases for
numerical stress tests. A flight with the same isolated loads and the
game's failure rule would lose a mount before the measured reversal.

### Effect of the grid on damage

For each of the five assemblies, use speeds of 160, 225, 300, 350 and
450 m/s. For each integer pitch `i` from 0 to 180 degrees, set the
azimuth to `137.507764 × i` degrees. Reset the state and failure flags
for each sample. Keep the fins neutral. Compare the set of failed
part indices before separation. Check that the peak ratio exceeds one
exactly when `forceLoads` reports a failure.

| Grid versus quadruple | Different set of failed mounts | Different survival result | 95th percentile of absolute difference in peak ratio |
|---|---:|---:|---:|
| Small | 18 | 10 | 0.01553 |
| Half | 4 | 2 | 0.00433 |
| Standard | 0 | 0 | 0.00138 |
| Double | 0 | 0 | 0.00033 |

The finest grid gave 1,908 states with a failure. The half grid added
a failure at part 2 for slot 0 at 300 m/s and 122° (0.99880 to 1.00354)
and at part 4 for slot 1 at 350 m/s and 154° (0.99969 to 1.00157).
The small grid also missed a failure at 300 m/s and 83° in slot 0
(1.01640 to 0.97865). The sample gives no estimate of failure
frequency in play. All grids use the same force law. Agreement between
grids measures sensitivity to sampling.

## Steering at 225 m/s

Repeat Alternate, Hold, Sine and Ramp for all five assemblies. Use the
same neutral warm-up tick, then 120 ticks with immediate commands up to
±0.12 rad. Use the last exposed fin area for the midpoint estimate
(`finCached`, one step). For each grid also run `freeRefresh` with eight
steps per tick. Check the last available loads at each tick boundary.
All 20 cases on each grid passed these mount checks. These checks can
miss a peak inside a tick.

The first two columns of results compare the two time rules on the
same grid. The last three compare the one-step result with a common
eight-step result on the double grid. Take each maximum over all
commands, vehicles and ticks. Use the reported relative position,
orientation basis and spin at each tick boundary.

| Grid | Peak impulse difference, % | Attitude difference, ° | Position vs common, mm | Attitude vs common, ° | Spin vs common, rad/s |
|---|---:|---:|---:|---:|---:|
| Small | 1.132 | 0.0145 | 25.6 | 0.270 | 0.00779 |
| Half | 0.207 | 0.0163 | 7.8 | 0.167 | 0.00385 |
| Standard | 0.238 | 0.0150 | 2.5 | 0.113 | 0.00185 |
| Double | 0.055 | 0.0151 | 0.14 | 0.015 | 0.00024 |

A 0.1% impulse limit would reject three grids. Their largest attitude differences
from time integration alone are all below 0.017°. The common comparison
shows a larger effect from spatial sampling. This is a two-second
response with prescribed commands. The game has fixed fins. These runs
cannot establish what a player can feel or whether a feedback controller
can hold a heading in a long flight.

## Cost per tick

Measure the elapsed time around `flightBatch`. For the stock ascent use
the first 3,600 ticks, including booster release. For the
[stack benchmark](../../benchmarks/vehicle.crs), measure the first 60 ticks
after ignition. Require one intact body at tick 60, then separate the
lower stage and require two bodies. Exclude that last separation from
the time. In a separate run at the state on tick 60, reuse the surface
store, run one warm-up pass and time 51 calls to `flowRun`.

Each entry gives the median and 95th percentile in µs. Use the median
of each statistic from three runs. All repeated ascent runs gave the
same recorded flight values.

| Method | Stock, 15 parts | Stack, 100 parts | Stack, 1,000 parts | Surface pass alone, 1,000 parts |
|---|---:|---:|---:|---:|
| Reference | 21 / 27 | 61 / 67 | 573 / 593 | — |
| Small | 109 / 187 | 463 / 490 | 5,175 / 5,698 | 4,538 / 4,574 |
| Half | 177 / 311 | 692 / 722 | 7,244 / 7,807 | 6,621 / 6,651 |
| Standard | 474 / 812 | 1,683 / 1,749 | 16,201 / 16,770 | 15,391 / 15,508 |

On the large stack, the 95th percentile with the standard grid exceeded
the 16.67 ms interval at normal speed. The median of the three maximum
tick times was 56.15 ms. Storage reuse alone cannot meet the target.
All three grids gave the same speed to six decimal places after one
second on this stack (17.097732 m/s).

These short stack runs can reject an expensive method. To accept a
method, use the full timing procedure with at least 10,000 active ticks
per size, event times, maximum cost and backlog. The stock column
covers only the first minute. For example, the reference flight reached
899 µs at the 95th percentile in the last minute.

## What the original experiment establishes

| Test | Keep | Interpretation |
|---|---|---|
| Pixels, square tiles, spans and [transverse sweep](aerodynamic-experiment.md#one-rule-for-all-vehicles) | Analytic areas, edge cases, part ownership and task balance | The 460 µs median for 2,000 parallel cylinders measures projected pressure for one direction. Opposite local velocities, fin lift and wall friction require more information. |
| [Local flow](aerodynamic-experiment.md#local-flow-test) and [coverage](aerodynamic-experiment.md#partial-wake-coverage) | Vacuum, symmetry, spin, shape changes and per-part forces and moments | The 65,536-sample comparison uses the same geometry and coefficients. The direction sets sample selected combinations of pitch and roll. They cannot validate the force law. |
| [Search](aerodynamic-experiment.md#shared-obstruction-search) and [ray bounds](aerodynamic-experiment.md#bounds-on-ray-travel) | Check identical results with the full search, with different worker counts and after separation | The checks detect missed obstructions at the same sample sites. They cannot detect a shadow between those sites. Each body has its own wake calculation. |
| [Wall friction](aerodynamic-experiment.md#separate-exposure-for-wall-friction) | Flush joints, gaps, tangency, skin drag and energy loss | A change in the number of tank sections must preserve the load on an unchanged exterior. The skin coefficient and wake length are test inputs. |
| [Free flight](aerodynamic-experiment.md#free-flight) | Damping, energy balance, drift and error under step refinement | A requirement that every error decrease at each refinement can reject small changes in the times at which samples cross a shadow. Check the size and trend of the errors. |
| [Abrupt changes](aerodynamic-experiment.md#abrupt-changes-in-flight) | First load after release, fin reversal and canopy opening | A stale force can act on the wrong body. Check the first affected tick separately. The canopy uses a prescribed drag area. |
| [Steering](aerodynamic-experiment.md#repeated-fin-commands) and [wall samples](aerodynamic-experiment.md#wall-samples-during-steering) | Command sign, accumulated impulse, torque jumps and comparisons at identical states | Keep the five checks that reduced the tick 48 jump. Use the tight impulse, gain and phase limits as numerical diagnostics. |

Three distinctions matter when reading the numerical tests.

- The equivalent arm divides the net torque error by the reference
  net force magnitude. Opposing errors can cancel. Near zero net force
  the ratio is ill-conditioned. A 5 mm limit cannot protect each joint.
- The peak impulse metric divides the largest vector difference by
  the largest reference impulse over the run. The two peaks can occur
  on different ticks. Compare attitude and rotation rate as well.
- The reported delay is the phase difference of one frequency component
  of the response, expressed as time. A 100 µs limit is 0.006 tick.
  This test excludes input and display latency. For reversal on every
  tick it checks only the sign of that component.

## Decision for the next test

1. Set the intended fuel reserve, ascent time and drag response for the
   stock flight. Include an uncapped and a capped stack, a side tank,
   a tumble and a parachute descent. Replay fixed inputs as well as the
   controller so that feedback cannot hide a change in response.
2. Test fewer surface calculations on the same flight path. For example,
   integrate an exposed straight wall once for adjacent sections that
   move together. Distribute forces and moments back to the mounts.
   Check the reactions at every joint when the sections bend or separate.
   Use the same rule for all vehicles.
3. Reject a method that reverses steering or damping, applies a stale
   force after an event, changes the mission result or exceeds the tick
   budget. Inspect every changed failure at the same state and repeat
   it with finer sampling. Record the mount, margin, time and resulting
   separation. Keep the strength limits unchanged.
4. Resume the projected-edge test only if a missed shadow changes a
   flight or failure result under the selected force law. Use the
   recorded Sine and Hold cases to isolate that error.
