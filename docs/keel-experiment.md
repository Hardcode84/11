<!-- SPDX-License-Identifier: Apache-2.0 -->

# Transfer from Lyra to Keel

Run `make experiment-keel`. On Linux, repeat the flight with
`./build/keel-bench --single-worker --test`. The [experiment](../experiments/keel/run.crs)
uses the game simulation without a window. Keel orbits the centre of mass
of Reed and Bell.

## Flight test

Launch the [stock Loom vehicle](mission-audit.md#loom-round-trip) on a
heading of 180°. Use the stock ascent and maneuver controllers. Remove the
controller that sets the fixed departure for Loom. At 620 s, save the
parking orbit. Fly two departures from this save. Set the target height
to 17 km above the reference surface of Keel.

1. Find a departure day and a flight time with the
   [scale audit](system-scale.md#interplanetary-transfers). Use the
   velocity from the stellar arc to get the escape direction. Find the
   point on the parking orbit that gives this direction after escape.
2. Check the first departure with the finite burn forecast. For the
   second departure, also adjust the burn vector. Reduce the velocity
   error four days after departure to less than 0.2 m/s.
3. Plan a correction at that time. Use the forecast to measure the
   effect of a small change on each of the three burn axes. Solve for
   the change that removes the position error. First aim for a point
   6,000 s before arrival. Then aim for an inbound pass 300 s before
   arrival. Use 75% of the inner gravity radius of Keel at this point.
   Use the speed and the requested periapsis to set the lateral offset.
4. Fly the departure. At 600 s before the correction, check the original
   correction against the flight state. Calculate a new correction and
   fly it. Require a predicted periapsis within 100 m of the target and
   an incoming periapsis in flight within 1 km.
5. Check that the active stage has too little fuel for capture. Release
   the stage and enable the maneuver controller again. Wait one second.
   Calculate a new capture burn from the state after separation.
6. Compare the orbit after the burn with the finite burn forecast.
   Require both apsides to agree within 100 m and fuel use within 0.1 kg.
   Check that both apsides change by less than 1 m after two orbits.

## Results

The parking orbit was 80.001 × 87.434 km. Both date searches selected
day 176 and a flight time of 39 days. The estimate was 1,356.63 m/s.
With the first escape burn alone, the predicted distance to Keel at
the scheduled arrival time was 25,380 km.

| Measurement | First departure | Revised departure |
|---|---:|---:|
| Escape (m/s) | 1,062.839 | 1,050.390 |
| Correction (m/s) | 33.128 | 13.237 |
| Capture (m/s) | 332.373 | 334.814 |
| Total planned velocity change (m/s) | 1,428.339 | 1,398.441 |
| Incoming periapsis (m) | 16,991 | 16,742 |
| Periapsis after separation (m) | 17,085 | 16,488 |
| Predicted orbit after capture (m) | 17,032.1 × 17,472.0 | 16,432.0 × 16,887.9 |
| Flight orbit after capture (m) | 17,032.3 × 17,473.4 | 16,432.2 × 16,889.3 |
| Fuel used from parking (kg) | 1,397.469 | 1,368.536 |
| Fuel released with the stage (kg) | 214.531 | 244.660 |
| Fuel left (kg) | 828.307 | 827.111 |

The revised departure saved 29.90 m/s. The vehicle released 30.13 kg
more fuel with the stage. The lander then used 1.20 kg more fuel for
capture. Compare the fuel left after capture when a plan includes a
stage change.

## Correction after escape

For each flight, keep a copy of the correction from the parking orbit.
Apply it to a forecast from the measured state after escape. Find the
change in sign of the radial velocity relative to Keel within 6,000 s
of the planned arrival. Reduce the time interval to 0.1 s or less.

For the first two flights, the closest distances from the centre of
Keel were 269.6 and 279.6 km. The passes were 1,167 and 1,161 s early.
Both missed the inner region of radius 190 km. The revised correction
vectors differed from the original vectors by only 0.044 m/s.
The remaining flight time was about 35 days.

Repeat the revised departure with a launch at 27,000 s and a target
height of 12 km. Keep the same dates for departure and arrival in
system time. The incoming periapsis was 11,993 m. Separation reduced
it to 11,722 m. The final orbit was 11,669 × 12,147 m.
The original correction gave a closest radius of 277.9 km, 1,151 s early.

## Cost and decision

The measurements are elapsed times on Linux with a Threadripper PRO
7995WX. The worker pool ran the flight. A second flight with one worker
ran at the same time. All flight values agreed to the printed precision.
The test has no time limit for a pass.

| Operation | Time (ms) |
|---|---:|
| Full search, 265,716 date pairs | 955–968 |
| Short search, 12,444 date pairs | 65.8–66.1 |
| Longest row of the short search | 0.21–0.32 |
| Escape adjustment | 13.7–14.9 |
| Correction from parking, including approach check | 99.8–100.5 |
| Correction after escape, including approach check | 57.7–60.2 |

The [short search](../experiments/keel/window.crs) keeps all 366
departure dates. Calculate half the period of the transfer ellipse from
the two orbital radii. Search from half to one and a half times this
duration. Round the lower limit down and the upper limit up to whole
days. This interval can omit the best transfer for another body.

Keep the stellar planner in the experiment. At 60 frames per second,
one frame takes 16.7 ms. Split the date search by departure day.
Split each correction trial at forecast events. The initial trials
repeat the escape burn for each change of the correction vector.
Measure the cost of starting each trial from the same state after
escape. Check that the selected burns and the capture orbit agree
with the results above.

The test uses one departure window, one parking plane, one side of
Keel and one correction time. The test selects the stage change on
approach. A planner must check the fuel and the separation impulse
before it offers a capture burn to the player.
