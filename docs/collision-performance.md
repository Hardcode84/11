<!-- SPDX-License-Identifier: Apache-2.0 -->

# Ship collision performance

Two parallel stacks with 1,000 parts each took 39 µs per tick at a separation of 5 m.
The baseline took 20,086 µs and made 480,822 part distance checks.
No pair required a contact calculation.
The most expensive test was a crossing with 1,000 fragments and 16 impacts.
It took 15.27 ms for simulation alone. At 60 frames per second, the full frame has 16.67 ms.

## Physical tick time

All times in this table are in microseconds. Both builds used eight workers.

| Case | Baseline median | New median | New P95 |
| --- | ---: | ---: | ---: |
| Opposite orbits, 15 m offset | 12 | 13 | 18 |
| Opposite orbits, impact | 346 | 352 | 380 |
| Stock rockets, 10 m apart | 13 | 2 | 2 |
| 50 parts each, 5 m apart | 112 | 3 | 3 |
| 250 parts each, 5 m apart | 2,615 | 10 | 10 |
| 1,000 parts each, 5 m apart | 20,086 | 39 | 40 |
| 1,000 parts each, 1 km apart | 37 | 40 | 45 |
| 250 parts each, 2.001 m apart | 3,085 | 261 | 268 |
| 200 ships, 1 km column | 777 | 249 | 285 |
| 200 ships, 5 m column | 3,413 | 292 | 298 |
| 200 ships, 5 m grid | 17,959 | 365 | 371 |
| Eight independent pairs | — | 535 | 636 |
| Eight independent pairs and one more pair in collision | — | 694 | 740 |

The last two tests use stacks with 100 parts each.
The axes of the two stacks in each pair are 2.001 m apart. Adjacent pairs are 1 km apart.
The test advances the formation one tick before each timed tick.

A separate experiment used seven samples per case and eight workers in each build.
The median with the extra collision was 692 µs.
When each impact forced a new calculation for all launches, it was 1,184 µs.
When the island tasks ran in sequence with reuse enabled, it was 2,673 µs.
Without the extra collision, the three medians were 447, 486 and 2,243 µs.

## Collision search in a physical tick

1. Calculate a [swept bound](../src/sim/traffic.crs) for each body.
   Use the speed scale and start time of that body.
   Compare the relative path of the two centres with the sum of the hull radii, the contact margin and both acceleration allowances.
   For different reference frames, include the motion and rotation of each frame.
2. Connect launches that can collide, that share a support or that belong to one docked assembly.
   Each connected group forms an [island](../src/native/islands.crs).
   Use separate tasks for independent islands. A single island can use the workers for individual contacts.
3. For each candidate body pair, compare the two [bounding volume trees](../src/native/contact_tree.crs) in the axes of the first body.
   Include relative translation, acceleration and rotation during the interval.
   The tree stays in body coordinates when the vehicle moves.
   Refit the boxes after a change in flex or panel deployment. Rebuild the tree on demand after a change of part ownership.
4. Select the earliest event. For equal times, give local contacts priority, then use launch order and part indices.
   Advance independent groups to the event in parallel. Process terrain contacts in launch order to preserve the shared terrain budget.
5. After an impact, keep the contact predictions for flights that can continue on the same path.
   Check each changed flight against all other flights. A new contact can join two islands.
   A change of search deadline invalidates the saved pair predictions.

The first pass still checks every pair of launches. Storage for candidate pairs grows with the number of overlapping body bounds.
A dense collision can still require a quadratic number of pairs.
Local debris keeps its separate contact budget. The long coast and warp checks use the orbital forecast.

## Verification

The [crossing checks](../tests/game/crossings.crs) compare the first strike with an exhaustive search of all part pairs.
They check the time, both part indices, depth, contact normal and point.
The cases include spin, different start times, limited motion, flex, deployment, separation and two reference frames.
A separate test compares an isolated collision with three simultaneous collisions.
It checks the impact report and the motion after the strike.

A separate Linux replay compared all four breakup cases below against revision `8d86f0f` with eight workers.
The new build used 2, 8 and 16 workers.
Each run gave the same bits for final body positions, orientations, velocities and spin.
The impact count, part indices, time, speed and impulse in each launch report also matched.

## Repeat the measurements

Run `make audit-traffic WORKERS=8` and `make audit-mission WORKERS=8`.
The [traffic benchmark](../benchmarks/traffic.crs) uses the flight scheduler without drawing, input or sound.
The [mission benchmark](../benchmarks/mission/coast.crs) also measures long coast intervals.

The baseline was `ed6f6c4` with Crust `31a7afd` on Linux.
The CPU was a Threadripper PRO 7995WX. The eight workers used cores 48 through 55 on one L3 cache.
The comparison with 16 workers used cores 48 through 63. Use `taskset -c` to select equivalent cores.

Each traffic case has 41 timed samples.
For a formation, advance one tick per sample. For a crossing, start each sample with a new pair of launches.
For two ships, measure the part search separately on a fixed state. Divide the sample time by the number of searches in that sample.
The two medians can differ slightly in either direction. A full tick can include several searches, impacts and structural changes.
Use the timing values for comparison only. The benchmark checks the collision results separately.

