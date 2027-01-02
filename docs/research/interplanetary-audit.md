<!-- SPDX-License-Identifier: Apache-2.0 -->

# Interplanetary flight audit

[Research record](README.md) · Results apply to the test conditions in this report.

This audit compares game revision `d695bc1` with revision `342fcfe` of
`orbital-analysis`. The study file names below refer to that revision.
The [flight design](../flight-design.md) gives the intended behavior.

The measurements below use the catalogue at the time of the audit.
To repeat the Pip transfer, use that revision. In the current catalogue,
Pip orbits Flint. The [live transfer test](../../tests/game/live_solar.crs)
now uses Loom for the flight from Lyra.

## Stellar L1 and L2

The [catalogue forecast](../flight-design.md#stellar-l1-and-l2) now has two stellar points for each of the seven planetary systems. Use `make bench-stellar` to repeat the parking and transfer tests. The table gives median CPU times for seven runs on one core of a Threadripper PRO 7995WX. Each run includes 512 independent 90-day parking forecasts and 20 repetitions of the [Reed transfer](../../tests/forecast/vesper.crs). The transfer column gives the mean per flight in each run. Both versions used zero force evaluations for parking. The test excludes encounter searches and rendering.

| Gravity law | 512 parking forecasts | One transfer | Transfer force evaluations |
| --- | ---: | ---: | ---: |
| Single transition at `2622394` | 0.513 ms | 3.141 ms | 7,776 |
| Stellar L1 and L2 | 0.516 ms | 3.395 ms | 10,496 |

At Lyra L1, the separation from the predicted point after one day decreased from 1,703 km to less than 1 mm. With a 600 s limit on all integration steps, the same new gravity law gave the same three system crossing times within 1 µs. The final positions agreed within 1 mm.

For a check on the region size, use the same 2,600,000 s trajectory. It spends 384,531 s inside planetary regions. Replace each moving sphere with a complete radial band of the same half-width for this count. The path leaves the Lyra band at 797,018 s. It enters the Reed band at 2,161,395 s and leaves at 2,480,051 s. This increases the time inside the regions from 14.8% to 42.9% of the flight. The count uses the original path. A change to the gravity law in those bands would require a new flight calculation.

## Results after repair at the time of the audit

The original repairs kept the gravity law of the audit. Run `make test` to check the forecast and
the game with the default pools. Use `make bench-planning`
to measure the cost of a new forecast and the cost to extend it.

| Test | Result |
| --- | --- |
| [Spent stages](../../tests/game/stage_clock.crs) | Both mounts break with the core engine off or at full thrust. A near miss permits warp again. |
| [Atmospheric entry](../../tests/game/solar_contacts.crs) | Both Reed approaches give 1,200 m/s at 5 ms. Two ships in different frames collide at 300 m/s after 3.33 ms. The same parts collide after a reload at normal speed. |
| [Stellar impact](../../tests/game/solar_contacts.crs) | With either throttle setting, the lost vessel stays at the surface after a reload. The other ship keeps its orbit and clock. |
| [Solar chart](../../tests/game/solar.crs) | A 30-day request gives 113 points to Pip. The line stays more than 666 km from the final centre of Lyra. Contact occurs at 9,664.598 s for all four durations. |
| [Eccentric L1](../../tests/forecast/clearance.crs) | An exact start follows Echo L1 for 1,000,000 s with zero force evaluations. A 10 µm offset still gives a drift alarm. |
| [Tangency](../../tests/forecast/clearance.crs) | The tangent and a 1 m miss give no entry. A 1 m penetration gives an entry. |
| [Parking](../../tests/forecast/clearance.crs) | The ship enters the planetary region at 510,029,358.816688 s. A deadline one clock unit before entry gives the same next event. |
| [Narrow transition](../../tests/forecast/clearance.crs) | The radial exit speed is 999.602781926 m/s. The radial, oblique and inward tests agree with the 1 µs and 5 µs step limits to within 0.0000001 m/s. |
| [Fleet](../../tests/forecast/clearance.crs) | Surface contact and the encounter alarm both occur at time zero. Each event occurs once. |
| [Co-orbital search](../../tests/forecast/clearance.crs) | The one-hour search takes one interval for eccentricities 0, 1e-14, 1e-10 and 0.1. |

For the narrow transition, use the integrated displacement to calculate
the velocity between samples. If you subtract the two rounded positions,
the velocity error can increase as the step gets shorter.

## Flight and timing checks

Start with the [Pip transfer](../../tests/game/live_solar.crs). Use full thrust
for one, two or three ticks. At each cutoff, use the measured state for
the chart and the script. Advance the flight by 9,500 s. The position
differences were less than 0.1 mm. The velocity differences were less
than 0.000001 m/s.

One frame at 60 Hz takes 16.67 ms. The display test used a 1,440 × 960
Weston display without a physical monitor. It measured the time between
game frames. With the frame rate limit on, both GPUs averaged 60 FPS
on the pad, during ascent, on the map near Pip and during repeated
30-day chart requests. The test excluded loading and scene changes.

For the impact test, load the two Reed vessels at heights of 16 m and
8 m above the atmosphere. Draw ten frames before the first tick. Measure
from the start of that tick to the next frame after presentation.
Repeat ten times on each GPU. With the frame rate limit off, the longest
impact frame took 14.88 ms on the Radeon PRO W7900 and 13.84 ms on the
Arc Pro B60. The separate setup frame took 56 to 69 ms. It included
vehicle construction and a mission save and reload.

On one worker, the [planning test](../../benchmarks/fleet/planning.crs)
took 10.48 ms to predict a 30-day transfer and 0.033 ms to extend it to
90 days. The [full fleet test](../../benchmarks/fleet/stream.crs) took
1.99 s to collect all 65,514 events for 512 vessels over 90 days. It
gave the same events with five successive deadlines. Keep this complete
search outside the frame loop.

## Original results at `d695bc1`

The rest of this report gives the original measurements and the checks
for each failure. The code links open the current files.

- `make test-forecast check-layers` passed. The forecast tests ran with one
  and two workers. The [solar chart](../../tests/game/solar.crs) and
  [live transfer](../../tests/game/live_solar.crs) checks also passed. They
  include script prediction, a save and reload, single ticks and warp to Pip.
- The [solar forecast](../../src/forecast/transfer.crs) supplies the coast for
  [live flight](../../src/forecast/live.crs), the
  [F8 chart](../../src/forecast/system.crs) and
  [script queries](../../src/game/script_plan.crs). The chart and script can
  apply impulses. The [maneuver planner](../../src/game/route.crs) and
  [node queries](../../src/game/node_events.crs) use the same forecast with
  [finite thrust](../../src/game/burn_prediction.crs). The
  [standalone fleet search](../../src/forecast/host/fleet.crs) and the
  [live mission scheduler](../../src/game/scheduler.crs) use different checks
  for encounters. Test both paths.
- The [gravity field](../../src/forecast/region.crs) includes the acceleration
  of the moving origin and the radial derivative of the transition weight.
  This agrees with `system-proof.md`, section 1. Outside all planetary
  regions only the star attracts the ship. This changes transfer windows
  and removes isolated stellar L4 and L5 points. The extra regions in
  `trojan.md` would change the field.
- The five transfers in `system.md` use a planar system with circular
  orbits. Its fleet proof restricts the initial orbits. Use these
  timing results and error limits only for the study cases.
  Use the first event under the selected law as the test in
  `requirements.md`. Compare with Newtonian gravity separately.

The following results come from additional Crust tests with the game
fixtures and from the [forecast client](../forecast.md). Run `make forecast`
before the command line tests. All reported times are simulation times
unless the text specifies wall time.

## Live flight

### Spent stages can pass through each other

Use the burnout sequence in [the stage test](../../tests/game/stage_clock.crs).
Stop the core engine. Put the core on a circular orbit at a radius of
700 km. Put the two spent stages at `(±75, r, 0)` m with velocities
`(∓3000, 0, 0)` m/s. Call `scheduledAdvance` twice with a limit of
1,000 ticks. Each call advances one tick.

| Radius r | Core engine | Recorded impacts | Bodies after two ticks |
| ---: | --- | ---: | ---: |
| 690 km | Off | 2 | 5 |
| 1,716 km | Off | 0 | 3 |
| 1,716 km | Full thrust | 2 | 5 |

For the second tick, [watchPair](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/encounters.crs#L254)
gives zero full ticks of clearance and no scheduled approach.
[prepareBatch](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/step.crs#L627) selects a physical tick.
[searchLocal](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/native/encounters.crs#L333) skips the collision
search because [canJump](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/coast.crs#L169) still returns true.
Thrust on the distant core changes that decision.

Skip the search only if the clearance covers the full interval.
Require the same first impact with both core settings. This tests the
clock rule in `gameplay.md`, section “Separate the map from the clock”.

### A ship can miss another ship before atmospheric entry

Use [setUpTraffic](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/tests/game/traffic.crs#L62). Put both ships on
the positive x axis of Reed with identity attitudes. Start the first
16 m above the atmosphere with an inward speed of 1,200 m/s. Keep the
second at rest 8 m above the atmosphere. Use mission coordinates for
both ships. Advance one tick.

- At these heights the game reports no impact. The first ship ends
  4.001 m below the boundary.
- Move both ships 100 m outward. The first impact occurs at 5.000 ms.
  The original ship would reach the atmosphere at approximately 13.33 ms.

[trialBody](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/sweep.crs#L87) requests positions inside the
tick. When contact is pending, [sampleCenter](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/coast.crs#L114)
returns the final contact state for every positive sample time.
The sweep loses the incoming path. The
[traffic check](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/traffic.crs#L74) and
[contact queue](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/native/encounters.crs#L270) also exclude pairs
in different frames.

Evaluate the incoming path up to the exact crossing. Split the step
there. Compare both hulls in one frame on each side. Check the first
impact time before and after the change of frame. See `gameplay.md`,
lines 54–58, on continuous flight segments.

A diagnostic build required positive clearance before a jump and
allowed samples before contact on the entry tick. The two stages
then produced two impacts and five bodies. The Reed impact occurred
at 5.00014 ms. Its reported speed was 1,177 m/s compared with
1,200 m/s in the control. [liveOutput](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/live.crs#L49)
sets gravity to zero at contact. Use continuous samples from the
incoming trajectory and check velocity separately. The diagnostic
changes are outside the game source.

### A stellar impact can produce a save that fails to load

Use [checkWorldEntry](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/tests/game/worlds.crs#L142) with Vesper, the
positive x axis and an inward speed of 110 km/s. Start 100 m above
the surface. Advance one tick, save the mission and load it.

| Initial height | Throttle | Final height | Load result |
| ---: | --- | ---: | --- |
| 1,200 m | Zero | −633.35 m | Success |
| 100 m | Zero | −1,733.36 m | `INVALID LOCAL FRAME` |
| 100 m | Full | −1,733.35 m | `INVALID LOCAL FRAME` |

All three saves succeed. [syncLocal](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/sim/solar.crs#L110) stops
the ship at the end of the tick after it has passed the surface.
[saveSurface](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/storage/physics.crs#L47) rejects a depth greater
than 1,000 m plus the hull radius of 5.42 m on load.

For each type of propulsion, stop at first surface contact on a body
without solid terrain. Save that terminal state. Keep the load check.
Repeat with a second ship still in flight. Compare the next event and
the mission clock across reload as specified in `requirements.md`.

## Chart and forecast with Vesper

### A longer preview can draw a path through Lyra

Use `pipDeparture` from the audit revision at time zero. Open
F8 and select Pip. Measure the minimum distance from the centre of
Lyra at the last plotted time to the line segments in the chart data.
Lyra has a radius of 600 km. This measurement checks the line that
the chart draws. It is separate from the physical closest approach.

| Requested duration | Plot points | Minimum distance |
| ---: | ---: | ---: |
| 3 hours | 231 | 665 km |
| 1 day | 30 | 603 km |
| 5 days | 7 | 366 km |
| 30 days | 2 | 19 km |

All four runs reach the terrain limit of Pip at 9,664.598 s.
[solarAdvance](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/vesper.crs#L168) divides the requested
duration into 256 equal intervals. At 30 days the first interval exceeds
the entire flight. [chartTrail](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/ui/solar.crs#L159) draws a
straight line from departure to contact.

Retain the event times and sample the actual interval to contact.
Subdivide curved sections until the line error is below a specified
display tolerance. Check that extending the deadline past contact
preserves the visible approach. See `gameplay.md`, lines 20–28.

### An exact eccentric L1 start gives a false drift alarm

Build the Vesper catalogue. Select system 5, Wisp and Echo. Use
[prepareLagrange](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/coast.crs#L50) for moon 1, point 1
at time zero with zero relative velocity. Monitor drift for 1,000,000 s.

| Initial x offset | Alarm distance | First alarm |
| ---: | ---: | ---: |
| 0 | 1 m | 318,784.256 s |
| 0 | 2 km | 455,970.890 s |
| 10 µm | 2 km | 290,007.574 s |

For this isolated pair, the exact L1 solution moves with the line
between the bodies. Its minimum distances from Wisp and Echo are
5,244 km and 696 km. Both exceed the outer correction radii of
1,500 km and 360 km. Thus the scaling argument in
`ephemeris-proof.md`, line 140, applies at all phases.

The [coast initializer](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/coast.crs#L79) preserves an
exact start only for a circular orbit. Numerical error grows at L1.
For an explicit zero offset, verify clearance for the entire orbit of
the isolated pair. Then evaluate the moving solution at each sample.
Continue to integrate the 10 µm offset and arbitrary flight states.

For systems with several moons, retain the term **nominal point**.
At time zero the nominal Kiln L1 is 1,131 km from Kiln, inside its
1,500 km correction radius. The correction there is 10.36% of Kiln
gravity. The 1.652% figure in `potential.md` applies to the study pair.

### A grazing flight gives two false region changes

```sh
build/forecast --system --ship 2800000 0 1000 6465000000 0 0 0 -8616.608362643276 0 3579728
```

The client reports entry into the Lyra system at 3,579,726.320680539 s
and exit 190.518 µs later. The initial radial speed is zero. For the
binary64 input, `v²r − μ` is positive by approximately 103 m³/s².
The initial radius of 6,465,000 km is the minimum radius. The Lyra
system centre stays at 6,400,000 km. Its region radius is 65,000 km.
The ship cannot enter the region.

[regionGap and firstEntry](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/stellar.crs#L8) use the
sign of a rounded distance difference. Refine uncertain signs from the
original SI state. Distinguish a touch from an inward crossing. If
the sign remains uncertain, stop at the last clear time. Test both
sides of the tangent. See `events.md`, lines 75–87.

## Custom systems and the standalone fleet

### A parking decision can hide a planetary encounter

```sh
build/forecast --workers 1 --star 3215954239200000 1000000 \
  --planet 87913200000 2.0319860769479856 0 0 3e12 600000 1560000 3480000 60000001 \
  --ship 0 0 1000 1200000 0 0 0 -73211 0 510029415.7934771
```

The client returns `Reached` with `parked_body=0` and
`stellar_intervals=0`. Its final position is **0.979 m inside** the
planetary region. The parking orbit itself gives a check. The initial
radius is 1,200,000 m. The exact apoapsis radius is
`1,200,000 × 73,211 = 87,853,200,000` m. At the requested time the
planet is on the same side of the star at 87,913,200,000 m. The
difference is 60,000,000 m. The region extends 1 m farther.

[stellarParking](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/parking.crs#L22) subtracts two
nearly equal terms in `v² − 2μ/r`. Its margin on the subsequent radial
test excludes the error in this subtraction.
[parkedState](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/parking.crs#L51) constructs the orbit
again in SI units. [advancePath](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/transfer.crs#L134)
then skips every region check.

Use one orbit for the decision and the sample. Include the error from
unit conversion and energy subtraction in the radial bounds. Refine
the bounds or search for the first entry if clearance is uncertain.
Check that a parked state stays outside every forbidden radius.
See `events.md`, lines 75–87, and `ephemeris-proof.md`, section 4.

### The integrator can skip a narrow change of gravity

```sh
build/forecast --star 3.06e18 1000000 \
  --planet 3.6e9 0 0 0 2764086666.666667 10000 1560000 3480000 3480001 \
  --ship 0 1 6000 0 0 3479999 0 0 1000 0.01
```

The [world builder](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/world.crs#L51) accepts this 1 m
transition. Change only the maximum step in
[stepLimit](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/dop853.crs#L164) and compare the z velocity
at `SystemExit`.

| Maximum step | Exit velocity in m/s |
| ---: | ---: |
| 600 s | 999.999999539 |
| 10 µs | 999.602784101 |
| 5 µs | 999.602786195 |

The step limit accounts for body corrections. It omits the transition
from the local system to stellar gravity. A step can miss the force
from the [weight derivative](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/region.crs#L86) inside
that interval. See the term with `w′` in `system-proof.md`, section 1.
Limit travel near both ends of the transition. Check convergence in
both directions and at an angle to the boundary. The 0.397 m/s
difference applies to this custom system.

### Initial surface contact can hide a fleet alarm

```sh
build/forecast --workers 1 --star 1e12 1000000 --fleet 10 \
  --ship 0 0 1000 1000000 0 0 10 0 0 \
  --ship 0 0 1000 1000005 0 0 20 0 0 1
```

The ships start 5 m apart with a 10 m alarm. The client reports
`StarSurface` and `Reached` only. Move the first ship 1 m outward.
The client then reports `EncounterBegin` at time zero.

The [fleet index](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/host/fleet.crs#L196) drops an
initial path that ends immediately at a surface.
[overlapKey](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/fleet.crs#L98) also excludes a point
paired with an interval of positive duration. Keep the initial states
through the first pair check. Test a point against a point and against
an interval with deadlines of zero and one second. Deliver all events
at time zero in the [specified order](../flight-design.md) before
`Reached`. This applies the simultaneous event rule in `requirements.md`.

### A small eccentricity can increase search time sharply

```sh
for e in 0 1e-10
do
  time build/forecast --workers 1 --star 3.06e16 1000000 \
    --planet 3.6e9 0.016666859851717071 0 0 3e12 600000 1560000 3480000 60000000 \
    --ecc "$e" --ship 0 0 1000 3.6e9 0 0 0 2915.47594742265 0 3600
done
```

The circular case uses one interval. At eccentricity `1e-10` the
client checks 3,261 intervals in 60 s of flight, 32,610 in 600 s and
195,655 in one hour. Median wall time for the one-hour query increased
from 0.8 ms to 860 ms in three runs including startup. Both cases
report the same final ship state. The interval count is the repeatable
measure for this close approach.

[rotatingClear](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/stellar.crs#L34) disables the rotating
frame check for every nonzero planetary eccentricity. The inertial
speed bound includes the motion of the separation vector as it turns.
Use the [residual speeds](https://github.com/Hardcode84/11/blob/d695bc1907f3d277e60a7f99dbab709d4612e0f5/src/forecast/core/sweep.crs#L48) of both
ellipses in one rotating frame. Include rounding error. Compare the
interval counts and first events for circular, nearly circular and
eccentric orbits. See `events.md`, lines 75–87.

## Acceptance checks

1. Repeat the two collision tests with single ticks and warp. Require
   the same first contact, time and relative velocity. Save before the
   tick and compare after reload.
2. Repeat each region crossing with one deadline and with deadlines
   on both sides of the event. Compare the order, body, time, position
   and velocity. Return the last clear time if a crossing is uncertain.
3. Compare the F8 path, a script coast and live flight from the same
   measured cutoff. Change the cutoff by one tick in each direction.
   Compare each prediction with its own flight. In `system.md` a change
   of one tick turns an impact into a flyby.
4. Measure the first query after a burn separately from a later sample
   of the same coast. Report the work for the first event and the cost
   to display the path separately. See `editor.md` and `requirements.md`.
