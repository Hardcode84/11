<!-- SPDX-License-Identifier: Apache-2.0 -->

# Ship collision performance

The first priority is to use relative motion for the ship and part bounds.
Two parallel stacks with 1,000 parts each took 20.09 ms per tick at a separation of 5 m.
They made 480,822 part distance checks. No pair required a contact calculation.
At 60 frames per second, the full frame has 16.67 ms.

## Repeat the measurements

Run `make audit-traffic WORKERS=8` and `make audit-mission WORKERS=8`.
The [traffic benchmark](../benchmarks/traffic.crs) uses the flight scheduler without drawing, input or sound.
The [mission benchmark](../benchmarks/mission/coast.crs) also measures long coast intervals.

The baseline was `ed6f6c4` with Crust `31a7afd` on Linux.
The CPU was a Threadripper PRO 7995WX. The eight workers used cores 48 through 55 on one L3 cache.
The comparison with 16 workers used cores 48 through 63. Use `taskset -c` to select equivalent cores.

Each traffic case has one initial run and 41 timed samples.
For a formation, advance one tick per sample. For a crossing, start each sample with a new pair of launches.
Measure the first pair search separately on a fixed state. Divide the sample time by the number of searches in that sample.
The two medians can differ slightly in either direction. A full tick can include several searches, impacts and structural changes.
Use the timing values for comparison only. The benchmark checks the collision results separately.

## Two ships

All times in this table are in microseconds. The two ships in each row have the same design.
The crossing starts after a warp of 182 ticks. The closing speed at impact was 4,170.3 m/s.

| Case | Parts per ship | Median search | Median tick | P95 tick |
| --- | ---: | ---: | ---: | ---: |
| Opposite orbits, 15 m offset | 3 | 0.75 | 12 | 18 |
| Opposite orbits, impact | 3 | 35.34 | 346 | 381 |
| Stock rocket, 10 m apart | 15 | 11.72 | 13 | 14 |
| Test stack, 5 m apart | 50 | 111 | 112 | 118 |
| Test stack, 5 m apart | 250 | 2,666 | 2,615 | 2,631 |
| Test stack, 5 m apart | 1,000 | 20,386 | 20,086 | 20,272 |
| Test stack, 1 km apart | 1,000 | 0.03 | 37 | 38 |
| Test stack, 2.001 m apart | 250 | 3,120 | 3,085 | 3,098 |

The [test stack](../benchmarks/stack.crs) has many short cylinders, each 0.125 m long and 2 m in diameter.
This geometry puts many parts in a short section of the flight path.
Use the stock row to estimate the cost for two ordinary rockets.

## Fleets

Each launch has a capsule, a tank and an engine. The first orbit has a radius of 690 km.
One column has equal spacing along Z. The ten-column grid has equal spacing along X and Z.
Each ship starts with a tangential velocity along Y. All ships remain intact.

| Ships | Pairs | 1 km column, median ms | 5 m column, median ms | 5 m grid, median ms | 5 m grid, P95 ms |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 25 | 300 | 0.025 | 0.253 | — | — |
| 50 | 1,225 | 0.065 | 0.640 | — | — |
| 100 | 4,950 | 0.216 | 1.480 | 4.758 | 5.091 |
| 200 | 19,900 | 0.777 | 3.413 | 17.959 | 18.110 |

For a physical tick, [findTraffic](../src/native/mission.crs) visits every pair of launches in sequence.
[nearFlights](../src/sim/traffic.crs) checks pairs of rigid bodies until one pair can meet.
One such pair starts a part search for both launches. This can include many other fragments.
In a separate count of the first tick with 200 launches, the 1 km column admitted zero pairs.
The 5 m column admitted 2,880 pairs. The 5 m grid admitted 18,604 pairs.
In the grid, the pair loop took more than 99% of the tick in a separate timing run.

For a coast of more than one tick, [trafficSpan](../src/game/scheduler.crs) checks launch pairs until the limit falls to one tick or the list ends.
The [orbit checks](../src/sim/traffic.crs) can reject pairs before a detailed trajectory search.
For 200 ships, the median time per 96,000-tick batch was 0.75 ms for separate radii and 0.92 ms for one shared circle.
These are medians of 11 batches. The cost of this check depends on the number of pairs and their orbits.

