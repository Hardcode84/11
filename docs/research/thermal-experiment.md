<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal flight experiment

[Research record](README.md) · Results apply to the test conditions in this report.

See [heat during flight](../flight-heat.md) for the game model and flight tests.
See the [uniform stellar heating experiment](star-heat.md) for the distance cutoff and eclipse tests.
The steps below belong to individual trials.

Run `make experiment-thermal`. The [experiment](../../experiments/thermal/run.crs)
uses a separate part directory.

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

Use the [three-zone test](../../experiments/thermal/zones.crs) to select a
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

The experiment uses the [flight pressure calculation](../../src/aero/pressure.crs)
and the regions of the [stock command module](../../parts/stock/systems.crs).
For each visible span, use the velocity at its center. Include angular velocity about the center of the part.
For zero spin, the test compares total heat input with the result from
the pressure force at each tick. The tolerance is 0.1% plus 0.1 W.
A separate check gives local speeds of 90 and 110 m/s on opposite sides
of a part that moves at 100 m/s.

The original test used boundaries at 0.22 and 1.51 m above the base
of the upright 2.3 m pod. The stock part now sets the boundaries at
10% and 66% of its height. The base, wall and nose use 28%, 49% and
23% of the skin heat capacity. Use the same fractions for radiation, convection
and conductance to the core. Each zone has a link to the same core.
For lateral transfer, decrease each temperature difference from the
capacity-weighted mean by the same fraction per step. This conserves
thermal energy. Use only the sum of the three inputs on other parts.

## Flight checks

The [flight trials](../../experiments/thermal/flight.crs) gave these results.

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

The [entry calculation](../../experiments/thermal/entry.crs) uses the stock
crew pod and a [test shield](../../experiments/thermal/parts/shield.crs) with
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
from the [pressure force](../aerodynamic-flight.md). Divide the remaining
axial force magnitude by the density, the square of the speed and the
pressure coefficient. This gives the projected area weighted by the
square of the cosine of the incidence angle. The [test](../../experiments/thermal/projection.crs)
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

Both [solvers](../../experiments/thermal/solve.crs) use `f32` and keep the
remainder of each change in temperature. Position and motion use the
flight types. The explicit solver limits joint transfers at both ends.
The implicit solver uses a tree with one parent per node, a linear
approximation to radiation, and at most one surface with ablator.
It calculates the energy necessary to hold that surface at 950 K.
It solves the tree again after removal of this energy.

In the [joint test](../../experiments/thermal/checks.crs), 1 MJ went to the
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

The [timing test](../../experiments/thermal/timing.crs) used a Threadripper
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

The [eclipse test](../../experiments/thermal/eclipse.crs) uses four circular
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

The [contact solver](../../experiments/thermal/warp.crs) splits the orbit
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

The [fleet test](../../experiments/thermal/fleet.crs) uses 100 circular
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

The cost increases with the number of orbits. Each vehicle in this
test has only one pair of temperatures and the star direction is fixed.
Use the attachment tree trials below to assess these assumptions.

## Coast with an attachment tree

The [tree trials](../../experiments/thermal/tree_cases.crs) use the 15-part
stock rocket and a command pod with one long tank and one engine.
Start at a periapsis of 100 km on the day side. Run each trial for
6,000 s. Set each node to 210 K for the cold trials. For the hot trial,
set the last liquid engine core to 480 K and all other nodes to 290 K.
Use low skin thresholds to measure the time of the first event.

Use the actual dry masses and attachment links. Give each part a core
and a skin. Use 800 J/(kg·K) and put 6% of the heat capacity in the
skin. Use 450 W/K between skin and core and 100 W/K across each joint.
Use a cylinder for each part. Keep all cylinder axes parallel to the
vehicle axis. Multiply the projected area by 1,250 W/m² and the solar
flux ratio from the power system. Include the distance to the star and
the shadows of celestial bodies. Exclude shadows from other parts,
internal power dissipation and engine operation.

The reference uses 360,000 implicit steps. At each step, sample the
orbit, the attitude and the light at the middle of the tick. The
[forecast](../../experiments/thermal/tree.crs) uses the same conic and
light data. Calculate the direction of the cylinder axis from the
rotation of the rigid body. The compact vehicle has an initial angular
velocity of (0.04, 0.03, 0.02) rad/s. Its axis precesses. The stock
rocket has zero spin in the coast trials. A separate test gives it
0.015 rad/s about the Z axis. The inertia tensor and the spin fail
the free rotation conditions. The scheduler then advances one tick.

### Step limits

Use f32 for heat transfer and integer ticks for events. The orbit,
light and rotation interfaces use the flight clock and its f64 state.
The initial tests used a maximum flux ratio of 2. The inward tests
below use a separate upper bound for each vehicle and request.
Check each sample against the bound. For each skin, calculate the
length of the vector of the two power coefficients for the end and
side. Multiply this length by the maximum flux ratio.

Let B be the highest initial temperature or radiative equilibrium
temperature at maximum input, whichever is higher. At B, the hottest
node cannot receive net heat from its neighbours. For each node with
heat capacity C and radiation coefficient E, add all incident
conductances to get G. Limit the step to 1.5 C / (G + 4 E B³), 96 s
and 0.2 rad of axis rotation. Use the smallest limit in the tree.
Solve the linearized system for half the step and apply twice the
temperature change. Check the accuracy against the reference.

Mode 1 samples the light once per orbit interval of at most 128 s.
Mode 2 divides intervals with possible eclipse contacts until their
duration is at most 2 s. Mode 3 uses eight ticks for this limit.
Mode 4 also divides the maximum orbit interval and thermal step by four.

| Trial | Eccentricity | Limit (K) | Reference tick | Mode 2 tick | Max peak error (K) | Max final error (K) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Stock | 0 | 234 | 278513 | 278511 | 0.0031 | 0.0004 |
| Stock | 0.23 | 234 | 205729 | 205730 | 0.0008 | 0.0005 |
| Compact | 0.23 | 240 | 221728 | 221722 | 0.0060 | 0.0054 |
| Hot engine | 0.23 | 355 | 1929 | 1929 | 0.0055 | 0.0004 |

The errors include each core and each skin. Mode 2 found the same
first skin in all four trials. Mode 1 gave a stop 110,619 ticks too
early on the circular orbit. For the compact vehicle, mode 3 increased
the error in the first event from 6 to 45 ticks. Smaller eclipse steps
alone cannot correct the sampling error during rotation. Mode 2
overestimated the compact vehicle and hot engine peaks by more than
0.005 K. Mode 4 kept the peak skin error below 0.0025 K. It found
all four crossings at 0.005 K below the reference peaks. It gave no
events at 0.005 K above the peaks.

