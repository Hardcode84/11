<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal flight experiment

Run `make experiment-thermal`. For one worker, run
`./build/thermal-bench --single-worker --test`. The [experiment](../experiments/thermal/run.crs)
uses a separate part directory. The game has no thermal damage system.

## Entry results

Use a separate core and skin in the first test. A single temperature
can hide a dangerous surface temperature. At 2.95 km/s the single temperature
of the bare pod reached 475 K. With the same heat capacity in two layers,
the skin reached 1,270 K and the core reached 330 K.

The table gives peak temperatures from the explicit calculation. Each row
starts at the top of the atmosphere of Lyra. The periapsis refers to the
initial orbit without drag. At zero degrees the base of the pod faces the
airflow. Keep the angle constant during the pass.

| Speed (km/s) | Periapsis (km) | Angle (deg) | Initial ablator (kg) | Pod skin (K) | Shield (K) | Result |
| ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 2.08 | 20 | 0 | No shield | 866 | — | Below limit |
| 2.95 | 20 | 0 | No shield | 1,270 | — | Pod limit at 50.25 s |
| 2.95 | 20 | 0 | 0 | 290 | 1,678 | Below limit |
| 2.95 | 20 | 0 | 20 | 290 | 1,679 | All ablator used |
| 2.95 | 20 | 0 | 60 | 290 | 950 | 7.85 kg left |
| 2.95 | 20 | 30 | 20 | 406 | 1,609 | Below limit |
| 2.95 | 20 | 60 | 20 | 938 | 950 | Below limit |
| 2.95 | 20 | 90 | 20 | 1,204 | 950 | Pod limit at 56.08 s |
| 2.95 | 20 | 120 | 20 | 1,238 | 950 | Pod limit at 53.67 s |
| 2.95 | 20 | 150 | 20 | 1,146 | 950 | Pod limit at 65.27 s |
| 2.95 | 20 | 180 | 20 | 1,006 | 950 | Below limit |
| 2.95 | 45 | 0 | 20 | 290 | 1,442 | Left the atmosphere |
| 4.20 | 0 | 0 | 20 | 290 | 2,308 | Shield limit at 20.43 s |
| 4.20 | 0 | 0 | 140 | 290 | 950 | 40.73 kg left |

## Surface temperatures

Use the [three-zone test](../experiments/thermal/zones.crs) to select a
pod model. One skin temperature gave the wrong decision for the nose.
Independent zones also changed the result for a slow return. With a
10 s time constant for heat transfer across the skin, the bare pod
survived the slow return. The nose still exceeded the limit on the fast
return. This time constant is a game parameter.

| Case | One skin (K) | Separate zones (K) | 60 s transfer (K) | 10 s transfer (K) |
| --- | ---: | ---: | ---: | ---: |
| Bare, base first, 2.08 km/s | 866 | 1,269 | 1,206 | 1,061 |
| Bare, base first, 2.95 km/s | 1,270 | 1,824 | 1,783 | 1,660 |
| Shield, 0 deg, 2.95 km/s | 290 | 290 | 290 | 290 |
| Shield, 60 deg, 2.95 km/s | 938 | 1,069 | 1,040 | 985 |
| Shield, 90 deg, 2.95 km/s | 1,204 | 1,307 | 1,292 | 1,257 |
| Shield, 180 deg, 2.95 km/s | 1,006 | 1,477 | 1,426 | 1,270 |

Each cell gives the highest pod skin temperature. Use a 20 km periapsis
and 20 kg of ablator for the shield cases. Keep the pressure and motion
history the same for each column.

The [experiment build](../experiments/thermal/pressure.crs) adds three
sums to each pressure load. For each visible span, use the velocity at
its center. Include angular velocity about the center of the part.
For zero spin, the test compares total heat input with the result from
the pressure force at each tick. The tolerance is 0.1% plus 0.1 W.
A separate check gives local speeds of 90 and 110 m/s on opposite sides
of a part that moves at 100 m/s.

For the upright 2.3 m pod, put the zone boundaries at 0.22 and 1.51 m
above the base. Give the base, barrel and nose 28%, 49% and 23% of
the skin heat capacity. Use the same fractions for radiation, convection
and conductance to the core. Each zone has a link to the same core.
For lateral transfer, decrease each temperature difference from the
capacity-weighted mean by the same fraction per step. This conserves
thermal energy. Use only the sum of the three inputs on other parts.

## Flight checks

The [flight trials](../experiments/thermal/flight.crs) gave these results.

- The stock rocket reached 377 m/s in 35 s. The maximum skin temperature
  was 309 K. This check includes aerodynamic heating. It excludes heat
  from engines.
- For free rotation, start base first at 2.95 km/s with 0.2 rad/s about
  the transverse axis. Use the flight torque and rotation functions.
  The bare pod reached 9.53 rad/s. With a dry shield it reached 9.29 rad/s.
  With 10 s transfer the peaks were 1,296 K and 1,281 K respectively.
  The dry shield protected the pod at a fixed angle of zero degrees.
  It could not keep the nose out of the airflow during rotation.
