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

## Results

The Linux test used a Threadripper PRO 7995WX and eight workers. Discard
the first two requests. Use the next 40 for the median and P95.
Each timed thermal run starts with the same set of initial conditions.
The initial hull temperature varies by up to 9.9 K across the fleet.
The times include task dispatch. The thermal model is ready before timing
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

## Decision

The tree solver met the time and accuracy targets for these coasts.
Keep the finite conductance and optional power limit for the next trial.
The tests use constant inputs and fixed connections. They exclude
electrical generation, changes in sunlight, regional skin gradients and
docking loops. A closed loop requires a graph solve or an explicit rule
for thermal isolation. The stage samples can miss a cap change that
reverses between samples. Test brief reversals and changing external
loads against the flight replay before use in the game.