## Baseline for two ships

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

## Baseline for fleets

Each launch has a capsule, a tank and an engine. The first orbit has a radius of 690 km.
One column has equal spacing along Z. The ten-column grid has equal spacing along X and Z.
Each ship starts with a tangential velocity along Y. All ships remain intact.

| Ships | Pairs | 1 km column, median ms | 5 m column, median ms | 5 m grid, median ms | 5 m grid, P95 ms |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 25 | 300 | 0.025 | 0.253 | — | — |
| 50 | 1,225 | 0.065 | 0.640 | — | — |
| 100 | 4,950 | 0.216 | 1.480 | 4.758 | 5.091 |
| 200 | 19,900 | 0.777 | 3.413 | 17.959 | 18.110 |

In the baseline, `findTraffic` checked each pair of launches in sequence.
The first pair of bodies that could meet started a part search for both launches.
The search could include many other fragments.
In a separate count of the first tick with 200 launches, the 1 km column admitted zero pairs.
The 5 m column admitted 2,880 pairs. The 5 m grid admitted 18,604 pairs.
In the grid, the pair loop took more than 99% of the tick in a separate timing run.

For a coast of more than one tick, [trafficSpan](../src/game/scheduler.crs) checks launch pairs until the limit falls to one tick or the list ends.
The [orbit checks](../src/sim/traffic.crs) can reject pairs before a detailed trajectory search.
For 200 ships, the median time per 96,000-tick batch was 0.75 ms for separate radii and 0.92 ms for one shared circle.
These are medians of 11 batches. The cost of this check depends on the number of pairs and their orbits.

## Baseline search cost and initial experiments

At this orbit each ship travels approximately 35 m in one tick.
The baseline body bound included this distance for each ship.
`contactShapes` also added half the travel distance to each part radius.
These bounds included the common velocity even when the ships have almost zero relative velocity.

The baseline sweep sorted both sets of parts along the axis with the largest combined spread.
For each overlapping interval, `closeParts` calculated the relative path of the part centres.
Only the remaining pairs entered contact tasks, in groups of up to 64.
The 24-probe refinement budget applies to one pair. It gives no upper limit on the number of candidate pairs per tick.

A separate build counted calls to `closeParts` and the pairs added to the contact batch.
At 5 m, the 250-part case tested all 62,500 pairs and sent zero to contact tasks.
At 2.001 m, the same case tested all pairs and sent 752.
At 5 m, the 1,000-part case sent zero. Extra workers cannot divide that serial search.

Two local experiments changed only the rejection tests.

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

## Breakup during a crossing

A second cost occurs when an impact changes the remainder of a tick.
In the baseline, [missionMotion](../src/native/mission.crs) repeated fleet preparation and the search between launches.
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

The crossing ship recorded 16 impacts. The two initial changes to the bounds gave a median of 17.71 ms for the 1,000-fragment crossing.

The new build used the same four cases and seven fresh runs per case.
The median tick times for 100 fragments were 1.63 ms with a distant ship and 7.12 ms during the crossing.
For 1,000 fragments, the times were 9.32 ms and 15.27 ms.
Both crossings still gave 16 impacts.
The baseline included separate phase timers. The new run measured only the full tick.

## One force calculation per tick

The [flight loop](../src/sim/step.crs) applies the continuous impulses before it searches for impacts.
It checks continuous mount loads after the initial support calculation.
Only the motion, contact reactions and impact damage depend on the contact intervals.
Fuel depletion changes the mean thrust for the tick. It adds no contact interval.

Use the command below and compare the reference program with revision `334aeff`.
These times are the medians of 11 samples in milliseconds with eight workers.

| Fragments | Second launch | Before | Once per tick |
| ---: | --- | ---: | ---: |
| 100 | Distant | 1.472 | 1.401 |
| 100 | Crossing | 7.076 | 2.493 |
| 1,000 | Distant | 8.816 | 9.052 |
| 1,000 | Crossing | 15.015 | 10.977 |

For a separate count, trace calls to `windPass` and `forceLoads` for body zero of
the three-part incoming ship in the 1,000-fragment crossing.
Each count decreased from 17 to one. The [crossing test](../experiments/aero/fragments.crs)
checks the number of pressure projections for both launches.

The incoming ship sustained damage to two parts in both crossings.
The recorded impact count changed from 16 to 14 with 100 fragments and from
16 to 13 with 1,000 fragments. In the larger crossing the peak impulse changed
from 81,238 to 81,297 N·s. The outgoing capsule velocity along X changed from
−186.727 to −186.801 m/s. Maximum overlap changed from 1.152 to 1.151 m.
The limit on the contact search still permits this overlap.

## Contact search trials before the change

The following measurements used revision `334aeff`. Keep the current flight solver. The single step caused damage to a shielded pod.
Two local impact steps prevented that damage and reduced the cost of both crossings.
But this method increased the cost of the distant case with 1,000 fragments by 12%.

