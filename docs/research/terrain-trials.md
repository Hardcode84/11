<!-- SPDX-License-Identifier: Apache-2.0 -->

# Terrain and contact trials

[Research record](README.md) · Results apply to the test conditions in this report.

## Measurements

These measurements precede the change in planet size. The impact ticks in the tables apply to those flights. To repeat a comparison, use the same terrain and initial vehicle state in both builds.

The test route includes 24 descent steps and eight large changes of site. The test repeats each frame once. Timing includes the radial query, tile selection, generation, visibility checks and preparation of changed vertices. It excludes GPU transfer, display and the wait for the next refresh.

One run on an AMD Ryzen Threadripper PRO 7995WX gave these results at 1280 by 800 pixels.

| Measurement | 8 workers | 1 worker |
| --- | ---: | ---: |
| Initial planet generation | 33.67 ms | 183.80 ms |
| First orbit frame | 4.417 ms | 23.749 ms |
| Maximum during descent | 1.615 ms | 8.479 ms |
| Median for the route | 1.393 ms | 7.345 ms |
| 95th percentile for the route | 4.918 ms | 29.925 ms |
| Maximum for the route | 5.212 ms | 30.855 ms |
| Mean for repeated frames | 0.277 ms | 0.595 ms |
| New tiles per second during the route | 140,749 | 26,563 |

The original route generated 7,602 tiles. At most 1,212 tiles were active at one time. The planet grid, the 4,096 cache slots and the active tile list used 31,531,240 bytes. With the [current data types](../precision.md), `make test-terrain` reports 22,536,324 bytes. Drainage uses a further 3,235,888 bytes during generation. These counts exclude the draw lists, display buffers and task pool. The host also reserves 30.375 MiB for terrain vertex transfers and separate storage for the block lists. The game also reserves 1,024 blocks for each of the eight ground task lanes.

With one worker, a large change of site can exceed the 16.67 ms available at 60 frames per second. The viewer waits for all required tiles. The table gives the times for the viewer. A flight frame also includes vehicle simulation, drawing and presentation.

### Contact time during flight

To measure the cost of debris impacts, run the [six-booster flight](../../tests/game/orbit.crs) with the default task pool. Measure the elapsed time in `integrateTick`. Count calls to `stepBodies` in each tick. Exclude drawing and presentation.

The table shows the effect of solving independent groups before the addition of gradual overlap correction. The first measurement of tick 26,104 was 368 ms with other tests in progress. For the comparison below, run each build separately. Start each tick from the same saved state. Record the first run and the median of three more runs with the terrain blocks in the cache.

| Tick | First run before / after (ms) | Median before / after (ms) | Calls before / after |
| ---: | ---: | ---: | ---: |
| 25,769 | 269.4 / 10.9 | 263.6 / 6.2 | 69 / 69 |
| 26,104 | 324.7 / 5.4 | 322.6 / 3.1 | 57 / 58 |
| 28,918 | 262.1 / 10.4 | 261.8 / 9.6 | 617 / 15 |

At tick 26,104, one body with eight support points moved only once. The previous solver used 4,096 passes for each of the 57 calls. At tick 28,918, the rim of a sliding motor crossed adjacent triangles. The previous solver treated each small gap as a new approach.

In separate runs of the complete flight, the number of ticks above 16.67 ms fell from 383 to 12. The maximum fell from 322.70 ms to 38.44 ms. The longest tick after the change was 24,550. A high speed impact required 62 steps. Debris can follow different paths after contact, so use the saved states to compare individual ticks.

### Gradual overlap correction

For the second comparison, start with independent support groups. Run the same six-booster flight on each build. Time the complete test. For the peak and the number of late ticks, record each physics tick from tick 23,000 through the last debris contact.

| Measurement | Immediate correction | Gradual correction and contact reuse |
| --- | ---: | ---: |
| Complete test | 8.16 s | 6.38 s |
| Longest physics tick | 38.39 ms | 20.41 ms |
| Ticks above 16.67 ms | 13 | 1 |
| Steps at tick 24,550 | 62 | 51 |

Both runs reached the same reported periapsis and inclination. All recovered debris came to rest. In both runs the same three mounts failed under axial load at ticks 24,550, 24,811 and 24,872. Only the first run had a fourth failure. At tick 25,707, the calculated shear load on part 18 reached 50.18 times its limit at a body speed of 0.80 m/s. The first run ended with 12 bodies and the second with 11.

### Debris impact during ground contact

At tick 25,777 of a flight from an intermediate build, a 430 kg motor struck a 20 kg side decoupler against the ground. Each ground reaction pushed the decoupler back into the motor. The clock stayed at 1.238328 ms from the start of the tick for 74 collisions.

