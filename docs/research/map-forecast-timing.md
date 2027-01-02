<!-- SPDX-License-Identifier: Apache-2.0 -->

# Live map forecast time at 60 FPS

[Research record](README.md) · Results apply to the test conditions in this report.

The [live map](../../src/ui/route.crs) now uses an 8 ms budget per frame for
the system trajectory. It checks the clock every eight forecast steps.
The map can finish the last group of steps after the deadline.

The baseline for the tests below was revision `6820a2c`. It limited each
frame to 128 steps and checked a limit of 2,048 force evaluations before
each step.

**An 8 ms forecast budget kept all 1,500 test frames below 16.67 ms.**
The longest frame took 9.72 ms. The budget let the map calculate a complete
Reed transfer after each change to a maneuver node.

A repeat of the five tests with the new game code gave a maximum frame
time of 9.38 ms and a maximum map update time of 8.45 ms. All 300 maneuver
changes completed in one frame each. The [route test](../../tests/game/route.crs)
also checks that two early stops preserve the position, time, reference
body and colour of each sample.

## Effect of a maneuver change

Use the [Reed departure](../../tests/game/route.crs) with a node at 900,000 s.
Change the prograde velocity increment between 0.015 and 0.016 m/s each
frame. This invalidates the previous forecast. The test changes the node
directly. It excludes the search for a new node time under the pointer.

With the baseline limits, the median frame advanced 99 steps. The projection
ended about 2,000 s into the flight. No frame reached the node. With an 8 ms
budget, all 300 frames completed the forecast. The median was 1,831 steps.
The 99th percentile was 7.08 ms for prediction and 7.59 ms for the frame.

Without edits, the baseline needed 16 frames to complete the Reed flyby.
An increase to 4,096 steps with the same force limit reduced this to six
frames. The force limit stops the forecast early near the bodies.

## Time limit

Set the step and force limits above the largest test batch.
Start the timer before the map update. Check it after each group of eight
calls to [advanceLeg](../../src/game/route.crs). Stop at the first check at or
after the time limit. Resume the same forecast in the next frame.
The check permits a small overrun. At 8 ms the longest map update took
8.44 ms.

Each row gives the median number of steps in frames that used the time
budget. The frame time is the 99th percentile of all 300 frames per test,
including the shorter frames at the end of the forecast.

| Flight | Steps in 8 ms | Frame (ms) | Steps in 12 ms | Frame (ms) |
| --- | ---: | ---: | ---: | ---: |
| Veld, 60,000 km radius | 720 | 9.04 | 1,088 | 13.05 |
| Veld, 8,000 km radius | 960 | 9.09 | 1,424 | 13.10 |
| Lyra, eccentric orbit | 1,656 | 9.51 | 2,552 | 13.66 |
| Reed flyby and stellar coast | 3,408 | 9.09 | 5,280 | 13.10 |

## Fixed step limit

Remove the force limit to measure the cost of a specified number of steps.
Use the largest tested batch with no late frames and the next larger batch.
A late frame takes more than 1/60 s.

| Flight | Steps with no late frames | Frame at 99th percentile (ms) | Next batch | Late frames at next batch |
| --- | ---: | ---: | ---: | ---: |
| Veld, 60,000 km radius | 1,280 | 16.42 | 1,408 | 75/300 |
| Veld, 8,000 km radius | 1,536 | 14.65 | 1,792 | 11/300 |
| Lyra, eccentric orbit | 2,560 | 13.82 | 3,072 | 2/320 |
| Reed flyby and stellar coast | 6,144 | 15.39 | 7,168 | 24/320 |

The first run at 1,280 steps around Veld had a maximum of 16.57 ms.
A second run of 600 frames also had no late frames. This leaves little
margin for other work. A force count alone also gives a poor limit.
At 4,096 steps and 16,384 evaluations, the inner Veld case missed 200 of
300 frames. The outer Veld case missed none.

## Test conditions

- Use the LLVM build with eight workers on one Threadripper PRO 7995WX.
  Use a Radeon PRO W7900 with RADV, Vulkan and a private Weston display
  at 1920 × 1080.
- Use one vehicle without scripts. Supply 16,667 µs to the flight update
  each frame. Omit the frame pacing delay. Measure elapsed time around
  [frameCycle](../../src/native/draw.crs). This includes presentation of the
  previous frame, flight, input, prediction, draw preparation, uploads
  and waits for the GPU. GPU execution overlaps CPU work. This measures
  frame throughput. Display scanout is outside the measurement.
- Omit the first ten frames. Restart each completed forecast on the next
  frame. Count one step for each call to the forecast cursor in the map
  loop. A crossing can add two points. The renderer can divide each
  curve into many line segments.
- For Veld, add (0, r, 0) and (√(μ/r), 0, 0) to the position and velocity
  of the planet at launch. Use SI units. Set the forecast interval to
  3,000,000 s at the larger radius and 300,000 s at the smaller radius.
- For Lyra, use the initial state from `checkRouteShape` in the
  [map tests](../../tests/game/route.crs). Set the interval to 300,000 s.
  For the long Reed test, use `reedDeparture` with an interval of
  315,360,000 s. Use the automatic interval for the maneuver test.
