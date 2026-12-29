<!-- SPDX-License-Identifier: Apache-2.0 -->

# Uniform stellar heating experiment

Run `make experiment-star-heat`. To repeat with one worker, run
`./build/star-heat-bench --single-worker --test`. The [test flights](../experiments/star_heat/run.crs)
use the stock pod, tank and engine without solar panels. This experiment
leaves the [flight heat model](flight-heat.md) unchanged.

## Decision

Use a maximum interval of 32 s for the next flight test. Halve the interval
down to 4 s when the solar power calculation indicates a possible eclipse
contact. Keep the rounding remainder between ticks. Use the same light
samples for power and heat when both systems need them.

A fixed 128 s interval gave a maximum sampled error of 27.57 K at Flint.
The peak error alone was only 0.008 K. Refinement at eclipses reduced the
sampled error to 0.059 K. The 128 s interval still gave a failure 141 ticks
early on the inward stellar orbit. The 32 s interval met both test criteria
on all nine paths.

## Model

Let F be the square of the ratio of the reference orbital radius to the
distance from the star. The [power calculation](../src/game/sun.crs) uses
the semimajor axis of the home planet as the reference. Let V be the
visible fraction of the stellar disc after occlusion by planets and moons.
Ignore all vehicle geometry and orientation. For F at or below 4, skip the
shadow calculation for heat. This puts the cutoff at 3.2 Gm in the stock
system.

The [experiment](../experiments/star_heat/model.crs) uses one temperature
rise S in kelvin for the vehicle. For constant illumination over t seconds,
use the following update.

    target = 290 × ((1 + V × max(0, F − 4))^(1/4) − 1)
    S_next = S + (target − S) × (1 − exp(−t / 240))

Full shadow sets the target to zero. The accumulated heat then decays.
Both core and skin have the same passive cooling rate. An equal addition
to both temperatures leaves the difference between them unchanged.
Thus their exchange term cancels for the common contribution. Add S to
the independently cooled temperatures once. Avoid counting it again in
the initial part temperatures for the next interval.

The reference uses the flight orbit and transit queries and the same
light interpolation as the power system. It samples the middle of every
1/60 s tick. The thermal calculation uses `f32`. The time and state
queries retain the flight API types. For a crossing inside a step,
bisect the constant-input solution to find the first tick at the limit.

## Results

Compare temperatures at the middle and end of each accepted interval,
the maximum at interval boundaries and the final temperature. Require
errors of at most 0.25 K. Require the same warning and failure outcomes
within one second of the reference. The test records the first crossing
of each limit and continues the thermal calculation after failure.

| Path | Reference peak (K) | Maximum sampled error (K) | Failure time (s) | Failure error (ticks) | Samples | Mean time (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Lyra, 700 km radius | 290.000 | 0 | — | — | 0 | 0.10 |
| Flint at apoapsis, 450 km radius | 290.000 | 0 | — | — | 0 | 0.05 |
| Flint at periapsis, 450 km radius | 454.651 | 0.05859 | — | — | 931 | 469 |
| Vesper, 400 Mm circle | 1,150.748 | 0.00006 | 654.917 | 0 | 38 | 22 |
| Vesper, 460 Mm inward to 400 Mm | 1,156.524 | 0.00679 | 1,994.883 | −7 | 521 | 494 |
| Vesper, 441.6 Mm circle | 1,100.048 | 0.00006 | 2,337.300 | +5 | 113 | 59 |
| Vesper, 160 Mm inward to 100 Mm | 2,307.357 | 0.12466 | 174.533 | −2 | 113 | 133 |
| Pip, 200 km radius | 454.770 | 0.03887 | — | — | 298 | 147 |
| Inward across the cutoff from 3.23 Gm | 300.345 | 0.00040 | — | — | 521 | 1,091 |

The largest warning error was one tick. The Flint periapsis run included
3,871.73 s of full shadow and 383.20 s of partial shadow. The Pip run
included 1,197.75 s and 129.77 s respectively.

Times are means of 20 scans per path on one logical CPU of a Threadripper
PRO 7995WX. They include the comparison with the reference table. The
Flint periapsis, inward 460 Mm and cutoff runs each cover one million
ticks. Preparation of the shared light data took a further 1.34 to
1.36 ms for each of these runs with one worker and 0.38 to 0.51 ms
with eight logical CPUs available. The two runs gave identical printed
temperatures and event ticks. The distance test for the two cold paths
uses prepared light data. Zero samples still requires that preparation.

## Rounding near failure

The [constant exposure check](../experiments/star_heat/precision.crs)
holds the initial flux at 441.6 Mm for one hour. The equilibrium is
1,100.04776 K. The direct exponential solution reaches 1,100 K at
tick 140,232. Applying the game cooling step and then adding the heat
at 60 Hz finished 0.07666 K too cold and missed the failure. The simple
increment update lost 0.43921 K. Carrying the rounding remainder into
the next increment gave tick 140,237. The orbit test in the table
recalculates the flux as the vehicle moves.

These results cover the common contribution on an initially cold vehicle.
Before integration, test the first failure on a vehicle with a hot engine
and a cooler pod. Stop the coast at the earliest power or thermal event.
Check the part temperatures at that tick after a split request and reload.