Start both builds from the same saved state. Record the first run. Then record the median of three runs with the terrain blocks in the cache.

| Measurement at tick 25,777 | Separate solutions | Combined solution |
| --- | ---: | ---: |
| Collision events | 74 | 1 |
| Calls to `stepBodies` | 235 | 89 |
| First run | 36.97 ms | 12.05 ms |
| Median with cached terrain | 30.05 ms | 6.25 ms |

The [ground impact test](../../tests/game/ground_strike.crs) uses the positions and velocities at the first contact. Check the total impulse, the separation speed and the balance of impulses and moments on each part. Repeat with both parts above the surface and an additional downward speed of 12 m/s. Check that the collision conserves linear momentum before touchdown.

At tick 24,550, the high speed strike on the terrain required 62 steps in both builds. With the terrain blocks in the cache, this tick took 19.33 ms and 19.80 ms respectively. There was no collision between bodies in this tick.

### Terrain block order

For the next comparison, use the combined impact solver. Save the state before each of the three mount failures in the six-booster flight. Run each build separately from each saved state. Record the first run and the median of three more runs with the terrain blocks in the cache.

At tick 24,550, both builds made 11,680 block checks. In 2,921 of these checks, the solver also had to examine individual cells. The change in order reduced the number of triangle checks from 3,652 to 2,546. The number of trial poses fell from 17,515 to 5,938. Each build took 51 steps. The complete simulation state after each of the three ticks was identical in both builds and with one worker.

| Tick | First run in grid order (ms) | First run in travel order (ms) | Median in grid order (ms) | Median in travel order (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 24,550 | 24.109 | 15.182 | 18.801 | 11.421 |
| 24,811 | 14.272 | 13.013 | 10.619 | 9.310 |
| 24,872 | 10.892 | 10.032 | 6.101 | 5.096 |

Run the complete flight twice with each build. Reverse the order of the builds for the second pair of runs. Measure the physics time from tick 23,000 through tick 28,501.

| Measurement | Grid order | Travel order and projection reuse |
| --- | ---: | ---: |
| Maximum tick time in the first run | 20.393 ms | 12.463 ms |
| Maximum tick time in the second run | 20.025 ms | 12.764 ms |
| Ticks above 16.67 ms per run | 1 | 0 |
| Total physics time in the first run | 5.572 s | 5.558 s |
| Total physics time in the second run | 5.583 s | 5.507 s |

All four runs took 91,308 steps. The same three mounts failed at the same ticks. The reported load ratios, events and body counts agreed.

### Rolling on the reference sphere

Run the [two-booster flight](../../tests/game/orbit.crs) with each build separately. Sum the elapsed time in `integrateTick` after tick 20,000. Count the calls to `stepBodies`. The time includes the recovery of all fragments. A change in the step size can change the final position and the time of rest.

| Measurement | 10 mm limit | Moving contact point |
| --- | ---: | ---: |
| Physics time | 36.98 s | 12.29 s |
| Steps | 2,336,442 | 928,819 |
| Steps at tick 86,000 | 93 | 24 |
| Ticks with more than 120 steps | 5,854 | 1,063 |
| Last tick with local motion | 101,922 | 102,046 |

For a comparison from the same state, save the flight at tick 86,000. The empty tank took 15,923 more ticks to rest with the 10 mm limit. It took 15,926 ticks with the [moving contact point](../flight-design.md#ground-contact-and-relaunch) and 15,898 ticks with a 2.5 mm limit.

In the first ten seconds of this replay, the step count fell from 55,031 to 13,932. With a 2.5 mm limit, the cosine of the tank tilt angle at ten seconds was 0.39133. With the larger steps and a fixed contact point it was 0.39842. With the moving point it was 0.38996.

## Debris after launch from Anvil

Launch the [stock rocket](../../tests/game/rolling.crs) from Anvil with the default scripts. Select 200× and open the [diagnostic panel](../player-guide.md#diagnose-slow-time-warp). After the last booster comes to rest, check that the simulation can advance many ticks in one batch.

For a comparison with revision `42a035f`, run the flight update at 50 ms per frame with eight workers. Use idle controls and keep diagnostics on. Omit the frame deadline and rendering. Stop at 2,190 s of flight time.

On a Ryzen Threadripper PRO 7995WX, the original run took 84.70 s. The last rolling part kept detailed physics active until approximately 2,155 s of flight time. With the new ground response, three runs took 1.56 to 1.58 s. All seven fragments were at rest by 600 s. At 690 s the update advanced 600 ticks in one batch.