## Cause and experiment

At this orbit each ship travels approximately 35 m in one tick.
The body bound includes this distance for each ship.
[contactShapes](../src/native/encounters.crs) also adds half the travel distance to each part radius.
These bounds include the common velocity even when the ships have almost zero relative velocity.

The sweep sorts both sets of parts along the axis with the largest combined spread.
For each overlapping interval, [closeParts](../src/sim/sweep.crs) calculates the relative path of the part centres.
Only the remaining pairs enter contact tasks, in groups of up to 64.
The 24-probe refinement budget applies to one pair. It gives no upper limit on the number of candidate pairs per tick.

A separate build counted calls to `closeParts` and the pairs added to the contact batch.
At 5 m, the 250-part case tested all 62,500 pairs and sent zero to contact tasks.
At 2.001 m, the same case tested all pairs and sent 752.
At 5 m, the 1,000-part case sent zero. Extra workers cannot divide that serial search.

Two local experiments changed only the rejection tests. The game retains the baseline code.

1. For separate launches in one frame, use the velocity of the first body as a common reference.
   In the part radius, replace the speed with the magnitude of the velocity relative to this reference.
   Keep the same midpoint coordinates for comparison. The common translation cancels.
2. Add a body check for two free orbits in one frame.
   Extrapolate both centres to the interval end from their respective offsets.
   Use both hull radii, the contact margin, the relative speed times the interval duration and both gravity allowances.
   Each gravity allowance is the acceleration bound times the square of the remaining duration.
   Reject the pair if the final linear separation exceeds the sum.

Median full tick times in milliseconds follow. Both experiments used eight workers.

| Case | Baseline, 8 workers | Baseline, 16 workers | Part change | Both changes |
| --- | ---: | ---: | ---: | ---: |
| Opposite orbits, impact | 0.346 | 0.225 | 0.333 | 0.326 |
| Stock pair | 0.013 | 0.014 | 0.008 | 0.007 |
| 1,000 parts each, 5 m apart | 20.086 | 19.280 | 0.381 | 0.376 |
| 250 parts each, 2.001 m apart | 3.085 | 3.192 | 0.256 | 0.260 |
| 200 ships, 5 m grid | 17.959 | 17.957 | 14.829 | 1.074 |

The part change gave the largest reduction for long stacks.
The body check prevented most of the repeated part searches in a dense fleet.
Both versions passed the traffic benchmark.
The combined version and the baseline also passed ten flight checks.
These included a fast crossing, a miss, atmospheric entry, parked craft, a rover impact and debris.

Before integration, compare the earliest contact with a search of all part pairs.
Include rotating ships, different start times within a tick, docked craft, ground support and changes of frame.
Check the part IDs, contact time, impulse and resulting motion.
Keep the same contact order for equal times.
The experiments leave the quadratic loop over launch pairs in place.
Measure this loop again after the change before adding a fleet index.

## Breakup during a crossing

A second cost occurs when an impact changes the remainder of a tick.
[missionMotion](../src/native/mission.crs) repeats fleet preparation and the search between launches.
The [debris queue](../src/native/debris_host.crs) can reuse local results within a launch.

A separate run used the [fragment scenario](../experiments/aero/fragments.crs) with the production pressure model.
Break every joint at 1 km altitude. Start the other ship 5 km away for the control run.
For the crossing, start it 4 m from the capsule with a relative X velocity of −220 m/s.
Sum the times for each phase within the first tick. Take the median of seven fresh runs.
The tick also includes motion, impact response and instrumentation.

| Fragments | Second launch | Search passes | Fleet preparation ms | Local search ms | Search between launches ms | Full tick ms |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Distant | 2 | 1.35 | 0.29 | 0.005 | 1.75 |
| 100 | Crossing | 19 | 5.35 | 0.27 | 2.22 | 8.12 |
| 1,000 | Distant | 2 | 5.76 | 1.92 | 0.043 | 9.39 |
| 1,000 | Crossing | 19 | 9.67 | 1.99 | 4.39 | 17.92 |

The crossing ship recorded 16 impacts. The two changes to the bounds gave a median of 17.71 ms for the 1,000-fragment crossing.
For this case, measure which loads and candidate lists can remain valid after each strike.
Preserve the order of impacts, the impulse on each body and the motion of each fragment.