- For two passes, start the bare pod at 2.60 km/s with a 55 km periapsis.
  Hold the base into the airflow. Use the exit state and the conic solver
  to find the next entry tick. Keep all temperatures during 3,743 s of
  cooling in vacuum with zero solar input. The base returned at 290 K
  with 10 s transfer. The two peaks were 925 and 903 K. Without lateral
  transfer the peaks were 1,170 and 1,139 K. Both passes ended above
  the atmosphere.

## Test conditions

The [entry calculation](../experiments/thermal/entry.crs) uses the stock
crew pod and a [test shield](../experiments/thermal/parts/shield.crs) with
a diameter of 2.24 m and a dry mass of 140 kg. Use the flight pressure
raster, gravity and translation functions at 60 Hz. Keep the parts rigid.
Use one pressure pass per tick. The reference calculation uses eight thermal
steps per tick. Add its remaining ablator to the dry mass for the next tick.
All solvers receive the same trajectory and pressure data.

Stop at 290 m/s, at the reference surface or on exit from the atmosphere.
Record the first tick at 1,100 K on the pod or 1,800 K on the shield.
Continue with the intact geometry after a limit crossing to measure the
peak. The result gives no prediction of breakup, landing or orbital escape.

Use these trial parameters for all passes.

- Set the initial temperature to 290 K and the surroundings to 250 K.
- Use 800 J/(kg K) of dry mass. Assign 6% of the heat capacity to the skin.
- Use 450 W/K between skin and core on the pod, 40 W/K on the shield
  and 100 W/K between cores.
- Use the surface of a closed cylinder for radiation with emissivity 0.8.
  Use an air conductance of 15 times the density times (1 + projected area)
  in SI units.
- At 950 K use 3 MJ per kg of ablator. After depletion, add the remaining
  energy to the skin.

For a rigid vehicle with zero angular velocity, subtract the velocity term
from the [pressure force](aerodynamic-flight.md). Divide the remaining
axial force magnitude by the density, the square of the speed and the
pressure coefficient. This gives the projected area weighted by the
square of the cosine of the incidence angle. The [test](../experiments/thermal/projection.crs)
reads the force before the application of density and speed.
Use 80% of this area and 20% of the visible projected area for heating.

    heating power = 0.0007 × weighted area × speed³ × sqrt(density / part radius)

Use the pressure result for each tick. With the exposure from one raster
at 1,000 m/s for the full pass at 150 degrees, the pod limit came 22 ticks
late. The error in ablator use was 0.132 kg. The acceptance limit was 0.1 kg.
Rotation and flex change the local velocity. For those cases, calculate
incidence from the normal and local velocity of each visible span before
the force reduction.

## Solver checks and cost

Both [solvers](../experiments/thermal/solve.crs) use `f32` and keep the
remainder of each change in temperature. Position and motion use the
flight types. The explicit solver limits joint transfers at both ends.
The implicit solver uses a tree with one parent per node, a linear
approximation to radiation, and at most one surface with ablator.
It calculates the energy necessary to hold that surface at 950 K.
It solves the tree again after removal of this energy.

In the [joint test](../experiments/thermal/checks.crs), 1 MJ went to the
core and 1.5 MJ removed 0.5 kg of ablator. In a separate test, 32 small
parts received heat from one hot hub. After one tick the hub error was
66.67 K with the explicit solver and 13.95 K with the implicit solver.
Check the joint time constants before use of the explicit solver on very
light parts.

In all 14 entries the largest peak error was 0.090 K for the explicit
solver and 0.115 K or less for the implicit solver. The difference in
first failure time was at most one tick. The maximum difference in
ablator use was less than 0.002 kg. These are differences from the
eight-step reference. They give no measure of material accuracy.

The [timing test](../experiments/thermal/timing.crs) used a Threadripper
PRO 7995WX with one worker. Each of 40 samples contains the mean time for
a batch of at most 16,384 part updates. Include the pressure result read,
heat input and solver. Exclude the pressure pass, allocation, failure
processing and display. Both vehicles have no ablator.

| Vehicle | Explicit median / P95 (µs per tick) | Implicit median / P95 (µs per tick) |
| --- | ---: | ---: |
| Stock rocket, 15 parts | 0.221 / 0.225 | 0.264 / 0.267 |
| Stack, 256 parts | 3.781 / 3.891 | 5.531 / 5.625 |

### Cost of heat collection

Measure the full pressure pass separately. Put the vehicle across the
airflow at 1,800 m/s. Include the pressure result read. Exclude the
temperature solver. Use 40 groups of eight passes after one warm-up
group. The table gives median times per pass on the same processor.
The control used the pressure code from before the experiment with
the same timing loop.

