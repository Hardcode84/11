<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal connections during time warp

Run `make experiment-islands WORKERS=8`. The [experiment](../experiments/islands/fleet.crs)
uses the flight scheduler and a separate thermal model. The game still uses
[independent part cooling](flight-heat.md).

## Test conditions

Use 100 vehicles and request 1,000,000 ticks (4 h 37 min 47 s) at a time.
Keep the extra P95 time below 1 ms. Compare with a midpoint integration at
60 Hz. Keep the error below 0.25 K at each accepted step and at the peak
of the selected reservoir. Detect each first crossing within one second.
Repeat the request with its end at the predicted crossing.

The [model](../experiments/islands/model.crs) uses one temperature for
each group of cores with perfect thermal contact. Add the heat capacities
and divide the total stored energy by that sum. Each part keeps one skin
temperature for this coast test. The heat flow through a finite connection
is the conductance times the temperature difference. Limit the magnitude
to the specified maximum in either direction. A zero conductance prevents
heat flow. All thermal calculations use f32.

The [implicit solver](../experiments/islands/implicit.crs) uses three
Runge–Kutta stages with the same diagonal coefficient. Each step needs
one factorization of the tree and three solves. A saturated connection
supplies a constant heat flow. If a stage detects a change in saturation,
reduce the step to at most eight seconds and use the explicit four-stage
solver across the change. Ignore relative motion below 0.0001 K for the
stage test. The trial fixtures have space for 32 temperatures each.

For constant sources and passive losses, the largest positive rate of
temperature increase cannot grow. Each connection moves heat down the
temperature gradient. Its rate of change is proportional to the difference
between the two temperature rates, or zero at saturation. Use the maximum
positive rate and the smallest margin to screen the full interval.
Reduce the step near a limit, even if the temperature rises slowly.
Without this refinement the crossing at 385.5 K was 1,239 ticks early.

## Constant load baseline

The initial test used Linux with a Threadripper PRO 7995WX and eight workers. Discard
the first two requests. Use the next 40 for the median and P95.
Each timed thermal run starts with the same set of initial conditions.
The initial hull temperature varies by up to 9.9 K across the fleet.
The times include task dispatch. This baseline used only the stage test
for a change in saturation. The thermal model is ready before timing
starts.

| Work for 100 vehicles | Median (µs) | P95 (µs) |
| --- | ---: | ---: |
| Flight scheduler alone | 224 | 232 |
| Flight scheduler with four 400 W mounts per vehicle | 622 | 663 |
| Thermal calculation alone, one generator, explicit | 889 | 946 |
| One generator, implicit | 162 | 178 |
| Four generators, unlimited transfer | 237 | 259 |
| Four generators, 400 W each | 329 | 360 |
| Four generators, 200, 300, 400 and 450 W | 586 | 639 |
| Restart at the transfer limit | 298 | 324 |
| All vehicles approach the 385.5 K limit | 315 | 356 |
| Engine cutoff, 12 tanks | 312 | 331 |

The scheduler used the same 100 circular orbits in both runs. In each
run, battery depletion split one of the 42 requests. All other requests
advanced one million ticks in one batch. In a separate test, a background
vehicle reached its limit at tick 8,383. The scheduler stopped the fleet
and the experiment calculated the shortened interval again in 728 µs
total.

The [60 Hz replay](../experiments/islands/replay.crs) gave a maximum
sample error of 0.014442 K and a maximum peak error of 0.005226 K.
The largest timing error was four ticks early. The cutoff tests detected
all limits 0.005 K below the reference peaks. They rejected all limits
0.005 K above the peaks. A separate closed pair transferred 180 kJ in
60 s at the 3 kW limit. Both reservoirs reached the temperature given by
conservation of energy. The disconnected reservoir stayed cold.

## Cooling choices

Use a 230 kg probe and 15 kg generators. Each radioisotope thermoelectric
generator (RTG) supplies 500 W of heat to its core. Its mount conducts
5 W/K. With stock cooling, a single RTG reached only 298.46 K.
For the remaining trials, reduce each RTG loss to 0.25 W/K and remove
direct cooling from its skin. Give the radiator a conductance of 20 W/K
to the environment. The following temperatures apply after one request.

| Four RTGs | Hull (K) | RTG (K) |
| --- | ---: | ---: |
| Stock hull | 292.46 | 387.43 |
| Stock hull with radiator | 292.40 | 387.37 |
| Stock hull with 400 W mounts | 292.07 | 435.80 |
| Insulated hull with 4 W/K total loss | 390.98 | 466.39 |
| Insulated hull with radiator | 348.37 | 435.09 |

The stock hull loses more than 720 W/K through the core alone. A small
radiator has little effect. Give each part a separate passive heat loss
and heat capacity to make radiator selection useful. A transfer limit
can protect the hull and also overheat the source. Use it when the
connection has a specified power rating.

A 90 s flight burn heated the engine core to 503.49 K. The experiment
started at cutoff with these flight temperatures. The engine connection
conducted 1,000 W/K. The combined tank and pod core reached 297.96 K.
A 100 kW limit reduced that peak to 296.82 K. With 12 tanks and no
transfer limit, the peak was 291.35 K. All three cores returned to 290 K
before the end of the request.

