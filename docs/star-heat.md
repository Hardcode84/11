<!-- SPDX-License-Identifier: Apache-2.0 -->

# Uniform stellar heating tests

Run `make experiment-star-heat`. To repeat with one worker, run
`./build/star-heat-bench --single-worker --test`. The [test flights](../experiments/star_heat/run.crs)
use the stock pod, tank and engine without solar panels. Compare the
[flight heat model](flight-heat.md) with a reference at 60 Hz. The
[replay](../experiments/star_heat/replay.crs) uses the
[flight scheduler](../src/game/scheduler.crs) for the live checks.

## Decision

Use a maximum interval of 32 s for the coast tests. Halve the interval
down to 4 s when the solar power calculation indicates a possible eclipse
contact. Keep the rounding remainder between ticks. Use the same
positions of the star and planets for power and heat. Each system
selects its sample times.

A fixed 128 s interval gave a maximum sampled error of 27.56 K at Flint.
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

The [flight calculation](../src/game/stellar_heat.crs) uses one temperature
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

The [reference](../experiments/star_heat/model.crs) uses the flight
orbit and transit queries. It uses the same light interpolation as the
power system. It samples the middle of every 1/60 s tick.
The thermal calculation uses `f32`. The time and state queries retain
the flight API types. For a crossing inside a step,
bisect the constant-input solution to find the first tick at the limit.

## Results

Compare temperatures at the middle and end of each accepted interval,
the maximum at interval boundaries and the final temperature. Require
errors of at most 0.25 K. Require the same warning and failure outcomes
within one second of the reference. The table gives the results for
the separate interval scan. This scan continues after the first failure
to measure the error over the full path.

| Path | Reference peak (K) | Maximum sampled error (K) | Reference failure time (s) | Failure error (ticks) | Samples | Mean time (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Lyra, 700 km radius | 290.000 | 0 | — | — | 0 | 0.10 |
| Flint at apoapsis, 450 km radius | 290.000 | 0 | — | — | 0 | 0.05 |
| Flint at periapsis, 450 km radius | 454.651 | 0.05847 | — | — | 931 | 499 |
| Vesper, 400 Mm circle | 1,150.748 | 0.00006 | 654.917 | 0 | 38 | 22 |
| Vesper, 460 Mm inward to 400 Mm | 1,156.524 | 0.00680 | 1,994.900 | −7 | 521 | 520 |
| Vesper, 441.6 Mm circle | 1,100.048 | 0.00006 | 2,337.300 | +5 | 113 | 58 |
| Vesper, 160 Mm inward to 100 Mm | 2,307.357 | 0.12466 | 174.533 | −2 | 113 | 172 |
| Pip, 200 km radius | 454.770 | 0.03885 | — | — | 298 | 164 |
| Inward across the cutoff from 3.23 Gm | 300.345 | 0.00039 | — | — | 521 | 1,178 |

The largest warning error was one tick. The Flint periapsis run included
3,871.75 s of full shadow and 383.20 s of partial shadow. The Pip run
included 1,197.77 s and 129.77 s respectively.

Times are means of 20 scans per path on one logical CPU of a Threadripper
PRO 7995WX. They include the comparison with the reference table. The
Flint periapsis, inward 460 Mm and cutoff runs each cover one million
ticks. Preparation of the shared light data took a further 1.49 to
1.51 ms for each of these runs with one worker and 0.39 to 0.54 ms
with eight logical CPUs available. The two runs gave identical printed
temperatures and event ticks. The distance test for the two cold paths
uses prepared light data. The live scheduler can skip that preparation
for a fleet outside the heating zone if no vehicle has solar panels.

## Flight scheduler

The live replay stops at power and heat events. Each new request can
change the sample times. Compare temperatures at each return from the
scheduler before failure. The largest error was 0.02802 K. The largest
warning error was one tick. The first failure on the inward path from
460 Mm occurred 19 ticks late (0.317 s). On the inward path from 160 Mm,
the first failure was one tick late. All other failure ticks agreed.
The runs with one worker and with the worker pool gave the same results.

## Rounding near failure

The [constant exposure check](../experiments/star_heat/precision.crs)
holds the initial flux at 441.6 Mm for one hour. The equilibrium is
1,100.04776 K. The direct exponential solution reaches 1,100 K at
tick 140,232. Applying the game cooling step and then adding the heat
at 60 Hz finished 0.07666 K too cold and missed the failure. The simple
increment update lost 0.43921 K. Carrying the rounding remainder into
the next increment gave tick 140,237. The orbit test in the table
recalculates the flux as the vehicle moves.

## First failure after engine cutoff

The [replay](../experiments/star_heat/replay.crs) starts in a circular
orbit at 400 Mm from Vesper. Run the engine at full thrust for 30 s.
Apply stellar heat at each tick of the burn. At cutoff the engine core
is at 474.530 K and the pod is at 391.827 K. Measure time from cutoff
at 60 ticks per second.

The first calculation subtracted the common rise from each part at every
tick. Rounding moved the engine warning from tick 14,059 to tick 14,058
and the failure from tick 35,971 to tick 35,969. This changed the order
of events for a battery that ran out at tick 35,970.

The [cooling calculation](../src/sim/heat.crs) keeps
the initial skin and core temperatures for each part without the common
rise. Start a new cooling interval when airflow or propulsion adds
heat, or when the player loads a mission. Keep the same start time
when another vehicle requires single ticks. Add the common rise at
the end of the interval. Limit the request to the next power event.
If a part reaches a warning or failure limit, halve the trial interval
until the crossing is in a single tick.

| Event | Tick after cutoff | Time (s) |
| --- | ---: | ---: |
| Engine warning | 14,059 | 234.317 |
| Pod and tank warnings | 15,587 | 259.783 |
| Engine failure | 35,971 | 599.517 |

All nine runs gave these ticks with one worker and with eight logical
CPUs available. At failure the pod was at 1,093.668 K. The temperature
checks at the engine warning and failure agreed within 0.001 K.

* Request one tick at a time for the reference run. Then request 31 ticks
  at a time and repeat with requests of 60,000 ticks.
  Repeat with requests of 1,009 ticks and reload at the engine warning.
  In these four runs the battery runs out at tick 17,000.
* Set the battery to last 35,970, 35,971 and 35,972 ticks in three more
  runs. For the simultaneous events, reload at the engine warning and
  check that the log shows power loss first. Stop at the first part
  failure. In the last run the battery still has charge at that time.
* Add a second vehicle in orbit around the home planet. Set the first
  battery to last 35,970 ticks. Compare requests of one tick and 60,000
  ticks. Check that the engine separates one tick after power loss.

For one vehicle with a battery life of 17,000 ticks, the coast took
446 ms with requests of one tick and 0.58 ms with requests of 60,000
ticks on one worker. These times include scheduling, light samples and
engine separation. They exclude the burn and file operations.

The replay uses the mission file for the common rise and its rounding
remainder. It checks the release of the failed engine on the failure
tick. The [flight tests](../tests/game/stellar.crs) also check a reload
after all three parts fail.