Run the [contact experiment](../experiments/contacts/replay.crs) on Linux with eight workers.
Select eight available cores. This test used cores 48 through 55 on a Threadripper PRO 7995WX.

```sh
taskset -c 48-55 make -sj6 WORKERS=8 experiment-contacts
```

The three programs use the same flight scheduler, parts, pressure model and input states.
The build selects the fleet interval function and the iteration count for each trial.

- **Reference** uses the [flight loop](../src/native/intervals.crs). It searches again after an impact.
- **Single** prepares the loads once. It collects the predicted contacts in time order.
  It makes four passes to calculate the impulses. It applies the changes to the final motion and checks the joints.
- **Bounded** uses the same loads for the full tick. It can stop the two bodies at a fast impact,
  apply the impulse and repeat the search. It permits up to two such stops per collision island.
  It then makes eight passes over the remaining contacts.

Both trials require unpowered flight in one reference frame. They exclude docked vehicles,
terrain contact and changes of flight mode during the interval. The local stops apply only
to bodies in local motion. The cap limits the number of search rounds. The cost of each round
still depends on the number of candidate pairs.

Make a new flight for each sample. Put the distant ship 5 km above the initial stack position
to keep both launches clear of terrain. Use the same crossing as in the breakup test.
Measure one call to `scheduledAdvance` for one tick. Exclude setup and the final hull check.
The table gives the median of 11 samples in milliseconds.

| Fragments | Second launch | Reference | Single | Bounded |
| ---: | --- | ---: | ---: | ---: |
| 100 | Distant | 1.472 | 1.546 | 1.508 |
| 100 | Crossing | 7.076 | 2.680 | 3.786 |
| 1,000 | Distant | 8.816 | 9.789 | 9.855 |
| 1,000 | Crossing | 15.015 | 10.929 | 12.056 |

### Cost of the contact checks

A separate run measured the phases of [solveRows](../experiments/contacts/solve.crs).
With 1,000 fragments and a distant ship, the solver still had 705 contacts between
fragments. The reference selects at most one local pair per body in the debris queue.
The trial uses all predicted contacts. An earlier impulse can change the motion of
a body before the next predicted contact.

With a hull check for each positive impulse, the final check took 2.336 ms.
The trial now reuses the initial contact if neither body received an earlier impulse.
This reduced the check to 1.788 ms. All reported flight results stayed the same.
Contact prediction from the list took 0.220 ms. The eight impulse passes took 0.076 ms.
With a crossing ship, the list had 718 contacts. The final check took 1.855 ms and
the eight passes took 0.078 ms. Reducing the pass count would save little time.

### Check the outcome

Reject a method if it misses a fast impact, causes false damage or changes the breakup.
Compare the impulse, the outgoing velocity and the largest overlap with the reference.
The command reports the differences for review. A successful exit confirms that the
replays ran and the common checks passed.

| Fragments | Method | Hits on incoming ship | Damaged parts on ship | Peak impulse N·s | Capsule X velocity m/s | Max overlap m |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 100 | Reference | 16 | 2 | 93,316 | −184.880 | 1.404 |
| 100 | Single | 1 | 1 | 92,944 | −185.376 | 1.410 |
| 100 | Bounded | 16 | 2 | 93,316 | −184.866 | 1.404 |
| 1,000 | Reference | 16 | 2 | 81,238 | −186.727 | 1.152 |
| 1,000 | Single | 16 | 2 | 81,304 | −186.765 | 1.150 |
| 1,000 | Bounded | 16 | 2 | 81,290 | −186.758 | 1.151 |

In the 100-fragment case, the first heavy impact delayed the next contact by about 21 µs.
Many predicted contacts were less than 2 µs apart. The single step could not correct the
first delay without changing the order of the contacts. In the 1,000-fragment case,
the heavy impact came last. The earlier impulses changed the gap by only 15 µm in the
single step. This still exceeded the 1 µm contact margin. Both trials now estimate a new
time from the gap and closing speed. They check the hulls once more if the new time
does not exceed the next contact time in that island or the end of the tick.

The deflection test sends a pod at 390 m/s towards a rear pod. All three methods damaged
the rear pod on a clear path. With a third pod in the path, only the single step damaged
the rear pod. The bounded method registered two hits on the clear path. The reference
registered three. All methods passed the orbital pass at a 15 m offset, the 4,170 m/s
orbital impact with changes of focus and time warp, and the independent collision tests.
The landing check uses the normal single-ship solver in all three programs.
Runs with 2, 8 and 16 workers gave identical results at the precision shown, except for timings.

The largest overlap was between the incoming tank and the detached capsule.
After the work count reaches 96, [resumeAtStrike](../src/sim/impact.crs) marks the body
and [bodySweep](../src/sim/traffic.crs) excludes it from later searches in that tick.
A trial without this rule applied a second impulse of 117,484 N·s to the same pair
about 25 µs later and split the incoming ship. Test a correction for the remaining
overlap that adds no second bounce. Keep the work limit. Measure the overlap and energy
over subsequent ticks before changing the flight solver.
