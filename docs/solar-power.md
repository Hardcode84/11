<!-- SPDX-License-Identifier: Apache-2.0 -->

# Solar power during time warp

## Flight simulation

See the [player guide](player-guide.md#electrical-power) for part ratings
and controls. Each intact battery keeps its own charge. The batteries
on one body supply the load in proportion to their charge. They receive
surplus energy in proportion to their free capacity. Damage disconnects
the part. Docked vehicles keep separate circuits.

Each [array](../src/render/wings.crs) has 32 rigid plates.
The width of each plate equals the height of the housing.
The plates move out of the housing as one stack during the first 10%
of travel. Then the plates unfold along the span. Opposite arrays
start with their cells facing the same direction. Each array turns
about its radial axis toward the star. During retraction, the array
turns back to its initial angle before the stack enters the housing.
A change of direction during travel keeps the current hinge angle.

Before ignition, only the arrays move. The direction of the star stays
fixed. The game can calculate the new hinge angle for the full frame.
After ignition, a moving array requires individual ticks.
At the start of each tick, multiply the rated power by the
[open fraction of the span](../src/sim/wing_motion.crs).
Use the ideal tracker model for the exposed area. Fixed panels
keep their original orientation on the vehicle.

The air load calculation uses the visible geometry. The contact model
uses one elliptical section along the current span. The mass stays at
the mount. When motion ends, the flight can use a longer interval again.

The [scheduler](../src/game/scheduler.crs) asks each flight for the first
tick of power loss or recovery. It uses the earliest tick for all flights.
If the interval changes, it calculates charge again for the shorter
interval. It applies the change once. A power event ends a batch.
The selected warp rate stays in effect.

For a constant load without panels, divide the charge by the load to
get the time to power loss. For vehicles with panels, use a maximum of
1,000,000 ticks per batch. A longer request uses more batches.
The vehicles share a table of body positions and velocities at 128 s
intervals. Each flight has its own orbit data. Separate tasks calculate
the output of the panels on each flight.

For one physics tick, use the initial positions. For a coast, sample
the orbit and the direction to the star at the middle of each interval.
Use the apparent discs of all bodies between the vehicle and the star.
Reduce the interval near a shadow boundary to 0.25 s or less. If the
battery can become empty in the interval, reduce this limit to 1/128 s.
For three or more partial shadows, count the visible cells on a 64 by
64 grid across the star.

Use the [cycle integral](../src/sim/solar_cycles.crs) for one fixed
panel that rotates about a principal axis. For mixed arrays and
precession, add the output of the panels before you apply the battery
limits. Use a maximum rotation step of 0.25 rad in full light and
0.16 rad near a shadow boundary. Calculate the direction to the star
in vehicle coordinates. Advance the two rotation angles in `f32`.
Calculate the angles again from the clock every 32 steps.

## Flight tests

Run `make test` for the [flight checks](../tests/game/electric.crs).
Over 60 s the charge difference between one batch and 3,600 individual
ticks was 1.209 J for a rotating array of four fixed panels. With
precession it was 0.041 J. For two trackers in a moon orbit it was
0.0054 J. With a 10 W load and 1 J of charge in eclipse, power loss
occurred at tick six. Power returned one tick earlier during warp.
The script test saves the mission at power loss. After a reload, it
checks the two power events and the throttle position.

Run `make experiment-power`. For one worker, run
`./build/power-bench --single-worker --test`. The first four cases
use the [flight scheduler](../experiments/power/live.crs) with 100
assembled vehicles in circular orbits. Each case uses two initial
requests and 20 timed requests. These times include the scheduler
and exclude rendering. The test used eight workers.

| Equipment | Ticks per request | Median (ms) | P95 (ms) |
| --- | ---: | ---: | ---: |
| Batteries only | 1,000,000 | 0.261 | 0.267 |
| Two trackers per vehicle | 100,000 | 1.390 | 1.514 |
| Two trackers per vehicle | 1,000,000 | 11.036 | 11.768 |
| Four fixed panels per vehicle at 0.12 rad/s | 1,000,000 | 14.108 | 14.968 |

The fixed array test took 40.939 ms at P95 when each sample required
the full vehicle attitude. A second run with the new calculation took
14.305 ms at P95. The paired trackers took 12.929 ms at P95 for the
same number of ticks. Both exceed the 1 ms target for power.

The tests below measure the separate [experiment](../experiments/power/run.crs).
The [precision test](#precision-and-battery-events) checks the selected
settings of that experiment. It uses a different shadow search from
the flight simulation.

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

* For a constant direction and distance, [panel power](../src/sim/solar_cycles.crs)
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
at or below 0.65 rad in the initial test. Use the same angle grid if a request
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

## Precision and battery events

Run `make experiment-power-precision`. For one worker, run
`./build/power-precision --single-worker --test`. Use the same build
and worker count for all steps. The [sweep](../experiments/power/precision/run.crs)
changes the sum of the two absolute rotation angles per interval in
full light. The table gives the upper limit for that sum.

The experiment uses **0.50 rad**. The largest step that passed the
precession tests was 0.55 rad. At 0.60 rad, one vehicle had a different event count.
For the long mission, a check of total generation alone would accept
steps up to 1.60 rad.

### Method

Use the middle samples of the adjacent intervals to correct the
integral in full light. For sample positions −2, −1, 0, 1 and 2, the
difference between the polynomial of degree four and the central
quadratic has the form `d(x³ − x) + e(x⁴ − x²)`. The integral of the
difference from −1 to 1 is −4e/15. Add `e(x² − 1)/5` to the quadratic
to give the same integral and keep both end values. Near a possible
power or load crossing, use two half intervals. Use the cubic term
to adjust their middle values in opposite directions. Apply the
charge limits separately on each side of a crossing.

Advance the sine and cosine of each angle in `f32`. Calculate both
angles from elapsed time every 32 intervals. Start each short request
at the same preceding multiple of 32. Integrate only the requested
portion. This keeps the samples equal when the caller splits a request.

For a single host eclipse, use the stored curve between the two
[contact times](../experiments/power/contacts.crs). Use at least 32
intervals for a precessing panel. Limit the angle step to 0.16 rad
in partial shadow. When both bodies can block the star, use both
discs. Permit each limb to move up to 18% of the stellar radius
from the middle to either end of a partial interval. Subdivide near
contact to 1/32 s. Without the separate angle limit, one event in
the long test moved by 22.37 ms.

### Test results

Use the assembled vehicles and separate Loom radii from the mission
test. For the ten precessing probes, [record](../experiments/power/precision/fleet.crs)
each loss and recovery for 700,000 s. Split a request if it contains
two events of the same type. Compare with a 0.08 rad run that calculates
the host shadow from disc geometry. Use 9% and 1/64 s for that run.
Both runs use the same ephemeris and 128 s windows. This comparison
measures the effect of the integration settings. It cannot detect
errors common to both runs.

Require the same event counts, less than one tick (16.67 ms) per
event and less than 0.1% generation error for the selected step.
For each vehicle with equal counts, compare events in time order.
Exclude vehicles with different counts from the time error column.
Report the maximum generation error over all ten vehicles.

Time the full 100-vehicle power calculation with eight workers. Run
three sets of 42 requests at 1,000,000×. Exclude the first two times
in each set. Check the event counts and energy of the ten probes
against the detailed replay after each set. At the selected step,
repeat those checks for the other 90 vehicles.

| Step rad | Max error ppm | Vehicles with different counts | Max time error ms | Median ms | P95 ms |
|---:|---:|---:|---:|---:|---:|
| 0.16 | 0.75 | 0 | 1.80 | 1.405 | 2.152 |
| 0.32 | 1.02 | 0 | 3.44 | 1.094 | 1.804 |
| 0.50 | 4.90 | 0 | 9.02 | 0.958 | 1.678 |
| 0.55 | 5.79 | 0 | 11.21 | 0.929 | 1.669 |
| 0.60 | 8.53 | 1 | 28.44 | 0.909 | 1.671 |
| 0.65 | 10.76 | 1 | 39.07 | 0.891 | 1.654 |
| 1.00 | 71.27 | 3 | 177.48 | 0.861 | 1.563 |
| 1.60 | 681.89 | 4 | 1487.64 | 0.779 | 1.487 |
| 2.00 | 2007.48 | 7 | 2818.81 | 0.747 | 1.428 |

At 0.50 rad, all 14,615 precession events matched. The maximum final charge
difference was 0.289 J for a 36,000 J battery. With the original
quadratic and 0.65 rad step, three vehicles had different counts.
That control took 1.417 ms at the median and 2.569 ms at P95.

With one worker, the 0.50 rad run took 4.967 ms at the median and
9.698 ms at P95. It gave the same counts and maximum errors. A
separate check used the original `f64` geometry and quadratic at
0.04 rad for the ten precessing vehicles. All 14,615 events agreed
within 7.34 ms.

Check all fixed-axis and tracking panels at the selected step.
With linear power between samples, vehicle 81 had the correct count
but its first loss differed by 19.18 ms. Use the same quadratic fit
for all rotating panels during a host eclipse. The 3,657 events on
these 90 vehicles then matched within 2.55 ms. This gives 18,272
events across the fleet.

The short tests use the game orbit and attitude at 1/256 s intervals.
They also check that half-second requests give the same result as one
request to 0.00001 J. These results use the 0.50 rad limit.

| Test | Duration s | Events | Max time error ms | Generation error ppm |
|---|---:|---:|---:|---:|
| Lyra, 2.5 rad/s | 2,400 | 4 | 1.59 | 2.63 |
| Loom, reverse roll and two shadows | 3,200 | 303 | 1.96 | 1.28 |
| First assembled vehicle, 0.25 rad/s | 3,200 | 1 | 2.61 | 0.97 |

### Cost by shadow condition

[Repeat the ten orbits](../experiments/power/precision/cost.crs) with
the same initial spin and an inertia ratio of one for the axial test.
Classify each window at one-second sample points before timing it.
The times include the full window and timer calls. Short contacts
between sample points can escape this classification.

| Condition | Windows | Axial ms | Precession ms |
|---|---:|---:|---:|
| Clear | 33,098 | 11.077 | 56.028 |
| Host covers the star throughout | 14,494 | 1.509 | 1.444 |
| Host contact only | 6,972 | 8.999 | 13.248 |
| Neighbour only | 71 | 1.860 | 1.892 |
| Shadows overlap | 52 | 1.040 | 1.040 |
| Two separate transits | 3 | 0.093 | 0.092 |

With direct disc calculations at each host contact, the precession
column for host contact took 83.896 ms. The stored curve reduced this
time to 13.248 ms. Full light now accounts for most of the difference
between axial rotation and precession.

With the scheduler, power P95 fell from 2.693 to 1.728 ms for separate
radii and from 2.668 to 1.768 ms on one circle. The fast spin stress
test increased from 4.370 to 4.605 ms at 1,000,000×. It took 0.513 ms
at 100,000×. Even a 2 rad step failed the 1 ms target at maximum warp.
The larger rotation step also increased the error in event times.

### Precision limits

Use `f32` for relative light vectors after subtraction, apparent discs,
shared area, contact angles, irradiance, projections, local rotations,
profile interpolation, polynomial coefficients and threshold roots.
Keep the following quantities in `f64`.

* Use the [flight reference frames](precision.md) for the ephemeris,
  orbit, pose and relative position differences. A coordinate of
  10 billion metres has 1,024 m spacing in `f32`. The mission test
  requires agreement with the flight orbit to 0.1 m.
* At 700,000 s the time spacing is 62.5 ms. An angle of 175,000 rad
  has 0.015625 rad spacing. At 0.25 rad/s this is also 62.5 ms.
  Rounding a rate of 0.15 rad/s to `f32` changes the phase after
  700,000 s by 0.00417 rad, equivalent to 27.8 ms. Keep rates, time
  bounds and phase reduction in `f64`. Convert the reduced angles
  before the local trigonometric calculations.
* Keep the energy integral, net charge increments and sums in `f64`.
  Even one 128 s window at 200 W gives 25,600 J. The spacing there is
  0.001953 J. At full charge of 10 Wh it is 0.003906 J. Both exceed
  the 0.00001 J tolerance for split requests. The analytic cycle
  integral must also reproduce 2,000,000,000/π J to 0.0001 J in the
  ten-million-turn test. The spacing at that energy is 64 J.
