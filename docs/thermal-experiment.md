<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal flight experiment

Run `make experiment-thermal`. For one worker, run
`./build/thermal-bench --single-worker --test`. The [experiment](../experiments/thermal/run.crs)
uses a separate part directory. The game has no thermal damage system.

## Entry results

Use two temperatures per part for the next flight test. A single temperature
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

Two results need a check before part selection can depend on these values.
The empty shield survived the 2.95 km/s pass. Also, the nose-first pod
survived this pass. The model distributes heat over the full skin of a
part. Compare the temperature of the nose with that of the barrel in a
test with separate surface zones. Check the effect of changes in attitude
before the selection of material limits.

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

For a warp test, split the interval at changes in illumination. Compare
the first crossing with direct simulation. Measure the cost with the
fleet scheduler before use of thermal events in a mission.
