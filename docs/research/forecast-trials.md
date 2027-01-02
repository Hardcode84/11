<!-- SPDX-License-Identifier: Apache-2.0 -->

# Orbit and encounter trials

[Research record](README.md) · Results apply to the test conditions in this report.

## Drift from equilibrium

Run the [Vesper checks](../../tests/forecast/vesper.crs). Start at each point of the Flint and Lyra pairs. Verify that the exact coast requires no force evaluations. Then move the vehicle 1 m along the rotating x axis. Set the initial velocity in that frame to zero. Set a drift alarm at 1 km. During 4,000,000 s, the alarm must occur at all points except L4 and L5 of Lyra and Loom.

| Pair | Time to the 1 km alarm at L4 | Time to the 1 km alarm at L5 |
| --- | ---: | ---: |
| Flint and Pip | 1,629,024 s | 1,634,284 s |
| Lyra and Loom | No alarm. Final distance 1.28 m. | No alarm. Final distance 0.77 m. |

## Transfer to the second planet

Run `make test-forecast`. The [five coast cases](../../tests/forecast/solar.crs) start at home exit. The two paths are the vessel and the destination center about the star. The test stops at the inward crossing. The departure and arrival reference data come from `experiments/system/trip.py` at revision `342fcfe` of the orbital study. The coast column gives the measurements from the two-vessel preview. The continuous flight tests check the results in the last column.

| Cutoff relative to 84 s in 60 Hz ticks | Coast to entry (s) | Result at the second planet |
| ---: | ---: | --- |
| −2 | 2,267,115.850495 | Surface crossing |
| −1 | 2,263,047.161421 | Surface crossing |
| 0 | 2,259,146.096391 | 280.184 km clearance |
| +1 | 2,255,409.677327 | 2,152.285 km clearance |
| +2 | 2,251,835.748088 | 4,532.490 km clearance |