| Parts | One worker, control / zones (µs) | Eight workers, control / zones (µs) |
| ---: | ---: | ---: |
| 15 | 738 / 859 | 223 / 230 |
| 256 | 1,245 / 1,606 | 278 / 309 |

The cost of heat collection was higher than the cost of the solver.
Keep the extra three sums out of the game build during these tests.

## Time warp

The [eclipse test](../experiments/thermal/eclipse.crs) uses four circular
orbits at 80 km, a fixed star direction in the orbit plane, the apparent
discs of Lyra and Vesper and a 2,400 W input in full light. Start both
layers at 300 K. Interpolate the first crossing of 440 K between steps.

| Implicit steps per orbit | Peak (K) | First crossing (s) |
| ---: | ---: | ---: |
| 122,880 | 450.00 | 2,513.58 |
| 2,048 | 449.99 | 2,514.33 |
| 512 | 449.93 | 2,516.64 |
| 128 | 449.84 | 2,524.86 |
| 16 | 446.09 | 2,663.21 |
| 122,880 with constant mean input | 414.04 | None |

Do not use mean power alone to predict thermal events. A peak error of
0.16 K still gave an event error of 11.28 s. Also, one step of 4,200 s
for a surface that cooled from 1,000 K to 250 K in vacuum gave errors
of 250 K and 503 K. Both solvers had errors below 0.001 K at 60 Hz.

## Eclipse contacts and fleet cost

The [contact solver](../experiments/thermal/warp.crs) splits the orbit
at the start and end of each partial eclipse. Use the apparent disc
overlap at the midpoint of each partial step. Use fourth-order Runge-Kutta
steps for the two temperatures. Bisect the first step that reaches the
limit. The core and skin have heat capacities of 20 and 10 kJ/K.
The link has a conductance of 1.5 W/K. Radiation removes
5 × 10⁻⁸ times the fourth power of the skin temperature in watts.

At 80 km, use eight steps per partial eclipse. The 96 s step limit gave
a peak of 450.000 K and a first crossing at 2,513.573 s in 157 steps.
The reference took 491,520 steps. The time errors for step limits of
48, 96 and 256 s were 0.013, 0.004 and 0.345 s. The 451 K test gave
no event.

The [fleet test](../experiments/thermal/fleet.crs) uses 100 circular
orbits from 90 to 189 km at 1 km intervals. Each vehicle starts on the
star side of the planet. Run one task per vehicle. Limit the flight
scheduler to the first predicted event. If the scheduler uses a shorter
interval than the original request, calculate the temperatures again
for the actual interval. Commit only those values.

Use a 96 s step limit. Compare each orbit with the fine reference over
four periods. Require a peak error below 0.25 K and a first crossing
error below 1 s. The first event was on a background vehicle at
2,527.700 s. The reference gave 2,527.704 s. All three methods gave
the same stop tick. All other vehicles were below the limit.

| Partial eclipse steps | Maximum time error (s) | Maximum peak error (K) | One worker (µs) | Eight workers (µs) |
| --- | ---: | ---: | ---: | ---: |
| Scheduler alone | — | — | 218 / 236 | 220 / 226 |
| 8 | 0.0081 | 0.0019 | 1,465 / 1,484 | 404 / 413 |
| 2 | 0.0103 | 0.0096 | 995 / 1,011 | 348 / 355 |
| 2 or 8 | 0.0103 | 0.0096 | 1,079 / 1,092 | 358 / 363 |

Times give the median and P95 for 20 requests of 1,000,000 ticks after
two warm-up requests. Use a 500 K limit to measure full requests.
For the separate 440 K stop, one sample with the adaptive method took
1,345 µs with one worker and 606 µs with eight workers.

### Limits near a peak

Set two more limits for each orbit. Put one 0.005 K below the reference
peak and the other 0.005 K above it. With two steps per partial eclipse,
the solver missed 47 of the 100 lower limits. With eight steps, it found
all 100. Neither method gave a false event at the higher limit.

Use two steps far from the limit. Change to one eighth of the partial
eclipse duration when the temperature difference is small. For this
pair of nodes below 500 K, the maximum rate of increase is bounded by
(2,400 + 1.5 × 500) / 10,000 = 0.315 K/s. Multiply this rate by the
partial eclipse duration. Add 0.02 K for integration error. Use the
result as the distance from the limit for the change in step size.
Use the same input power when a request ends inside the last step.

This method found all 100 lower limits and gave no false events.
The test repeats each forecast up to the predicted crossing to check
the temperature at the stop. The extra median cost of full requests
stayed below 1 ms with both worker counts.

Keep the test separate from the game. The cost increases with the
number of orbits. Each test vehicle has only one pair of temperatures
and the star direction is fixed. For an actual part tree, calculate
the rate bound from all incident heat sources and links. Test the
contact times with eccentric motion and changes in attitude before
use of these events in a mission.
