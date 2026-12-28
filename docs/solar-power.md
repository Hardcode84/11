<!-- SPDX-License-Identifier: Apache-2.0 -->

# Solar power during time warp

Run `make experiment-power`. For one worker, run
`./build/power-bench --single-worker --test`. The [experiment](../experiments/power/run.crs)
has its own executable. It makes no changes to a flight.

**Decision.** Keep the experiment separate from the game. With eight
workers the mixed fleet meets the 1 ms power budget at 100,000×.
At 1,000,000× its P95 is 4.37 ms. The [mission test](#mission-scheduler)
now advances each request in one batch. At this speed, the power P95
for the two mission tests was 2.67 to 2.69 ms with eight workers.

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

## Precession and two eclipses

Use the [two angles of a symmetric top](../experiments/power/precession.crs).
For an initial spin (x, y, z) and inertia ratio k = Iy / Ix, rotate the
panel about Y at (1 − k)y. Rotate the result about (x, ky, z) at the
magnitude of this vector. Keep the sum of the two absolute angle changes
at or below 0.65 rad per interval. Use the same angle grid if a request
ends inside an interval.

Fit a quadratic to signed power at the start, centre and end. Integrate
only the positive part. On the interval [−1, 1], the sum of the absolute
linear and quadratic coefficients bounds the change from the centre.
Use that bound to skip the search for load crossings if net power keeps
its sign or the battery cannot reach either limit. Otherwise, split at
the roots of the net power curve. Apply the limits in time order.
This method integrates the fitted curve exactly. Its cost still increases
with spin rate and duration.

For [two possible shadows](../experiments/power/eclipse.crs), bound the
angular travel of each disc separately. Skip the shadow calculation
when one disc covers the star for the full interval or both discs stay
clear. In partial shadow, fit a curve to three values of the visible
fraction. Subdivide near contact to 1/64 s. Inside a partial eclipse,
permit a longer interval if each relevant limb moves at most 9% of the
angular radius of the star from the midpoint to either end. These
bounds use the distances and speeds in the Lyra and Loom tests.

The [event check](../experiments/power/timeline.crs) repeats each test
in half-second requests. It checks that each request has at most one
loss and one recovery. Compare each time with direct samples at 1/256 s.
Check counts, final charge and total generation against one long request.
The two shadows overlap for 672.45 s. The last test uses a 0.02 Wh
battery, a 45 W load and the opposite direction of roll.

| Probe | Subdivision ms | Combined ms | Energy error in parts per million | Transitions | Maximum error ms |
|---|---:|---:|---:|---:|---:|
| Lyra precession | 36.543 | 0.232 | 125.62 | 4 | 1.43 |
| Loom tracker | 15.929 | 0.286 | 0.0012 | 2 | 1.45 |
| Loom precession | 25.597 | 0.447 | 117.68 | 303 | 2.55 |

## Mixed fleet

Place 90 probes around Lyra and 10 trackers around Loom. Use radii
from 250 to 322 km at Loom. Start the timed requests at 1,997,340 s.
In the second and third tests, give ten Lyra probes a spin of 0.34 to
2.5 rad/s and an inertia ratio of 0.22. Use the same 700,000 s span
at both warp settings. At 100,000×, use 20 warm-up requests and 400
timed requests. The [fleet test](../experiments/power/warp.crs) checks
one probe at each body against an independent request with its own
ephemeris.

| Workers | Warp | Precessing probes | Median ms | P95 ms | Outages |
|---:|---:|---:|---:|---:|---:|
| 8 | 1,000,000× | 0 | 0.846 | 2.110 | 4,985 |
| 8 | 1,000,000× | 10 | 2.701 | 4.370 | 12,027 |
| 8 | 100,000× | 10 | 0.296 | 0.361 | 12,027 |
| 1 | 1,000,000× | 0 | 4.751 | 13.196 | 4,985 |
| 1 | 1,000,000× | 10 | 13.134 | 21.621 | 12,027 |
| 1 | 100,000× | 10 | 1.345 | 1.534 | 12,027 |

### Mission scheduler

The [mission test](../experiments/power/mission.crs) uses 100 separate
flights. Each vehicle has a capsule, a tank and an engine. At the spin
rates in the table, 54 vehicles fail the structural check for free
rotation. Reduce all spin rates to one tenth for this test. Use the
inertia of each assembled vehicle. Switch off attitude control.
Advance 42 consecutive requests of one million ticks each. Run the
test again with all ten Loom vehicles on one circle of radius 250 km.
Use 0.6 rad between successive starting positions in both tests. Call
the power calculation after each flight batch. The batteries have no
effect on flight controls.

Before the change, the first batch advanced 1,995 ticks. This matched
the shortest initial [clearance](../src/sim/solar.crs) for the 45 Loom
pairs. The [traffic check](../src/sim/traffic.crs) used the current gap,
relative speed and an acceleration bound. The [scheduler](../src/game/scheduler.crs)
applied the shortest interval to all flights. Each new batch checked
4,950 pairs again and started 100 new power tasks.

The [parking check](mission-audit.md#parking-orbits-around-other-bodies)
can now prove separation for the full request. These measurements use
the same initial million ticks and eight workers.

| Loom orbits | Check | Batches | Scheduler ms | Power ms | Total ms |
|---|---|---:|---:|---:|---:|
| Separate radii | Closing speed and acceleration | 1,329 | 350.172 | 41.195 | 391.367 |
| Separate radii | Radial gap | 1 | 0.260 | 1.466 | 1.726 |
| One circle | Radial gap only | 506 | 123.830 | 26.525 | 150.355 |
| One circle | Radial gap and separation rate | 1 | 0.284 | 1.388 | 1.672 |

In the first trial with one worker, the 1,329 batches took 311.322 ms
for the scheduler and 39.153 ms for power. One power call for the same
interval took 7.514 ms.

For the longer test, require one batch per request. Exclude the first
two requests from the timing statistics. Measure each total directly.
The game tests ran on the same machine during these measurements.

| Loom orbits | Workers | Scheduler median ms | P95 ms | Power median ms | P95 ms | Total median ms | P95 ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Separate radii | 8 | 0.250 | 0.271 | 1.436 | 2.693 | 1.687 | 2.946 |
| One circle | 8 | 0.251 | 0.264 | 1.446 | 2.668 | 1.697 | 2.919 |
| Separate radii | 1 | 0.256 | 0.302 | 8.150 | 18.930 | 8.427 | 19.252 |
| One circle | 1 | 0.257 | 0.283 | 8.186 | 16.771 | 8.442 | 17.027 |

After 700,000 s, compare the end position with the circular orbit to
0.1 m and the panel normal with the flight attitude to 0.000001 in
vector length. For every vehicle, compare all 42 requests with one
continuous power calculation. Require equal loss and recovery counts.
Require the first loss and recovery times to agree to one tick.
Check final charge and total generation to 0.001 J.

Compare the cost of the power calls with eight workers. Include the
two initial requests in both totals.

| Loom orbits | One call ms | 42 calls ms | Samples in one call | Samples in 42 calls |
|---|---:|---:|---:|---:|
| Separate radii | 61.493 | 67.946 | 8,800,772 | 8,809,130 |
| One circle | 62.942 | 68.222 | 8,803,060 | 8,812,006 |

The request boundaries added at most 0.102% to the sample count.
Even one continuous calculation exceeded the 42 ms budget for this
interval. Do not add a cache for these boundaries.

### Panel cost by group

The [serial replay](../experiments/power/host.crs) uses the same
ephemeris and initial charges as the continuous calculation. Run each
panel task once on the calling thread. Exclude ephemeris preparation
and task scheduling. Check that the sample count, final charge and
total generation match the parallel result exactly.

| Group | Vehicles | Separate radii ms | One circle ms |
|---|---:|---:|---:|
| Lyra trackers | 40 | 76.395 | 76.850 |
| Loom trackers | 10 | 22.543 | 24.791 |
| Lyra precession | 10 | 169.333 | 170.540 |
| Lyra axial spin | 40 | 117.191 | 117.948 |

The ten vehicles with precession used 44% of the serial time in
both tests. This includes all shadow calculations for these vehicles.
To isolate the cost of precession, repeat the same ten orbits with
fixed spin axes. Compare the time in full light with the time in
partial shadow.