### Stops during warp

Keep the original sampling intervals when the scheduler shortens a
request. Interpolate the temperature change in the last step. Use the
same rounding and residual heat for the tick search and the replay.
The [stop tests](../../experiments/thermal/tree_stop.crs) check the tick
before the event and the event tick. On the eccentric stock orbit,
a new request that ended at tick 205730 gave 233.99992 K and lost
the event. Replay gave 234.00003 K. At the hot engine stop, the
adjacent core was 0.864 K warmer than in a control with zero
conductance at the engine joint.

Set the charge of the compact vehicle for power loss at tick 66975.
At this tick the flux ratio was 0.7402 during a partial eclipse.
The flight scheduler stopped at this tick. The maximum node error was
0.0043 K. Resume from the interrupted state. At 6,000 s the maximum
error was 0.0135 K relative to continuous flight.

### Cost for 100 rotating vehicles

The [fleet trial](../../experiments/thermal/tree_fleet.crs) uses 100 compact
vehicles. Put the active vehicle on an ellipse with eccentricity 0.23
and a periapsis of 189 km. Put the other 99 vehicles on circular orbits
from 90 to 188 km. Vary the spin about X from 0.01 to 0.0394 rad/s.
At a limit of 215 K, both methods selected the same skin on background
vehicle 99. The first crossing occurred at tick 1910 in the reference
and tick 1908 in mode 2. The scheduler advanced the fleet to tick 1908.
Replay to tick 1907 gave no event.

Measure 20 full requests after two warm-up requests on a Threadripper
PRO 7995WX. Use a 500 K limit and the same initial conditions for each
request. Include solar ephemeris preparation, task dispatch, allocation
and all thermal calculations. Exclude flight advancement and event
replay. Times give the median and P95 in milliseconds.

