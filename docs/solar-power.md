<!-- SPDX-License-Identifier: Apache-2.0 -->

# Solar power during time warp

Run `make experiment-power`. For one worker, run
`./build/power-bench --single-worker --test`. The [experiment](../experiments/power/run.crs)
has its own executable. It makes no changes to a flight.

**Decision.** Keep the direct calculation of eclipse contacts and the
stored curve for circular parking orbits. Keep the experiment separate
from the game until a fleet with precession and long partial eclipses
fits the same time budget.

## Test conditions

Each probe has one panel, a battery and a constant load. The panel has
one active face. Its rating is 200 W at the orbital radius of Lyra.
Multiply this rating by the square of the ratio of reference distance
to actual distance. For a fixed panel, multiply by the positive part of
the cosine of the angle to the star. An ideal tracker always faces the star.

Use the apparent discs of the host and one other body. Both bodies are
closer than the star in these tests. Calculate the covered fraction in
the plane of the sky. For two partial eclipses, subtract the common area
once. Use 512 strips for the common area. The checks include coincident
discs, a lens with a known area and external tangency. Exclude terrain,
rings, atmosphere and shadows from the vehicle.

The battery rejects surplus charge at capacity. The load stays constant
during an outage. Count a loss when the charge reaches zero. Count a
recovery when net power becomes positive again. This rule can produce
many short outages on a rotating vehicle.

## Results for 100 vehicles

The test used Linux, a Threadripper PRO 7995WX and eight Crust workers.
The vehicles occupy circular equatorial orbits at altitudes of 80 to
476 km above Lyra. Half have trackers. The other half rotate. Each
battery holds 10 Wh. Each load consumes 45 W.

One request advances 16,666.67 s at 1,000,000× and 60 frames per second.
Time 40 requests after two warm-up requests. Count the outages in all
42 requests. The time includes the shared ephemeris, one task per probe
and the battery calculation. It excludes initial construction of the
curves, the rest of the simulation and rendering.

| Method | Maximum step in partial shadow | Median ms | P95 ms | Outages |
|---|---:|---:|---:|---:|
| Subdivide the interval and interpolate power | 125 ms | 20.498 | 21.035 | 3,682 |
| Direct contacts, constant visibility per step | 1 s | 0.875 | 0.901 | 3,866 |
| Same | 125 ms | 2.809 | 2.902 | 3,760 |
| Same | 7.8125 ms | 35.403 | 36.771 | 3,731 |
| Direct contacts, linear power | 125 ms | 2.306 | 2.370 | 3,682 |
| Same | 31.25 ms | 7.264 | 7.876 | 3,682 |
| Stored curve, linear power | 125 ms | 0.847 | 0.920 | 3,682 |
| Same | 31.25 ms | 1.273 | 1.299 | 3,682 |

With one worker, the 125 ms stored curve took 4.789 ms at the median
and 4.965 ms at P95. The test target was 1 ms with the default pool.
These measurements apply to the specified test fleet. Equal counts
alone cannot verify the time of each event.

### False outage during eclipse exit

Start with an empty battery at 146,176 s. Use a radius of 684 km, an
initial orbital phase of 0.07 rad and a spin of 0.135 rad/s. Advance 128 s.
The [reference](../experiments/power/checks.crs) used steps of 1/1024 s.
It counted one loss. Constant visibility for one second at a time
produced two. At a sample boundary the available power can jump above
the load while the panel turns away. The model then reports a short
recovery followed by another loss. Use continuous linear power between
samples. Split the interval where generation equals demand. Integrate
each side separately to keep the battery limits in time order.

## Calculation

* For a constant direction and distance, [panel power](../experiments/power/cycles.crs)
  is the positive part of `A + B cos(ωt + φ)`. Split at the illumination and
  load thresholds. For a complete turn with energy gain G followed by
  loss D, the result is `max(0, min(capacity, charge + G) - D)`.
  Skip complete turns up to the next limit. A check integrates ten
  million turns. Four more checks compare the result with short requests.
* On an unobstructed stellar conic, use `dt / r² = dθ / h`. Here θ is true
  anomaly and h is specific angular momentum. The test covers 78% of
  an orbit with radii from 2.8 to 60 billion metres. Compared with 262,144
  time samples, the relative error was below 0.018 parts per million for
  both the fixed panel and the tracker.
* Use 128 s intervals from a common epoch. Use cubic Hermite interpolation
  of the positions and velocities from the game ephemeris. For a
  [circular orbit](../experiments/power/contacts.crs), solve for contact
  with both edges of the star. Refine each time twice. The speed and
  angle bounds for this test apply to Lyra and Loom only. If Loom can
  cross the line of sight, subdivide the interval and test both discs.
* Store 129 visible fractions per orbit as `f32`. Interpolate by the
  fraction of time between limb contacts. Keep the direction and
  distance to the star at the midpoint of each short passage. Advance
  spin with a sine and cosine recurrence. Limit each step to 0.125 rad
  of spin and 125 ms. With only the time limit, the first depletion
  error for the spin test was 20.82 ms. The angle limit reduced it to
  1.66 ms.
* Use the game orbit and attitude precision for the reference. At
  90 days an `f32` time has 0.5 s spacing. At 2.5 rad/s that is 1.25 rad
  between adjacent phases. Use `f64` for the event clock, phase and
  energy sums. A 200 W panel can generate more than a billion joules.
  Near that value the spacing of an `f32` sum exceeds the energy for
  one 60 Hz tick.

## Accuracy and cost of difficult cases

The [direct time samples](../experiments/power/integrate.crs) use the
game conic, surface rotation, free spin and ephemeris at each midpoint.
The time step ranges from 1/512 to 1/128 s. The two methods share the
disc geometry. Compare total energy, event counts and the first loss
and recovery times. Require less than 0.1% energy error and less than
one physics tick of timing error.

| Probe | Duration s | Method | Energy error in parts per million | Time ms |
|---|---:|---|---:|---:|
| Lyra tracker | 2,400 | Subdivision | 1.00 | 0.264 |
| Lyra spin | 2,400 | Subdivision | 9.89 | 0.114 |
| Lyra precession | 2,400 | Subdivision | 6.69 | 36.588 |
| Anvil equator | 1,200 | Subdivision | 0.29 | 0.046 |
| Anvil pole | 1,200 | Subdivision | 0.03 | 0.145 |
| Loom with Lyra | 3,200 | Subdivision | 0.05 | 14.903 |
| Veil with Anvil | 4,000 | Subdivision | 0.62 | 0.129 |

The largest first-event error was 4.57 ms. The stored curve gave
0.97 and 0.62 parts per million for the Lyra tracker and spin tests.
In the tracker test, power failed at 1,597.61 s and returned at
1,932.62 s. The battery was full at the end of the request.

The [90-day test](../experiments/power/warp.crs) compared one request
with 467 requests that cut across the 128 s intervals. Both runs counted
375,083 losses and 375,083 recoveries. Final charge agreed within
0.00001 J. The test compares counts and the first event of each type.

Precession required 109,532 interval samples because the panel direction
has two angular rates. The Loom case required 57,853 samples. The two
shadows overlapped for 672 s. Test bounds on the two rotation angles
and separate contact times for each disc before integration. Compare
all threshold crossings with the direct time samples. Repeat the fleet
test with those vehicles and include the cost of the mission scheduler.