## Brief changes in heat flow

The [entry test](../experiments/islands/pulse.crs) starts a flight at
25 km with a downward speed of 2,800 m/s. Apply the power from the stock
shield to a single skin for five seconds at 60 Hz. The input reached
9.451 MW before any loss of coating. The skin temperature increased by
257.79 K. Remove the input and calculate 240 s of cooling. Throughout
the test, a 1,000 W/K mount connects the core to a receiver. It has
a heat capacity of 50 kJ/K and no other heat source or loss. Its change
in stored energy gives the net heat transfer.

The peak transfer without a limit was 44,087 W. Set the limit to
`peak × (1 − i² × 10⁻⁶)` for each integer from 1 to 128. Also test a
limit 0.01% above the peak. With the stage test alone, 56 runs missed a
period of saturation. The longest of these periods was 4.75 s. The
largest error in stored energy was 772 J.

Use the range of temperature rates, including zero, to bound the change
in temperature difference across each mount. For short steps, also use
the initial relative rate and a bound on its rate of change. Multiply
the rate range by the sum of the two ratios of total conductance to heat
capacity to get this second bound. Use the smaller of the two estimates
of the change in temperature difference.

If the mount can reach the limit, estimate the excess energy from the
conductance, the possible excursion past the limit and the step duration.
Halve the step until this energy can change the smaller reservoir by at
most 0.00005 K or the step is one tick. For rapid changes, limit the step
to 1/16 of the explicit stride. Use the explicit solver for short steps.
The energy check applies to one step. The replay measures the accumulated
error.

The revised solver sampled all 128 periods of saturation while the
reference mount was also at its limit. The shortest period lasted five
ticks. The control above the peak stayed below its limit. At the end of
each accepted step, the largest errors were 418.1 J in the receiver and
0.008362 K across all temperatures. The test rejects errors of 500 J
or 0.01 K. This test measures heat transfer. A short change in mount
saturation alone need not stop time warp.

## Planetary shadows

The [eclipse test](../experiments/islands/light.crs) uses the flight
orbit, shadow and stellar heating functions. Give all reservoirs the
same stellar temperature rise. This rise cancels in the temperature
difference across each mount. Calculate passive losses relative to
the common temperature. A change in sunlight then affects the warning
time without a change in the internal heat flow.

Sample sunlight in intervals of 32 s. Reduce the interval to 4 s when
the shadow test requests more samples. Within one interval the stellar
temperature moves toward a constant target. Use the highest endpoint
temperature across the proposed step, including both ends of a partial
interval. Add the upper bound on the internal temperature rise. Halve
the step if a reservoir can reach its limit.

At a radius of 450 km around Flint, the probe spent 3,871.75 s in full
shadow. The solver used 704 light intervals for the full request. The
largest error in stellar temperature at any tick was 0.05847 K.
With four generators and 400 W mounts, the 60 Hz replay reached a peak
of 595.295 K. The 555 K warning occurred at tick 532,754. The forecast
used 71 network steps and gave the warning four ticks early.

Test each integer limit from 500 K through 596 K. The forecast detected
all 96 crossings and rejected the limit above the peak. The largest
time error was 20 ticks at 580 K. Each shortened request gave the same
crossing tick as its full forecast. This test keeps the original light
intervals. A new midpoint sample for a shorter last interval can change
the target. Retain the interval and evaluate its temperature at the
requested tick.

## Cost with the revised solver

Use the same machine, fleet size, worker count and timing method as
the baseline. For the eclipse test, use 100 circular orbits with radii
from 450 to 549 km. Time the game function `prepareSystems` separately.
It includes power and stellar heat and uses the flight parts. Each
thermal trial uses the light intervals for its own orbit. Prepare
these intervals before timing the extra thermal work.

| Work for 100 vehicles | Median (µs) | P95 (µs) |
| --- | ---: | ---: |
| Flight scheduler alone, baseline orbits | 244 | 270 |
| Same scheduler with four 400 W mounts per vehicle | 620 | 646 |
| Thermal calculation alone, four different mount limits | 642 | 696 |
| Thermal calculation alone, hot shield, limit at 99.9% of peak | 310 | 338 |
| Flight power and stellar heat forecast at Flint | 9,584 | 9,810 |
| Internal heat and 555 K warning search at Flint | 327 | 347 |
| Internal heat at Flint, full request, 76 steps on the first orbit | 357 | 436 |

## Decision

Keep finite conductance and an optional power limit for each connection.
Merge cores in perfect thermal contact. Keep a separate passive loss
for each part. The extra thermal work met the 1 ms P95 target in these
tests. At Flint, the cost of the flight sunlight calculation is much
higher. Use its samples once per forecast. A second full scan of the
same orbits would put the combined median above the 16.67 ms frame
budget.

The experiment uses fixed trees, a single skin per part and constant
generator heat. It excludes electrical output, ablation and changes to
the connection graph. Before use in flight, check energy conservation
when a hot vehicle splits or docks. A closed loop of finite connections
requires a graph solver or a rule that isolates a mount.
