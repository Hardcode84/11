<!-- SPDX-License-Identifier: Apache-2.0 -->

# Departure windows from a parking orbit

Run `make experiment-transfers`. To repeat the test with one worker, run
`./build/transfer-bench --single-worker --test` on Linux. The
[experiment](../experiments/transfers/loom.crs) uses the flight simulation
without a window. The game and the stock controllers stay the same.

## Test conditions

Use the [stock Loom vehicle](mission-audit.md#loom-round-trip). Keep the
ascent and maneuver controllers. Remove the controller that sets the fixed
departure. Launch the vehicle and start the search at 620 s of flight.
Use the position, velocity, mass, active engine and fuel from the flight.

Use the stock departure as a control in each case. The control applies
762.55 m/s along the velocity vector at 82,694 s of flight. At launch time
zero, fly the control and the new plans from the same saved parking orbit.
For the other launch times, check the control with the same forecast.

The target periapsis is 17 km above the reference surface of Loom.
Accept a search result within 100 m of this height. In flight, require
an approach within 3 km of the target and within 2 km of the forecast.
Require a bound orbit above the terrain limit with an apoapsis below 30 km.
Check the fuel for both original burns within 0.1 kg.

## Search

1. Calculate the parking period and the time for a half ellipse to the
   orbit of the moon. Start the departure interval 120 s after the current
   flight time. Search one period of the moon.
2. For each turn, find the departure position opposite the projected
   position of the moon at arrival. Use the mission clock for the moon.
   Use the flight clock for the nodes. Skip the turn if the distance
   from the moon to the parking plane exceeds the inner gravity radius.
3. Calculate the prograde speed for the transfer ellipse. Test ten speeds
   near this value. One speed step changes the estimated apoapsis by
   one third of the inner gravity radius. Refine each interval where the
   periapsis error changes sign. A low pass can have a solution on each
   side of a collision course.
4. Use a copy of the flight for the [forecast](../experiments/transfers/forecast.crs).
   Advance the finite departure burn and the coast with the game route
   cursor. Stop at contact, entry into the inner region of the moon, or
   1.6 times the estimated transfer time after departure.
5. On entry, use the local conic to find periapsis. Calculate the
   retrograde speed change for a circular orbit. Check the burn against
   the fuel that remains after departure. Compare total delta V, time
   between nodes and speed relative to the moon at the inner boundary.
6. Apply the selected pair as two ordinary maneuver nodes. Forecast
   both finite burns. Let the maneuver controller fly the plan. Save the
   approach 300 s before the predicted periapsis. Fly the capture, then
   load the save. Use the measured approach to change the time and
   magnitude of the second node. Fly the capture again.

## Flight results

Times in the first column are mission seconds at launch. Departure and
arrival are node times in seconds since launch. Fuel includes both burns
with the revised capture node. The fixed departure missed the inner region
in all three cases with a later launch.

| Launch (s) | Heading | Plan | Departure (s) | Arrival (s) | Planned delta V (m/s) | Fuel used (kg) |
| ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 0 | 180° | Fixed departure | 82,694.00 | 105,400.06 | 1,063.95 | 1,196.15 |
| 0 | 180° | Shortest flight | 38,619.90 | 55,440.48 | 1,060.83 | 1,192.89 |
| 0 | 180° | Minimum delta V | 36,525.76 | 54,870.33 | 1,038.51 | 1,172.28 |
| 27,000 | 180° | Minimum delta V | 9,871.82 | 28,182.68 | 1,038.44 | 1,172.22 |
| 604,800 | 180° | Minimum delta V | 16,047.99 | 34,223.25 | 1,038.79 | 1,172.54 |
| 604,800 | 165° | Minimum delta V | 1,393.18 | 19,756.88 | 1,042.72 | 1,176.21 |

At launch time zero, the shortest flight took 1,524 s less than the
minimum delta V flight. It arrived 570 s later. Show the arrival date
and the duration separately. The lowest entry speed was 548.98 m/s.
The minimum delta V plan gave 549.02 m/s.

| Launch (s), heading | Plan | Incoming error (m) | Original periapsis / apoapsis (m) | Revised periapsis / apoapsis (m) |
| --- | --- | ---: | ---: | ---: |
| 0, 180° | Fixed departure | −742 | 16,380 / 17,942 | 16,937 / 17,027 |
| 0, 180° | Shortest flight | +500 | 17,077 / 17,716 | 17,475 / 17,558 |
| 0, 180° | Minimum delta V | −735 | 15,355 / 17,580 | 16,216 / 16,288 |
| 27,000, 180° | Minimum delta V | −748 | 15,336 / 17,583 | 16,202 / 16,278 |
| 604,800, 180° | Minimum delta V | −730 | 15,291 / 17,530 | 16,156 / 16,235 |
| 604,800, 165° | Minimum delta V | −785 | 15,362 / 17,543 | 16,189 / 16,273 |

The error is the incoming periapsis from the live orbit minus the forecast
before departure. Its sign changed with the transfer. Recalculate the
capture from the measured state. This reduced the difference between
the two apsides to less than 100 m in all six flights. To change the
height of the incoming pass, make a correction before periapsis.

## Time to search

The Linux test used an AMD Ryzen Threadripper PRO 7995WX. The search
ran on one thread. The flight used the default worker pool. The timer
includes the copy of the flight and the search. It excludes launch,
the final forecast of both nodes and flight replay.

Each call has a target of 1 ms. The search checks the clock between
forecast events. One event can run past the deadline. The test makes
the calls consecutively. It measures the time to return the first pair
at the end of a call and the time to finish all windows.

| Launch (s), heading | Windows | Trials | Pairs | First pair (ms) | Total (ms) | Calls | 95th percentile (ms) | Maximum (ms) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0, 180° | 8 | 130 | 16 | 12.9 | 201.5 | 174 | 1.26 | 1.30 |
| 27,000, 180° | 8 | 129 | 14 | 14.4 | 201.7 | 174 | 1.27 | 1.33 |
| 604,800, 180° | 8 | 127 | 14 | 26.8 | 205.1 | 176 | 1.31 | 1.33 |
| 604,800, 165° | 6 | 99 | 12 | 10.3 | 154.1 | 135 | 1.27 | 1.33 |

The run with one worker gave the same printed flight results and trial
counts. The longest call in that run took 1.35 ms. The timing values
are measurements for these flights. They can change with system load.

## Decision

Use the result to test an incremental planner for a transfer to a moon.
At one call per frame and 60 frames per second, the full search would
take 2.25 to 2.93 s. Show the first feasible pair while the search
continues. Check the selected pair with both finite burns before use.
Measure frame time with the map open before setting a frame budget.

The search tests prograde departures from low, nearly circular orbits.
It waits for a crossing of the parking plane. The plane filter can omit
a transfer that needs a plane change. The ten trial speeds can also miss
a narrow interval between two high passes. The minima apply only to the
sampled transfers. The tests use one moon and one engine stage.

Keep the general planner separate from the game. A stellar transfer
needs a departure direction that gives the required velocity relative
to the planet after escape. The [Keel experiment](keel-experiment.md)
checks that direction and the arrival with the same finite burn forecast.