| Mode | Ticks | Thermal steps | Light samples | One worker (ms) | Eight workers (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1 | 1,000,000 | 275,954 | 13,100 | 29.134 / 29.260 | 3.825 / 3.897 |
| 2 | 60,000 | 17,824 | 5,469 | 2.996 / 3.004 | 0.406 / 0.415 |
| 2 | 1,000,000 | 294,253 | 80,912 | 52.101 / 52.120 | 6.798 / 6.848 |

Keep this solver in the experiment. At maximum warp, both modes exceed
the 1 ms target even with eight workers. Mode 1 also gives an incorrect
stop time. The next test includes the cost to recover the temperatures
of vehicles that can coast safely.

## Deferred temperature calculation

The [screening test](../../experiments/thermal/deferred.crs) uses the same
100 vehicles. Set the skin limit to 355 K. Use one coast interval of up
to 1,000,000 ticks. Keep the vehicle order and part trees fixed. All
vehicles must follow independent elliptical orbits about the same body.
Each vehicle must have one freely rotating rigid body. Only sunlight,
radiation and conduction change the temperatures.

### Exclude safe vehicles

Use the cubic interpolation from the solar power system. Project the
vector from the host to the star on its initial unit direction. At each
light key, let x be the projected distance and v the projected velocity.
For a key spacing h, the two adjacent Bézier control values are
x − hv/3 and x + hv/3. Each cubic stays between its smallest and largest
control values. Take the minimum of x − h|v|/3 over all keys. This gives
a lower bound on the distance from the host to the star.

Decrease the bound by 0.01% for rounding. Subtract the apoapsis radius
of each vehicle. Use this distance for the maximum solar flux. Include
the initial temperature of every node in B, including the engine core.
Add 0.01 K to B for rounding. These margins apply to the test orbits.
Skip the event search only if the result is below the skin limit.

Keep the initial temperatures, rounding residuals, conics, rotation data
and light keys. The retained arrays, including output space, used
183,648 bytes. The [recovery tests](../../experiments/thermal/deferred_cases.crs)
advance flight and replace the light keys in the game before they read
the temperatures. Use the original sampling intervals for an event
search and its replay. Use longer steps only for a vehicle that passed
the bound check.

### Accuracy

The cold fleet required zero event searches. The bound for the active
vehicle was 297.012 K. A separate trial set the motor core of background
vehicle 37 to 480 K. Only that vehicle required a search. The reference
reached the limit at tick 1886. The forecast selected the same skin
at tick 1889. Replay at tick 1888 kept the skin below the limit.

Compare each core and skin in the fleet with mode 4 over the first
1,000,000 ticks. Reject a recovery setting if the largest peak or final
error reaches 0.25 K.

| Maximum rotation (rad) | Eclipse step limit (s) | Max peak error (K) | Max final error (K) |
| ---: | ---: | ---: | ---: |
| 0.4 | 8 | 0.15829 | 0.33513 |
| 0.4 | 4 | 0.15616 | 0.27879 |
| 0.3 | 4 | 0.07874 | 0.16522 |

Use 0.3 rad and 4 s for recovery. A separate comparison with 60 Hz
steps on the active eccentric orbit gave errors of 0.02966 K at the
peak and 0.02739 K at the end. Before the next interval, recover the
full fleet. Carry the temperatures and residuals forward separately
for the test and mode 4. Battery depletion stopped the second request
after 295,999 ticks. The maximum peak and final errors for the second
interval were 0.06479 K and 0.14651 K.

### Timing and decision

Use the same processor, worker counts and sample counts as in the
previous trial. Times give the median and P95 in milliseconds. Each
request includes light preparation, screening and the indicated
queries. The mixed trial includes the search, replay of the hot motor
and a query for the active vehicle at the stop. Exclude flight
advancement and the initial allocation of the fleet arrays.

| Work per request | One worker (ms) | Eight workers (ms) |
| --- | ---: | ---: |
| Light preparation alone | 1.417 / 1.432 | 0.198 / 0.209 |
| Cold fleet, no queries | 1.429 / 1.437 | 0.215 / 0.218 |
| Cold fleet, one mode 2 query | 2.215 / 2.245 | 1.000 / 1.007 |
| Cold fleet, one recovery | 2.005 / 2.008 | 0.796 / 0.799 |
| Cold fleet, eight recoveries | 4.779 / 4.789 | 0.800 / 0.807 |
| Cold fleet, full recovery | 40.176 / 40.236 | 5.316 / 5.368 |
| One hot motor | 1.442 / 1.448 | 0.241 / 0.249 |

Eight workers met the 1 ms target for up to eight queries in this
trial. Repeated maximum warp still exceeds the budget. The next
interval needs the state of all vehicles before it can replace the
stored interval. Delaying that work across more intervals would
increase memory use and the time for a later query. Test a method to
combine the heat input across successive orbits. Check the same peak,
stop and final temperatures over consecutive requests. For one worker,
measure the cost of calculating the host and star keys separately.
Light preparation alone exceeds the budget for that worker count.

## Heat input over successive orbits

Use the [four-request trial](../../experiments/thermal/accumulation_cases.crs)
to check the cost of replacing one stored interval. Use the same 100
rotating vehicles and the 355 K skin limit. Each method starts with
the same temperatures. After each request, keep its temperatures and
rounding corrections for the next request. Advance the fleet once per
request. Use the actual stop tick for all methods.

### Test conditions

Use mode 6 as the timing control. Keep its sunlight samples and
rotation samples for modes 7 to 9. For each vehicle, measure the orbital
period to the nearest tick at the start of the request. Keep the last
complete orbit and the final fraction of an orbit at mode 6 resolution.
For earlier orbits, [accumulate](../../experiments/thermal/accumulate.crs)
the incident energy per unit area on the ends and the sides of each
cylinder. Split a sample at each window boundary in proportion to time.
Apply the mean power during each complete window. Use mode 6 for any
remaining fraction of a window.

- Mode 7 uses one window per orbit. Keep the thermal step limit within
  each orbit.
- Mode 8 uses the thermal step limit as the window length.
- Mode 9 also limits the rotation in each window to 0.6 rad.
- Mode 10 measures the cost of light preparation, screening, tree
  setup, orbit propagation and eclipse checks. Omit the rotation
  samples and all temperature steps.

Use these averages only if the upper temperature bound is below the
limit. Keep one window per vehicle during calculation. Discard its
sums after use. The retained arrays used 183,648 bytes for this fleet
at maximum warp, independent of the number of requests.

### Accuracy over four requests

Battery depletion stopped the second request at tick 295,999. Each
other request used 1,000,000 ticks. Compare the peak and final
temperatures of all 600 nodes with mode 4 for each request. Count a
node once if either error reaches 0.25 K. Both worker counts gave the
same temperatures to the precision shown.

| Mode | Max peak error (K) | Max final error (K) | Nodes outside tolerance by request |
| --- | ---: | ---: | --- |
| 6 | 0.10602 | 0.16522 | 0, 0, 0, 0 |
| 7 | 1.96048 | 1.46729 | 0, 143, 480, 470 |
| 8 | 0.30356 | 0.15511 | 0, 0, 1, 1 |
| 9 | 0.10532 | 0.16347 | 0, 0, 0, 0 |

Mode 7 passed the first request. The average removes the timing of
sunlight and cooling within each orbit. Errors increased when the
test continued from the recovered temperatures. In mode 8 the tank
skin exceeded the peak error limit on vehicle 1 in request 3 and
vehicle 30 in request 4. Mode 9 kept both peaks within tolerance.

On the active elliptical orbit, compare mode 9 with 60 Hz steps for
the first request. The peak error was 0.03073 K. The final error was
0.02876 K. With a motor core at 480 K on vehicle 37, only that vehicle
required an event search. The motor skin reached the limit at tick
1889 in the forecast and tick 1886 at 60 Hz. The error was 0.05 s.
Replay stopped below the limit at tick 1888 and reached it at tick 1889.

### Cost and decision

Repeat the first request 20 times after two warm-up requests. Use
the same timing boundaries as for deferred recovery. Times give the
median and P95 in milliseconds. Each method uses 63,484 light samples.

| Mode | Thermal steps | One worker (ms) | Eight workers (ms) |
| --- | ---: | ---: | ---: |
| 6 | 197,715 | 39.671 / 39.714 | 5.212 / 5.260 |
| 7 | 60,420 | 31.694 / 31.711 | 4.175 / 4.228 |
| 8 | 60,528 | 31.916 / 31.946 | 4.210 / 4.248 |
| 9 | 113,749 | 35.157 / 35.181 | 4.644 / 4.678 |
| 10 | 0 | 23.797 / 23.826 | 3.147 / 3.176 |

Keep the methods in the experiment. Mode 9 reduced the step count
by 42% and the eight-worker P95 by 11%. Mode 10 still exceeded the
1 ms target. Measure the cost of vehicle position calculations and
shadow checks separately. Test whether eclipse entry and exit times
can limit the number of samples. Include grazing contacts and shadows
from multiple bodies in that test.

## Eclipse intervals for a fleet

### Cost of the two light calculations

[Record the mode 10 samples](../../experiments/thermal/light_profile.crs)
for one vehicle at a time. Keep the time, interval length and body
selection for each sample. Include the samples that caused a shorter
step. Replay each sequence on the same vehicle. First write all
observer states. Then use those states to calculate the light.
Check the sum of the results on each repeat.

The first maximum warp request used 63,484 samples. After two warm-up
runs, 20 serial repeats gave a mean of 188.59 ns per observer state and
158.51 ns per exposure on the single-worker run. The exposure cost
includes the star position, distance, shadow fraction and decision to
subdivide. These times include the reads and writes of the sample
array. Exclude the recording pass from the timings.

### Calculation

Mode 11 uses the temperature windows from mode 9. Mode 12 measures
the same search for eclipse intervals without rotation samples or
temperature steps. Apply mode 11 only to vehicles that passed the
temperature bound. Keep the full event search and replay for each
vehicle that can reach the limit.

[Share one record](../../experiments/thermal/shadow_slots.crs) across
the fleet for each 128 s interval between light keys. Subtract the
host state from the other states before conversion to f32. Use the
four control points of each cubic to bound the displacement from
its first position. Include the largest orbital radius of the fleet
and the radius of the star in the bound on the direction of incoming
light. Check the distance of each other body from that cone. If any
body can enter the cone, use the full shadow calculation for that
interval. This preserves the combined coverage of multiple bodies.
The temporary table has at most 131 records per request. Release it
when all tasks finish.

For [host-only intervals](../../experiments/thermal/contacts.crs),
calculate the position relative to the host in f32. This trial
requires eccentricity at most 0.25 and less than 100 rad of mean
orbital motion per million ticks. Use four Newton steps for the
eccentric anomaly change x. With mean anomaly change m, solve
`x − (1 − alpha) sin(x) + radial sqrt(alpha) (1 − cos(x)) = m`.
Use x = m directly if the sum of the absolute values of the two
coefficients is at most 0.000001.

At the midpoint, compare the distance from the host to the ray
toward the star with the host radius. Include the maximum travel at
periapsis speed, the motion of the star and the angular size of its
disc. Add 0.01% of the initial orbital radius for position error.
The largest position difference from the game across the recorded
samples was 4.9012 m. The margin is an experimental setting. This
measurement covers only the test orbits.

Accept intervals of full sunlight or full shadow outside the contact
band. Halve uncertain intervals until their length is at most 1 s.
Use the visible disc area at the midpoint for partial light. Keep
each interval inside one pair of light keys.

### Checks at 60 Hz

The [contact tests](../../experiments/thermal/contact_cases.crs) compare
the times when the obscured fraction crosses 10% in either direction.
Both tests cover 3,200 s. The grazing pass kept at least 49.58% of the
star visible. In the moon orbit, Loom and Lyra each covered more than
1% of the disc at the same time for 664.167 s. All 25 intervals in
that test required the full shadow calculation.

| Orbit | Crossings found / reference | Max time error (ticks) | Max peak error (K) | Max final error (K) |
| --- | ---: | ---: | ---: | ---: |
| Grazing | 4 / 4 | 26 | 0.00040 | 0.00040 |
| Overlapping shadows | 2 / 2 | 21 | 0.16698 | 0.00299 |

On the active elliptical orbit, the first million ticks gave a peak
error of 0.02142 K and a final error of 0.01955 K. In a separate
partial eclipse, power loss stopped the flight at tick 66,975. The
peak error at that stop was 0.01129 K and the final error was 0.00894 K.
The hot motor on vehicle 37 still caused the first stop at tick 1889,
three ticks after the 60 Hz result.

### Fleet cost and decision

Repeat the four requests from the previous test. The host was the
only possible source of shadow in all four requests. All 600 nodes
stayed within 0.25 K of mode 4. The maximum peak error was 0.08026 K.
The maximum final error was 0.18431 K at battery depletion on the
second request. One and eight workers gave the same reported errors
and crossing times.

Use the same timing boundaries and repeat counts as for mode 9.
The table gives median and P95 times for the first million ticks.
Include the preparation of shared intervals in modes 11 and 12.

| Mode | Light samples | Temperature steps | One worker (ms) | Eight workers (ms) |
| --- | ---: | ---: | ---: | ---: |
| 10, original light pass | 63,484 | 0 | 23.818 / 23.851 | 3.128 / 3.155 |
| 12, shared intervals | 104,061 | 0 | 5.946 / 5.957 | 0.852 / 0.859 |
| 9, original recovery | 63,484 | 113,749 | 35.735 / 35.751 | 4.686 / 4.715 |
| 11, recovery with shared intervals | 104,061 | 119,145 | 18.486 / 18.567 | 2.483 / 2.525 |

The shorter contact steps increased the sample count. Local position
calculations and the shared exclusion of other bodies reduced the cost
per sample. The eight-worker P95 for full recovery decreased by 46%.
It still exceeds the 1 ms target. Keep this method in the experiment.
Measure the cost of rotation samples and the temperature solve
separately before changing their resolution. Measure fleet cost during
a second body's shadow separately from the host-only result.

## Rotation cost and two simultaneous shadows

Use the same 100 vehicles at Lyra. For the second test, put 100 vehicles
in circular orbits around Loom at 1,997,340 s. Increase the radius from
250 km to 448 km in steps of 2 km. Distribute the initial phases over
one turn. Advance one tick before each test series. Start the 192,000
and 1,000,000 tick requests at Loom from the same state.

### Cost of each calculation

Measure the time through each stage. For the rotation test, calculate
the incident power and accumulate the energy on each skin. Stop before
the temperature solve. Check that the rotation test and the full solve
use the same number of light samples and temperature steps per vehicle.
Modes 12, 13 and 11 give the three times for the initial method.
Modes 16, 19 and 18 give the times for the new method at Loom.

The table gives cumulative median times in ms with eight workers.
Use the same timing procedure as for mode 11. Use differences between
medians only as estimates of the cost of each stage.

| Host | Ticks | Method | Through light | Through rotation | Full solve |
| --- | ---: | --- | ---: | ---: | ---: |
| Lyra | 1,000,000 | Initial | 0.983 | 1.728 | 2.610 |
| Lyra | 1,000,000 | New | — | 1.479 | 2.211 |
| Loom | 192,000 | Initial | 10.710 | 11.044 | 11.774 |
| Loom | 192,000 | New | 1.510 | 1.634 | 1.852 |
| Loom | 1,000,000 | New | 2.110 | 2.663 | 3.461 |

At Lyra, the initial rotation calculation took approximately 0.745 ms.
The temperature solve and output took another 0.882 ms. At Loom, the
light calculation took 91% of the initial time for 192,000 ticks.

### Exclusion by orbital radius and local disc coverage

For each 128 s interval, calculate two limits on the apoapsis radius.
Below the first limit, all other bodies miss the stellar disc. Below
the second limit, one other body covers the full disc. Include the
motion of the star and the other body during the interval.

All 25 intervals in the short test at Loom had a possible second
shadow. The radius test alone (mode 14) identified 71 of the 2,500
vehicle intervals as dark. It could not exclude the second shadow
in the other 2,429. The eight-worker P95 decreased from 11.980 to
11.881 ms.

If only one other body can cause a shadow and it stays closer than
the star, use its position relative to the host (mode 15). Check
both discs for full coverage or clearance. Halve uncertain intervals
to one second or less. Calculate the union of the two covered areas
to count their overlap once. Use the full light calculation if the
distance test fails or more bodies can cause shadows.

Check one tick per second on each orbit against the full light
calculation. In 449 samples each body covered between 1% and 99%
of the star. The largest error in visible area for these samples
was 0.0091 percentage points. In the separate 60 Hz test without
rotation, the peak temperature error was initially 0.26808 K.
With the same light samples and half the maximum temperature step,
the error decreased to 0.07706 K.

### Time limits for average power

Reject continuous windows of up to 0.9 rad (mode 17). They mixed
light and darkness across contacts. Seven nodes at Loom exceeded
the tolerance in the short test. The maximum peak error was 0.80673 K.
At Lyra, 31, 33, 19 and 6 nodes exceeded the tolerance on successive
requests.

In mode 18, end the window when full darkness starts or ends, when
the step limit changes, or when the flight stops. Limit each window
to one quarter of the maximum temperature step (19.98 s here). A
limit of one half gave a peak error of 0.26361 K on the third Lyra
request. In light, also limit rotation to 0.6 rad per window. Use
a maximum of 4 s when the light calculation requires refinement.
Accumulate the flux over the window. Use the first stellar direction
and one or two rotation samples. Omit rotation in full darkness.
Keep one window per vehicle and at most 131 shared intervals per
million ticks. Discard these intervals after each request.

### Accuracy and decision

Compare all 600 nodes with mode 4. Carry each method's temperatures
and residuals across the four Lyra requests. Battery depletion stops
the second request at tick 295,999. All nodes passed with mode 18.

| Host | Request | Maximum peak error (K) | Maximum final error (K) |
| --- | --- | ---: | ---: |
| Lyra | Four successive requests | 0.21835 | 0.10860 |
| Loom | 192,000 ticks | 0.03316 | 0.03535 |
| Loom | 1,000,000 ticks | 0.06183 | 0.06187 |

Compare individual flights with the 60 Hz calculation. Mode 18 found
all four grazing crossings and both crossings during the overlap at
10% coverage. Maximum time errors were 26 and 21 ticks respectively.
The largest peak errors were 0.00020 K for grazing, 0.00552 K for
overlap, 0.02785 K at battery depletion and 0.06387 K for the
elliptical orbit. The hot motor still stopped the flight at tick
1889, three ticks after the reference. One and eight workers gave
the same reported errors and event times.

The table gives P95 times for full recovery of the 100 vehicles.
The Lyra row uses the first request.

| Host | Ticks | Mode 11, one worker (ms) | Mode 18, one worker (ms) | Mode 11, eight workers (ms) | Mode 18, eight workers (ms) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Lyra | 1,000,000 | 19.546 | 16.278 | 2.651 | 2.228 |
| Loom | 192,000 | 85.730 | 13.774 | 11.980 | 1.897 |
| Loom | 1,000,000 | 104.236 | 25.762 | 13.930 | 3.512 |

Keep mode 18 in the experiment. Both fleets exceed the 1 ms target.
At Loom, 29 of 131 intervals required a check for other bodies.
The light calculation alone took 2.138 ms at P95. Test longer
intervals inside a partial eclipse. Keep the one-second contact
limit and check both the integrated flux and the crossing times.

## Average solar heating on safe coasts

Use the upper temperature bound for the full request before selecting
the heating method. Include the hottest core and the maximum incident
power on each skin in full sunlight. If the bound reaches the limit,
use the detailed event search. Replay it if the coast ends early.
Keep the solar panel power calculation independent of this choice.

The [coarse heating tests](../../experiments/thermal/uniform.crs) apply
only to vehicles below the limit. Keep the same heat capacities,
conduction, radiation and temperature residuals. Use the maximum
temperature step for the assembly (79.92 s in these tests).

- Mode 20 uses one star distance at the middle of the coast. Apply
  uniform heat to the surface during the entire coast. For a cylinder,
  the mean projected area over all directions is one quarter of the
  surface area. This gives a factor of 1/2 for the end area and π/4
  for the side projection.
- Mode 21 uses the same area. Sample the star distance and visible
  fraction once at the middle of each temperature step.
- Mode 22 samples the visible fraction, star distance and vehicle
  orientation at one quarter and three quarters of each step. Average
  the two incident powers before the temperature solve.

Use the same million-tick timing test and mode 4 reference as for
mode 18. At Lyra, carry the temperatures across four successive
requests. Then run all methods with mode 4 for another 60 s from
their respective final temperatures. At Loom, use one request.

| Host | Mode | P95, one worker (ms) | P95, eight workers (ms) | Max peak error (K) | Max final error (K) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Lyra | 20 | 2.678 | 0.395 | 31.98 | 48.99 |
| Lyra | 21 | 3.678 | 0.572 | 7.42 | 12.72 |
| Lyra | 22 | 5.492 | 0.809 | 4.16 | 4.78 |
| Loom | 20 | 2.812 | 0.414 | 27.82 | 45.08 |
| Loom | 21 | 3.937 | 0.609 | 6.33 | 6.33 |
| Loom | 22 | 5.715 | 0.854 | 0.81 | 1.21 |

After 60 s of detailed heating, the maximum final errors at Lyra
were 36.47 K, 7.42 K and 4.75 K respectively. A change of method
preserves the temperature error in the initial state. The separate
test with a hot motor used detailed heating for vehicle 37. It stopped
at tick 1889. The 60 Hz reference stopped at tick 1886.

Mode 22 met the 1 ms target on both fleets with eight workers. Use
it as the candidate for a safe coast if errors of several kelvin are
acceptable. These tests give measured errors for the specified spins.
A spin period equal to the sample interval can put every sample at
the same angle. Keep the 0.25 K tests for the detailed methods.
Use the separate contact calculation when an event needs an eclipse
time. The coarse samples can miss a short eclipse.

### Change to detailed heating

Base the decision on the highest possible flux during the request
and the temperature limit of each part. For the cold test vehicle
the bound at Lyra was 297.012 K. The equilibrium temperature varies
with the fourth root of flux. A bound of 355 K would occur at about
2.04 times the flux at Lyra for that vehicle.

### Inward flight test

Run `make experiment-thermal`. The [inward tests](../../experiments/thermal/inward.crs)
use mode 4 for the reference and repeat the final request at 60 Hz
from the reference state. To use 60 Hz for the full flight, run
`APSIDES_THERMAL_DIRECT=1 make experiment-thermal`.

Start the inward orbit on the positive Z axis. Point the vehicle away
from the star. Use negative X for the tangential velocity. This keeps
the first rotation group in continuous sunlight. On the positive X
axis, Cinder crosses the stellar disc at the start of the test. The
eclipse check then divides the group into short intervals.

For a vehicle in orbit around a planet or moon, subtract its apoapsis
radius from the lower bound on the distance of the host from the star.
For an ellipse around the star, let r be the initial radius, e the
eccentricity, v the circular speed at r and u the tangential speed
divided by v. The periapsis radius is r u² / (1 + e). The maximum
radial speed is e v / u. Subtract this speed times the request duration
from r. Use the larger of this result and the periapsis radius. Decrease
the result by 0.01% for rounding. Use the inverse square of the distance
to calculate the upper bound on flux.

Use this flux bound for the event check. For the temperature step
limit, use the larger of the bound and twice the flux at Lyra. The
first test let the step increase in weak light. The peak error in
the continuous window test at Loom increased to 0.975 K.

Start the three-part vehicle at 210 K on the inward leg of a stellar
ellipse. Use a radius of 4.58 Gm, a periapsis of 3.60 Gm and an
apoapsis of 5.85 Gm. Set the skin limit to 355 K. Carry the core and
skin temperatures and the rounding residuals across each request.
Start with mode 22. The battery stops the second request at tick
295,999. All three flights change to detailed heating after three
requests. Nine more complete requests precede the request with the
first overheat.

The first event search used the time steps of mode 2. With a spin of
0.038 rad/s it selected a peak 248 s too early. With one turn per
coarse sample interval it selected a peak 99 s too early. Use the
steps of mode 4 for both the event search and replay. Check the
temperature one tick before the stop and at the stop.

The table gives results for the full 60 Hz reference. Times are in
ticks from the start of the final request. A negative error indicates
an early stop.

| Rotation | Error at change (K) | Predicted tick | Reference tick | Error (s) |
| --- | ---: | ---: | ---: | ---: |
| Fixed | 0.00006 | 531147 | 531157 | −0.167 |
| 0.038 rad/s | 3.00681 | 107966 | 107975 | −0.150 |
| One turn per sample | 7.06299 | 282747 | 282742 | +0.083 |

All three flights selected the motor skin. The long interval of
detailed heating gave the temperatures time to converge. These tests
do not establish the same timing accuracy for a heat source that
starts immediately after the change.

With eight workers, the mean time per request for the ten detailed
searches was 0.98 ms with fixed orientation, 1.67 ms at 0.038 rad/s
and 4.40 ms with one turn per sample. These times include the light
keys and the bound check for one vehicle. They exclude the reference,
flight advancement and replay. In this test, a request without
an event required a second calculation for the final temperature.

### Orbits around Flint

Use a circular orbit of radius 450 km and a spin of 0.038 rad/s.
Run for one hour at each end of Flint's orbit. At apoapsis the flux
bound was 3.400 times the flux at Lyra. The maximum thermal step
was 66.58 s. The peak temperature was 331.81 K. Both calculations
completed the hour without a thermal stop. At periapsis the bound
was 9.057 and the maximum step was 42.05 s. The tank skin reached
the limit at tick 25,351. The 60 Hz reference gave tick 25,352.

### Reuse of completed searches

Keep the final temperature, peak and rounding residual of each node
in the output array when a search finishes without a thermal stop.
Use these values only if flight completes the full request. Clear the
mark for each vehicle at the start of the next request. The arrays
for 100 vehicles increased from 183,648 to 184,448 bytes.

If flight stops early, start again with the original temperatures,
residuals, orbits, rotation data and light keys. Keep the original
sampling intervals. Apply only the part of the last temperature
change that precedes the stop. Discard the mark for the full result
when the shorter calculation overwrites it.

The [comparison](../../experiments/thermal/reuse.crs) used the first
detailed request and the first overheat on each inward flight. Start
both methods from the same state. Alternate their order and discard
the first two pairs. Measure 20 more pairs. Include light preparation,
the bound check, the search, event selection, recovery and transfer
of the temperatures and residuals to the next request. Exclude flight
advancement and the reference. Times are in ms with eight workers.

| Rotation | Ticks used | Replay median | Replay P95 | Reuse median | Reuse P95 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fixed | 1,000,000 | 1.030 | 1.048 | 0.627 | 0.636 |
| 0.038 rad/s | 1,000,000 | 2.863 | 3.146 | 1.649 | 1.890 |
| One turn per sample | 1,000,000 | 8.747 | 9.070 | 4.639 | 4.845 |
| Fixed | 531,147 | 0.652 | 0.659 | 0.651 | 0.656 |
| 0.038 rad/s | 107,966 | 0.494 | 0.500 | 0.495 | 0.499 |
| One turn per sample | 282,747 | 2.817 | 2.933 | 2.870 | 2.974 |

Reuse decreased the median time by 39% to 47% for full requests
with eight workers. With one worker, the decreases were 14%, 33%
and 43% in the same order. Only the fixed vehicle with eight workers
completed the full request within 1 ms. Both methods selected the
same skin and tick. All temperatures, peaks and residuals were equal.

Compare the values after flight advancement with a replay before
flight advancement. All readings matched in these three tests.

- At Flint, battery depletion stopped the vehicle at tick 72,000 of
  216,000. The full result would have given a skin error of 52.42 K.
- In the fleet of 100 vehicles, the motor on vehicle 37 stopped
  the coast at tick 1,885. The full result would have given a core
  error of 83.54 K on the active vehicle.
- On a full coast, vehicles 0 and 2 required detailed searches.
  The other 98 vehicles used average heating. Both warm cores cooled
  below the limit. All 100 vehicles used average heating on the next
  request.

### Rotation during a detailed search

Use the [rotation test](../../experiments/thermal/turns.crs) for the
detailed search and for replay. Keep the same light intervals and
rotation sample times as mode 4. For each group, calculate the mean
projected area of the ends and the side separately. Use the duration
of each sample as its weight. Advance the sine and cosine components
by a fixed rotation between samples. Use one temperature calculation
for the group. Use f32 for the rotation and temperature calculations.

Limit each group to 32 samples and one eighth of the thermal step
limit. End the group at a light boundary. In the first test, groups
of up to 64 samples and one quarter of the thermal step limit gave
a peak error of 0.601 K at Flint. The final error was only 0.018 K.

Before each group, take the highest temperature T of all skins and
cores. For each skin, calculate the rate of temperature increase
at T with the maximum projected area and the incident flux in this
light interval. Use the largest positive rate, or zero if all rates
are negative. Conduction cannot heat the hottest node. Radiation
increases as the temperature increases. Add the rate times the group
duration to T. This estimate applies to the constant flux model in
the interval. The 0.25 K margin is an experimental tolerance.

If the estimate is within 0.25 K of the limit or above it, use the
short steps of mode 4 for the rest of the light interval. Also use
short steps for the last group if an external stop cuts it short.
Keep the original sample times for the partial step.

Use the same initial vehicle for both flights. Carry each method's
temperatures and residuals into its next request. Use the paired
timing procedure above on each detailed request. Both methods reuse
completed searches. Use the full 60 Hz reference with eight workers.

The table gives times in ms. The first two columns of times give the
median of the nine request medians for complete coasts of one million
ticks. The last three columns show the grouped method on the ninth
complete request and the subsequent request with the first overheat.

| Rotation | Short steps | Grouped | Ninth median | Ninth P95 | Overheat median |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fixed | 0.628 | 0.628 | 0.628 | 0.632 | 0.653 |
| 0.038 rad/s | 1.553 | 0.835 | 1.284 | 1.392 | 0.495 |
| One turn per sample | 4.498 | 1.048 | 3.159 | 3.393 | 2.820 |

At one turn per sample, the first eight complete requests each used
2,083 temperature steps instead of 53,125. The ninth used 30,333.
The overheat search used all 15,096 short steps. With one worker the
median for the nine complete requests decreased from 5.410 ms to
2.044 ms. Halving the rotation sample count in long groups gave
little further improvement. Keep the original sample times.

The largest differences from short steps across the complete inward
requests were 0.05423 K at the end and 0.06128 K at a peak. The table
compares the first overheat with the continuous 60 Hz reference.

| Rotation | Grouped tick | Flight tick | Error (s) |
| --- | ---: | ---: | ---: |
| Fixed | 531147 | 531157 | −0.167 |
| 0.038 rad/s | 107966 | 107975 | −0.150 |
| One turn per sample | 282746 | 282742 | +0.067 |

All three searches selected the motor skin. At Flint the tank skin
reached the limit at tick 25,350, two ticks early. The battery cutoff
test gave a maximum peak difference of 0.00504 K from short steps.
Set the limit 0.005 K below and above the 60 Hz peak in separate
tests. The first detailed inward request, the orbit at Flint's
apoapsis and the precessing vehicle at Lyra each gave a stop only
at the lower limit.

Keep this method in the experiment. The ninth request exceeds the
1 ms budget for both rotating vehicles. The estimate permits the
maximum projected area for the entire group. Test a tighter estimate
that uses the absorbed energy up to each rotation sample. Check the
first hot skin and its time again before changing the game.

### Energy during a short group

The [energy test](../../experiments/thermal/energy.crs) keeps the
maximum area check for each group. Limit each group to 1/64 of the
thermal step limit from the start of the interval. Use a whole number
of rotation samples for this limit. If fewer than two samples fit, use
short steps. The original measurements below used this shorter group
only when the area check required short steps.

Let G be the skin limit minus 0.25 K. Use short steps if any core
or skin is at or above G. Otherwise, check each skin separately.
For a skin at temperature T with heat capacity C, the energy to
reach G is C (G − T). Use the following procedure.

1. Calculate the radiation loss at T. Subtract the maximum heat
   flow from the core at G to the skin at T. Call the result Q.
2. If the maximum projected area gives too little net energy to
   reach G, continue to the next skin.
3. Start with zero energy. At each rotation sample, add the incident
   power minus Q, multiplied by the sample duration. If the sum
   becomes negative, set it to zero. If the sum reaches C (G − T)
   at any sample, use short steps for the rest of the light interval.

Above T, radiation increases and the maximum heat flow from the
core decreases. Below T, the zero floor cancels any credit for
cooling. This check applies until the first node reaches G. The
cores have no heat source in this test. They can receive heat only
from other nodes. All energy comparisons use f32.

The check cannot correct errors from earlier groups. With the
original group length the predicted peak at Flint was 0.03037 K
too low. Increasing the margin to 1 K still gave a 0.03091 K error.
A duration limit of 1/16 of the thermal step limit gave a 0.02518 K
error. At 1/32, the test at Flint passed but the precessing vehicle
at Lyra missed the lower threshold by predicting a peak 0.01686 K
too low. Keep the tests at 0.005 K on each side of the reference
peak for all changes to the group length.

Compare four calculations from the same initial conditions. Carry
each set of temperatures and residuals independently.

- Use short steps for the temperature reference during detailed
  heating. Use the continuous 60 Hz simulation for the event times.
- Use the original groups and maximum area check for the timing
  control.
- Use smaller groups with the maximum incident power for each skin.
- Use smaller groups with the energy sum if maximum incident power
  could cause a crossing.

The [inward tests](../../experiments/thermal/inward.crs) time the
control and the energy sum on all ten detailed requests. If the
two methods with smaller groups use different step counts, also
time these methods together. Each pair uses the same procedure as
the reuse test.

The table gives median times in ms with eight workers. The first
two columns of times give the median of the nine complete request
medians. The next two columns give the time for the last complete
request. The final two columns include recovery at the first
overheat.

| Rotation | Control | Energy | Last control | Last energy | Stop control | Stop energy |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fixed | 0.629 | 0.629 | 0.629 | 0.630 | 0.659 | 0.658 |
| 0.038 rad/s | 0.800 | 0.801 | 1.283 | 1.283 | 0.497 | 0.497 |
| One turn per sample | 0.949 | 0.947 | 3.128 | 1.885 | 2.793 | 2.329 |

Only the fastest rotation gave fewer steps. On the last complete
request both methods with smaller groups reduced the step count
from 30,333 to 8,847. On the overheat request, the control used
15,096 steps. The maximum power test for each skin used 11,092.
The energy sum used 10,224. In a separate paired measurement of
these last two methods, the median decreased from 2.371 to 2.315 ms.
With one worker, the corresponding times were 3.146 and 3.062 ms.

The event times and first hot skins matched the original grouped
method for all three inward flights. The maximum time error was
0.167 s against continuous 60 Hz flight. The tests at Flint and Lyra
distinguished the limits 0.005 K above and below each measured peak.
For the fast precession test at Lyra, the vehicle needed 13 additional
flight ticks to reach free rotation after startup. The forecast
selected the tank skin at tick 230,191. Flight gave tick 230,190.

Keep the smaller groups in the experiment. Most of the saving came
from the change in group duration. The energy sum saved only 0.056 ms
in the paired test at the stop. Two complete requests still exceed
1 ms. The stop also requires a second calculation from the start
of the request. Test the cost of retaining all node readings at the
first crossing. Check for an earlier stop on another vehicle before
using those readings.

### Reuse at the first overheat

Mode 23 uses the light samples and temperature steps of mode 4.
Before a step changes the node temperatures, check all skins for a
crossing. Use the same f32 rounding residual and interpolation as for
replay. Select the earliest tick. If two skins reach the limit on the
same tick, select the skin with the lower index. Advance all nodes
through the same fraction of the step. End the search at that tick.

Keep the temperature, peak and residual for each node. Mark each
vehicle with the tick of its readings. Use the readings only when
the flight scheduler selects that tick. For a different tick, use
the original state and light keys to repeat the calculation. Clear
the mark when replay replaces the readings. The arrays for 100
vehicles still used 184,448 bytes.

Select the group size before the check for a flight cutoff. The old
check could reject a group of 32 rotation samples before the thermal
test reduced its size. In the [cutoff test](../../experiments/thermal/reuse.crs),
four samples fit in the smaller group. Replay at the end of the group
took one temperature step. Replay one tick earlier took four short steps.

Compare mode 23 with the control that keeps only complete requests.
Use the paired timing procedure from the completed search test for
all ten detailed requests on each inward flight. The table gives
times in ms with eight workers. The first two columns of times give
the median of the nine complete request medians. The other columns
give the times for the request with the first overheat.

| Rotation | Full control | Full mode 23 | Stop control | Stop mode 23 | Stop P95 control | Stop P95 mode 23 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fixed | 0.631 | 0.634 | 0.656 | 0.436 | 0.661 | 0.440 |
| 0.038 rad/s | 0.802 | 0.807 | 0.508 | 0.365 | 0.511 | 0.371 |
| One turn per sample | 0.950 | 0.953 | 2.262 | 1.313 | 2.548 | 1.556 |

The fastest rotation gave a 42% decrease in the median time at the
stop. With one worker, the median decreased from 3.157 to 2.299 ms.
With eight workers, the largest increase for a complete request was
4.5%. All 30 requests gave the same readings, event ticks and skin
indices as the control. Against continuous 60 Hz flight the largest
time error was still 10 ticks (0.167 s).

The following tests also gave the same readings as forced replay.

- At Flint, the battery ran out at tick 12,000. The tank skin would
  have reached the limit at tick 25,350. Use of the later readings
  would have given a 68.82 K error on the capsule skin.
- In the fleet of 100 vehicles, the motor on vehicle 37 reached the
  limit at tick 1,885. The active motor would have reached it at
  tick 2,966. Use of the later readings would have given a 17.13 K
  error on the active motor skin.
- Two skins reached the limit in one temperature step. The tank
  skin reached the limit first. When both skins reached the limit
  on tick 1, the search selected the capsule skin.

Keep mode 23 in the experiment. Three of the 30 request medians
exceeded 1 ms with eight workers. The last complete request took
1.353 ms at 0.038 rad/s and 1.795 ms at the fastest rotation.
The first overheat also exceeded 1 ms at the fastest rotation.
Measure the cost of the short steps near the temperature limit
separately from the cost of light and rotation samples.

### Cost of the last two requests

Run `APSIDES_THERMAL_DIRECT=1 make experiment-thermal` for the
continuous 60 Hz reference. The [profile](../../experiments/thermal/inward_profile.crs)
uses the ninth and tenth detailed requests on both rotating flights.
The ninth request ends after one million ticks. The tenth request
ends at the first overheat. Both requests start with a forecast
interval of one million ticks.

Record the accepted light intervals, the duration of each temperature
step and the absorbed power of each skin. Use the same initial orbit,
temperatures and rounding residuals for each calculation. Time four
calculations in turn. Change the starting calculation on each pass.

1. Search with the light keys available.
2. Use the recorded light intervals. Select groups again.
3. Use the recorded step times. Calculate the projected areas again.
4. Use the recorded power for each step. Calculate all temperatures.

After these four serial calculations, time two complete requests in
succession. Measure light key preparation inside each request. Discard
the first two passes and keep 20. Check the first hot skin, event tick,
temperature, peak and residual of every replay against the original
search. All checks gave equal results.

The table gives median times in ms with eight workers. The two columns
for keys give the time included in the applicable request.

| Rotation | End | First request | First keys | Repeat | Repeat keys | Repeat P95 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 0.038 rad/s | Full | 1.679 | 0.566 | 1.358 | 0.253 | 1.629 |
| 0.038 rad/s | Overheat | 0.372 | 0.221 | 0.365 | 0.214 | 0.374 |
| One turn per sample | Full | 2.017 | 0.502 | 1.769 | 0.259 | 2.014 |
| One turn per sample | Overheat | 1.545 | 0.502 | 1.294 | 0.251 | 1.313 |

For the three slow requests, key preparation took 0.243 to 0.313 ms
longer after serial work. In a separate run the increase was 0.093
to 0.320 ms. In both runs the difference in total time was within
0.008 ms of the difference in key preparation time. With one worker,
the medians for key preparation were 1.424 to 1.476 ms in the final
run. These measurements include task execution and waits. Measure
worker activity separately to find the cause of the delay.

The next table gives the median search time in ms with the keys
available. Subtract the median of each successive replay from the
previous median to estimate the cost of each operation. The light
column includes orbit evaluation and eclipse checks. The temperature
column includes the cost of reading the recorded power. Changes in
loop and memory access costs affect these estimates.

| Rotation | End | Search | Light | Group selection | Projection | Temperature |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 0.038 rad/s | Full | 1.014 | 0.330 | 0.024 | 0.129 | 0.531 |
| 0.038 rad/s | Overheat | 0.150 | 0.036 | 0.006 | 0.020 | 0.088 |
| One turn per sample | Full | 1.454 | 0.274 | 0.195 | 0.469 | 0.516 |
| One turn per sample | Overheat | 0.989 | 0.074 | 0.071 | 0.208 | 0.636 |

At 0.038 rad/s the rotation sample interval was 78 ticks. No complete
sample fit in the reduced group. When the initial temperature check
rejected a group, all remaining samples in that light interval used
short steps. The full request used 7,936 short steps out of 8,737.
The overheat request used 1,406 short steps.

At the faster rotation the sample interval was 19 ticks. Three samples
fit in a reduced group. The full request used 7,566 reduced groups
out of 8,847 steps and no short steps. The overheat request used 7,770
short steps and 2,313 reduced groups out of 10,149 steps.

Compare all six nodes with continuous 60 Hz flight at the same end
tick, including a stop before or after the reference crossing.
The largest end error was 0.00247 K. The largest peak error was
0.00494 K. Both searches selected the motor skin. The slower rotation
gave a stop nine ticks early. The faster rotation gave a stop four
ticks late.

Keep the temperature and event rules for the next test. Even with
all light keys available, both full searches exceeded 1 ms. Test
reuse of the rotation coefficients within each light interval.
Measure the full request and the first overheat separately. Require
the same step times, node readings and first hot skin.