For each case, use the binary64 initial values as exact inputs. Solve Kepler’s equation for the change in eccentric anomaly on each path. Find the inward crossing of the destination region boundary and round the time up to a clock unit. Calculations with 45 and 85 decimal digits gave the same five reference times after rounding. The initial targets were 10 ns for duration and 1 mm for separation. See the [flight checks](../flight-design.md#stellar-entry-and-event-order) for the acceptance criteria. In the initial experiment, a single request for 2,450,000 s used 114 to 118 trajectory samples per case.

**Stop condition for event order.** The duration check alone is insufficient. In the +2 case, set an alarm at clock unit 6,755,507,244,262,696 after home exit. The reference entry is at unit 6,755,507,244,262,693 after rounding. With the command line client at revision `bbe7bd1`, use the +2 states, `--stop` and `--alarm 2251835.748087565`. Request 2,450,000 s. The alarm comes first. Insert a request at 2251835.748087564 s. Entry comes first.

At this distance, roundoff in the two stellar positions can exceed the motion in one clock unit. At revision `a716123`, both request sequences gave entry at unit 6,755,507,244,262,690. This was three units early.

## Local coast cost

Use the five cutoff times above and the inclined flight. The control at revision `36f6a8f` integrates temporary local coasts. Count force evaluations through contact or the second system exit.

| Cutoff | Control | Direct local conic |
| --- | ---: | ---: |
| −2 ticks | 9,960 | 9,048 |
| −1 tick | 9,948 | 9,000 |
| 84 s | 17,972 | 16,584 |
| +1 tick | 13,400 | 12,968 |
| +2 ticks | 9,400 | 8,968 |
| 84.9 s with two moons | 15,392 | 14,468 |

With cutoff at 84 s, the vessel leaves the inner sphere at 776.874214 s. Both events give 72 force evaluations. The vessel enters the destination inner sphere at 2,421,347.189944 s. It leaves at 2,422,724.274779 s. Both events give 9,304 evaluations. The transition regions still require integration.

## Fleet experiment

Run `make bench-forecast`. The [Crust experiment](../../benchmarks/fleet/run.crs) uses the standalone forecast. It measures process CPU time. The tables in this section record the control at revision `cda9b38`. They give medians for seven runs on one logical CPU of a Threadripper PRO 7995WX. Discard one initial run. Use the same binary for each comparison. The measurements exclude fixture generation, rendering and game physics.

**Test condition.** Increase the number of craft at a fixed deadline. Compare the extra time for the encounter search with the time for independent flights. Check the same ratio when the deadline increases. If the ratio increases with fleet size, find which count increases faster than the number of flight intervals.

**Parked craft.** Give each craft one orbit through 600 s. Use a distance limit of 10 m. Distribute circular orbits across three planets and their moons. Give one pair per 256 craft opposite velocities on the same circle. For the dense case, use one planet. Vary the radius, eccentricity, phase and orbital plane. Include an inclined crossing at 305.123 s.

Sort by system, body and minimum radius. Stop each scan when the next minimum radius exceeds the current maximum plus the distance limit. For overlapping ranges, check the two directions of the line of intersection of the orbit planes. Keep pairs with nearly parallel planes. Use the two-vessel cursor for each remaining pair. Keep these cursors when the deadline increases to 6,000 s.

For the plane test, use unit normals. Let S be the length of their cross product. Let D be the distance limit. If two positions are within D, each position is within D of the other plane. For minimum orbital radius r, the sine of the angle to the nearest node is at most D/(r S). If either bound is at least 1/2, keep the pair. Otherwise both positions must be near the same node. The distance between each unit direction and that node is at most 2D/(r S). Use this allowance in the polar equation `radius × (1 + eccentricity_vector · direction) = semilatus_rectum`. Reject the pair only if both nodes fail the test. The experiment adds 1 µm for roundoff at these scales.

| Layout | Craft | Overlapping ranges | Pair searches | Events | Independent (µs) | Extra (µs) | Extension independent / extra (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Distributed | 512 | 2 | 2 | 4 | 978 | 184 | 386 / 184 |
| Distributed | 2,048 | 8 | 8 | 16 | 3,882 | 759 | 1,520 / 524 |
| Distributed | 8,192 | 32 | 32 | 64 | 15,515 | 3,182 | 6,047 / 1,734 |
| Dense | 128 | 7,527 | 3 | 2 | 206 | 273 | 106 / 97 |
| Dense | 256 | 30,087 | 19 | 2 | 412 | 969 | 206 / 256 |
| Dense | 512 | 121,363 | 112 | 2 | 826 | 3,766 | 415 / 1,242 |
| Dense | 1,024 | 485,807 | 435 | 2 | 1,649 | 14,642 | 825 / 4,580 |

At 512 craft, repeat the first 600 s for every pair in each domain. Check each pair with an event against both filters. Check the event count and the first and last times. Both controls agree. The distributed control took 23,824 µs for 21,592 pairs. The dense control took 117,712 µs for 130,816 pairs.

The distributed search adds 19 to 21 percent to the first forecast. The sort costs O(N log N) for N orbits. The scan also depends on the number of overlapping ranges. In the dense case, this count increases by a factor of four when N doubles. The plane test reduces the number of time searches. The test itself still runs once for each overlapping pair. Reject this index as a general solution for dense fleets.

**Mixed flight.** Use 464 parked craft, 32 pieces of debris on crossing orbits and 16 transfers. Change the initial inclination and cutoff for each transfer as specified in [the fixture](../../benchmarks/fleet/mixed.crs). Use the actual events to delimit each stay in a domain. A pair must have a common time interval. A distance limit of 10 m permits an approach across a boundary. Include each temporary local interval in the surrounding region. Include each general planetary interval in the stellar search. The parked orbits in this test have more than 10 m of clearance from each boundary.

| Deadline (s) | Intervals | Permanent pairs | Other pairs in one domain | Pairs across boundaries | Flight and interval collection (µs) | Index only (µs) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 600 | 528 | 16 | 3,013 | 0 | 1,469 | 200 |
| 100,000 | 560 | 16 | 3,253 | 240 | 50,134 | 225 |
| 2,600,000 | 600 | 16 | 3,889 | 540 | 125,112 | 263 |

Count each pair of intervals once. Two craft can contribute several pairs. The two longer runs stop at candidate selection. They give no clearance guarantee.

For the first 600 s, retain each accepted thrust step and the subsequent local conic. Run the pair cursor for the debris. For each transfer pair, bound the distance from the relative path to its chord by `A h² / 8`. A bounds relative acceleration. The interval lasts h seconds. Divide an uncertain interval in half. Stop the test with an error if clearance remains uncertain at one clock unit. This test requires all transfers to clear the other craft. Each run must give 16 debris entries and 16 exits.

| Bounds | Interval pairs checked | State samples in pair searches | Extra CPU time (µs) |
| --- | ---: | ---: | ---: |
| Full domain and sum of acceleration limits | 6,197 | 35,102 | 11,620 |
| Radial range of each step and outbound arc | 1,845 | 17,598 | 8,253 |
| Radial range and relative gravity | 1,845 | 10,614 | 3,778 |

For two coasts about the same body, let r bound both radii from below. The difference in acceleration is at most `2 μ / r³` times separation. This follows by separating the radial and angular terms in the squared difference. Set `k = 2 μ h² / (8 r³)`. Let F be the larger endpoint separation. The maximum separation is at most F plus the chord error. For k below 1, the error is therefore at most `k F / (1 − k)`. Use the smaller of the two error bounds.

The best of these mixed searches still costs 2.6 times the independent flight calculation. To test a cheaper search, first measure how often several pairs request the same state on a retained step. For dense fleets, measure how many pairs a spatial index can reject before the plane test. Require the same controls before integration.

## Fleet cursor

The [mixed fleet test](../../benchmarks/fleet/stream.crs) checks one 90-day request against deadlines at 1,050 s and days 1, 7, 30 and 90. Compare the time, both IDs, event bits, frame and body of every record. The test also samples the two separate flights 1 ms before and after each transfer encounter boundary. The [boundary test](../../tests/forecast/fleet.crs) uses four vessels, two gravity boundaries, a finite burn and an impulse. It checks each pair crossing with individual flight samples 1 µs before and after the event.

Run `make bench-forecast` and read the `complete` rows. The table gives one single-worker run with 512 vessels. The CPU time includes trajectory propagation, pair searches and delivery of all events. It excludes the separate checks of the results. An encounter usually gives two records.

| Days | Single-vessel records | Pair records | Pair records with transfer vessels | CPU time (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 48 | 806 | 70 | 110 |
| 30 | 104 | 21,858 | 70 | 722 |
| 90 | 104 | 65,410 | 70 | 1,799 |

## Maneuver planning over days and months

Run `make bench-planning`. Use one day of 86,400 s. Extend each forecast to days 1, 7, 30 and 90. Compare the time and type of each event with one request to day 90. Use the same CPU and measurement procedure as in the fleet experiment. The [planning experiment](../../benchmarks/fleet/planning.crs) used one worker for the measurements below.

**One planned flight.** Use the 84 s burn. At 150,000 s, add 1 m/s along the stellar z axis. Check that the direct and extended forecasts give identical final positions, velocities and force evaluation counts at each deadline.

| Day | Events so far | Force evaluations added | From start (µs) | From preceding deadline (µs) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 3 | 4,904 | 2,908 | 2,882 |
| 7 | 5 | 288 | 3,086 | 204 |
| 30 | 9 | 9,152 | 8,765 | 5,631 |
| 90 | 9 | 0 | 8,705 | 18 |

The destination flyby ends before day 30. The remaining 60 days require stellar boundary checks. They require no numerical integration. These times apply to an unchanged plan. An edit invalidates the path after the changed command.

**One selected target.** Start two craft in circular orbits in the same plane and direction. Make the second radius 5 m larger than the first. Set the initial phase difference for conjunction on day 60. Require entry and exit at 10 m. The [test](../../tests/forecast/horizon.crs) checks both times against circular motion within 1 ms. It also checks an alarm at entry.

The search at revision `cda9b38` used 354,268 state samples. The initial request interval changed the time of entry by 11 clock units. The revised search used 254 samples and 41 µs through day 90. It used two samples through day 30. Both request sequences gave the same entry and exit times.

Use a rotating frame to bound the rate of change of distance. For each orbit, let a be the semimajor axis, e the eccentricity and n the mean motion. Set the angular velocity vector to n times the unit normal. In this frame the residual speed is at most `2 a n e / (1 − e)`. To obtain this bound, write the position in the orbital plane as `a (cos E − e, √(1 − e²) sin E)`. Use `dE/dt = n / (1 − e cos E)`. The change in angular speed contributes at most `a n e / (1 − e)`. The offset and shape contribute at most `a n (e + 1 − √(1 − e²))`. The latter term is also at most `a n e / (1 − e)`.

Use a common frame for the pair. Add the two residual speed limits. Add the magnitude of the difference in angular velocity vectors times the smaller maximum radius. This permits a long step when the craft have almost the same motion. Keep the inertial acceleration bound and the monotonicity test for other encounters.

**Complete lists of encounters.** Use the same two fleets of 512 parked craft. Build the index once. Retain the pair cursors. The table gives cumulative CPU time for all four requests up to each deadline. The search columns include index construction. The comparison with a separate 90-day request runs outside the timing interval.

| Day | Distributed events | Flight / search (µs) | Dense events | Flight / search (µs) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 254 | 1,011 / 2,714 | 96 | 985 / 11,326 |
| 7 | 1,760 | 1,404 / 17,937 | 668 | 1,413 / 50,366 |
| 30 | 7,538 | 1,805 / 76,345 | 2,858 | 1,849 / 196,300 |
| 90 | 22,610 | 2,200 / 228,920 | 8,574 | 2,269 / 576,668 |

**First encounter of the active craft.** Use the stored orbit data and start new pair searches for craft 0. The first encounter occurs near 305 s. Reduce the deadline of all remaining searches when a candidate gives an earlier time. In the dense fleet, three pairs pass the filters. Processing one pair to completion before the next takes 28,146 samples and 5,241 µs. Calling `nextBatch` once per pair in each round takes 1,078 samples and 225 µs. The distributed case has one candidate and uses 54 samples in both runs. These results depend on the time of the first encounter.

For a maneuver preview, calculate the active flight and the requested target encounters first. Keep a cursor for each candidate. Extend the list when the pilot requests later passes. A complete list of all fleet crossings can cost much more than the displayed path. Only a complete search for the required interactions can authorize warp.

## Orbital study

These results come from the separate `orbital-analysis` repository at `342fcfe`. Use the test cases with their original force laws. The reported times and errors apply to those cases.

| Study files | Result and use |
| --- | --- |
| `potential.md`, `potential-proof.md`, `ephemeris.md` | Section 3 uses the two body corrections. The larger lunar region changes acceleration by at most 1.652% of lunar gravity in the reference pair. The moving center tests explain the acceleration term. |
| `mission.md`, `results/mission/report.txt` | A lunar braking cutoff one tick late gave a 10.89 km miss. Rounding to the nearest tick gave a 2.06 km miss. Use the actual cutoff to plan a correction. |
| `editor.md`, `results/editor/report.txt` | The editor and control agreed on 842 impacts and 8,629 exits. An extra 74 s burn with a delay of 10.791547932 s exposed a missed crossing. The path entered and left the moon between clear samples at about 18,644.669 and 18,646.890 s after cutoff. |
| `two-phase.md`, `system.md` | The pair search needs bounds on phase. The fleet test used 512 passive ships with a common orbit shape. It checked entry into planetary regions and omitted mutual collisions. |
| `steering.md` | Two force laws agreed on 29 coarse L4 commands. They selected different commands for 36.5% of the tested L5 target revolutions. The test used instantaneous impulses at one state. Check the actual finite burns separately. |

## Kitten Space Agency

The following developer reports describe particular builds. Use them to select tests. They give no bound on the cost or accuracy of this design.

- [Celestial coordinate frames](https://ahwoo.com/news/2448151/kitten-space-agency/celestial-coordinate-frames) separates surface, orbit and common axes. [Interstellar flight](https://ahwoo.com/news/9295747/kitten-space-agency/interstellar) describes camera errors at large distances and patched conics inside a system. The trial here needs both attractions near the five equilibrium points.
- The [physics and collision report](https://ahwoo.com/news/7350020/kitten-space-agency/kitten-space-agency-teaser-revealed) describes a local origin for terrain contact and docking. Test contact speeds during changes of origin.
- The [interstellar addendum](https://ahwoo.com/news/5910536/kitten-space-agency/ksa-goes-interstellar-addendum) describes larger integration steps and control updates triggered by pointing error. In Apsides, a scheduled script call always limits the next step.
- The [life support report](https://ahwoo.com/news/7617813/kitten-space-agency/life-support) describes direct calculation of linear consumption up to a warning or depletion. The 121-vessel measurement covers that subsystem.
- The [mission planner report](https://ahwoo.com/news/7212363/kitten-space-agency/the-mission-planner) describes finite burns, rejection of stale plans and new predictions after actual burns. It also distinguishes player edits from commands that the planner can replace.

## Flight clock

Run the [clock tests](../../tests/game/clock.crs) after the preset vehicle reaches a stable orbit. Advance 466,560,000 ticks in one request. Repeat with 486 updates of 16 ms at 1,000,000×. Require equal position, velocity, attitude, spin and time after 90 days. Compare with the Kepler solution before phase reduction. Require position agreement within 0.1 mm. Test a long escape, tangent contact and one day of free precession.

In the control build at `d8e356f`, the 90-day request took 1,027,395 batches. Requests of up to 599 ticks took 1,027,905 batches. The final positions differed by 1.016 mm. With the retained orbit, the first case took one batch. The second took 778,899 batches and gave the same final position.

### Control flight before integration

Use the preset ascent at game revision `063809e` with Crust `8fb5a3c`. Follow `checkReplay` through three calls to `simulate`. Request 3,600 ticks, then 3,900 ticks, then 108,000 ticks. Copy the world at tick 115,500. Press **T** in one run to enable attitude hold. Keep the engines off. Call `advanceBatch` with one tick per call in both runs. Compare the positions of the upper stage at the same tick.

| Time after the command | Distance between the two centers |
| ---: | ---: |
| 1 s | 0.045636 m |
| 300 s | 19.488576 m |
| 1,200 s | 7.369871 m |
| 3,600 s | 20.867860 m |

The default pool and one worker gave the same displayed distances. At this revision, `underControl` made `freeArc` reject attitude hold. The solver then used semi-implicit Euler for the center. The control flight used the Kepler solution. The [flight step](../../src/sim/step.crs) now checks the force on the center separately from the need for attitude control. The solver calculates the torque and the mount loads during attitude hold. It uses the same Kepler solution for both centers during a safe coast.

In a separate run, keep attitude hold off. Request one tick per call in one copy and 600 in the other. The latter took 11,431 batches to advance 86,400 s. The centers differed by 0.050 mm. Each batch starts a new calculation from the previous result. The small error in this test gives no bound on a long mission.
