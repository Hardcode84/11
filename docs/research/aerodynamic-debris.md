<!-- SPDX-License-Identifier: Apache-2.0 -->

# Air loads after separation

[Research record](README.md) · Results apply to the test conditions in this report.

Run `make bench-aero`. Read the output between "Wind trials" and
"Wind trials complete". Use the [flight test](../aerodynamic-flight.md)
for the processor, compiler and timing procedure. The game and the benchmark
use the same pressure and debris calculations.

## Test conditions

1. Give the standard rocket a transverse speed of 900 m/s at 1 km.
   Let the structural solver break the mounts.
2. In a separate test, assemble a stack with 100 or 1,000 parts.
   Include cylindrical spacers of mass 1 kg, radius 1 m and length
   0.125 m. Set the velocity to (20, 130, −50) m/s and the angular
   velocity to (0.1, 0.2, 0.3) rad/s. Release all mounts at once.
3. For each fully separated stack, measure the first force
   calculation. Repeat it 20 times without a change of state. Measure
   the first complete tick separately. Exclude the force tests from
   the count of projections in that tick.
4. Repeat the first tick with the last three parts still attached.
   For a separate load test, put 256 or 1,000 detached parts on a
   vertical line at 1 km. For part number i, set the height offset
   to 0.05 i mm and the upward speed to (1 − 0.001 i) m/s. Set the
   angular velocity to zero.
5. Measure the next 60 ticks for the standard rocket, both fully
   separated stacks and all 1,000-part tests. Start with zero
   delay. After each tick, add its duration and subtract 1/60 s.
   Set negative delay to zero.

## Force calculation

Use a [task per detached part](../../src/aero/native/loose.crs) when
the part is the only member of its body. Keep all meshes of the
part in one image. Use one output slot for the force and moment.
Each worker reuses its own buffers for transformed geometry and
the image. The tasks read the same mesh catalog. Keep the 304² budget for the primary body
and all assemblies.

Calculate the pressure on each active part once per physics tick.
Use the tick duration for the impulse limit. If a body breaks apart
during the tick, the fragments start with the motion at separation.
Project each fragment separately on the next tick.

For a body with one part, [limit the air impulse](../../src/aero/wind.crs)
for translation and rotation together. A long array can have a large
moment about its mount and a small moment of inertia. A limit on the
linear impulse alone can let the array gain energy on each step.

Use body coordinates. Let F be the air force and T the air moment
about the centre of mass. Let v be the velocity relative to the air,
ω the angular velocity, m the mass, I the inertia tensor and h the
step duration. Calculate two quantities.

- D = −(v · F + ω · T) is the rate of energy loss.
- Q = |F|² / m + T · (I⁻¹ T) includes linear and angular acceleration.

If D is zero or negative, apply no air impulse. Otherwise, set
s = D / (D + h Q). For positive linear momentum P = m |v|, also
limit s to P / (P + h |F|). Multiply the force and moment by s.
For a single impulse at the initial attitude, the change in kinetic
energy is −h s D + (h s)² Q / 2. Thus the impulse can only remove
energy. For pure quadratic drag opposite the velocity with zero
moment, this gives the exact speed at the end of the step.
In the 1,000-part test, the largest opposing impulse was 59.7% of P.

Separate the [mixed vehicle](../../experiments/aero/vehicles.crs).
Test 13 directions from 0° to 180° at 140 m/s. At 304², the
individual tasks reproduced the force and moment of the full
calculation exactly. For each direction, divide the sum of force
errors by the sum of reference air force magnitudes. Divide the
sum of moment errors by the sum of each reference force magnitude
times its part radius bound. Use limits of 2% and 1%, respectively.

| Pixel budget | Maximum force error | Maximum scaled moment error |
| --- | ---: | ---: |
| 32² | 2.45% | 0.72% |
| 40² | 1.80% | 0.52% |
| 48² | 1.01% | 0.43% |

Use 40² for the detached parts. The regular test checks this budget.
To repeat the comparison, set the test grid in `looseAccuracy` to
32² or 48². The 32² grid fails the force criterion.
The errors are sums across parts.
They give no bound for an individual part.

## Contact search

The original 1,000-part mesh test took 98.2 ms per force calculation
and 31.7 s for the first tick. Each impact started another search
and another calculation of the loads. Parallel projections and reuse
reduced the force time to 6.3 ms at 48². The first tick still took
15.5 s.

Use the [debris search](../../src/native/debris_host.crs) after
the solver uses its contact budget. All bodies must share a local
frame. A body can have one or more parts. It must be at rest on
the ground or have a full tick of local motion left. This includes
bodies in contact with the ground. Use the standard search for
orbital thrust, partial steps and motion after an impact.

1. Compare two axes. Use the coordinate axis with the largest spread
   of part centres and the longitudinal axis of the middle part in
   the list. For each axis, sum the absolute distances from the middle
   centre along that axis. Divide by the sum of the projected hull
   radii. Select the axis with the larger ratio. Use the coordinate
   axis for a tie. Subtract a common velocity and acceleration along
   the selected axis. Include the
   rotation of each part in its interval. Test pairs with overlapping
   intervals. Skip pairs on the same body and pairs at rest.
2. For N parts, permit 16 N interval comparisons and at most
   max(1,024, 4 N) pairs. If the search needs more, discard the list
   before starting the contact tasks. Repeat the search with the
   [3D tree](../../src/native/debris_tree.crs).
3. Start one task per pair. Use the standard contact test for parts
   near the ground. Skip pairs that already transmit support loads.
   For parts in free flight, compare relative travel with the overlap
   allowance of both parts. If it is within both limits, test contact
   at the end of the tick.
   Do the same if both bodies have a motion limit. Otherwise, use
   the flight traffic test to find crossings during the tick.
4. Sort impacts by time and then by part indices. Accept a pair
   only if both bodies are free. Advance each body to its first
   accepted impact. Apply impulses in order. Record the time of each
   mount failure. Release the broken mounts together. Calculate new
   loads for the time left on each body.

## Ground contact

Apply the support loads before the search. If the first ground
contact can change the motion of a nearby pair, advance to that
contact. Use the velocity after the ground impulse to find the next
impact. For an isolated body, limit travel to the surface plus the
support clearance. After a collision, apply the smaller travel
factor to both bodies for the remaining motion.

Connect the members of each support group. Connect each accepted
pair of bodies. For each connected set, find the earliest impact.
Advance all members of that set to this time. Apply the impulses
at this time. Repeat the search for the remaining motion. Start
each pair test at or after the times of both bodies. Exclude bodies
that already received an impact.

Keep the strongest impulse in the impact report. Record a collision
of the primary body even if another impact has a larger impulse.
For each broken mount, add the time of its body in the tick to the
start time of the tick. Put these events in the flight log in time
order.

The [ground tests](../../experiments/aero/ground_debris.crs) include a
free crossing during an impact on a stack. Check that the members
of the stack reach the same impact time. In a separate test, fire
two discs from opposite sides at different members of one stack.
Check that both projectiles transfer momentum. Drop two other discs
at 40 m/s. Repeat with the upper disc at 30 m/s. Use both the
standard and raster air loads. Check for an impulse and measure the
clearance between the discs and above the pad.

The [impact tests](../../experiments/aero/contact_checks.crs) include
two impacts on one stack and an independent impact on a motor.
Change the release height to make the capsule collision occur
before and after the motor impact. Check the order of the entries.
In a separate test, break a mount on a supported motor. Compare
the time in the log with the time of the failure.

The terrain near the launch site is a mixture of local hills and
the surrounding terrain. To bound the height, use the maximum
hill height and the larger of the two height limits. Use the
mixture ratio at the maximum distance from the launch site in
the swept region. The [terrain test](../../tests/game/terrain.crs)
compares this limit with the surface triangles in 16 directions.

## Search in a dense cloud

Use the swept bounds in the local frame. Split each box at
the median part centre along the longest axis. For each part,
search its own branch first. Visit at most 64 nodes and add at
most four new pairs. Skip pairs already in the list. At each
leaf, compare the projected extents along the three axes.

A pair can be absent from the list only if both searches stopped
early. Use the remaining visits from the 64 N tree budget to find
such pairs. Skip parts with complete searches, pairs already in
the queue and parts with separate swept bounds. If the budget
ends before the check is complete, limit motion in the affected
set. The interval and tree searches together permit at most 80 N
visits. This count excludes the sort and tree construction.
Storage is linear in N. The queue holds at least 1,024 pairs.

Connect bodies through queued pairs and support links. If a pair
can be missing, limit motion in each affected set. Use one travel
factor for the set. Limit translation and rotation together to half
the smallest overlap allowance. Keep a stricter ground limit if
applicable. Use the full time interval for velocity and spin updates.
The combined travel of a missing pair before the first impact is
at most one overlap allowance. A dense cloud can keep the motion
limit for many ticks.

The [contact tests](../../experiments/aero/crowd.crs) check these cases.

- A projectile at 500 m/s breaks the mount of the tank that it hits.
  The other mount stays intact through the next tick.
- At 1,200 m/s the other mount fails under continuous load at the start
  of the next tick. Check both times in the flight log.
- A falling part wakes a body at rest on the pad.
- All 1,600 parts on a grid with 10 m spacing keep full motion.
- A spacer at 1,500 m/s hits a motor even if the search for the
  spacer stops early. All other parts complete their searches.
- Repeat with a second projectile at 3,500 m/s and a separate
  target. Both projectiles must hit their targets in the first tick.
- Two discs move apart near a grid of 91 spacers. Repeat the test
  with a closer, more compact grid. The distance between the discs
  must increase in both tests.
- Two parts approach the same target near a dense cloud. The earlier
  impact has the larger part indices and must take priority.

A separate crossing test sends two pairs of thin parts through each
other at 180 m/s relative speed. A third pair moves apart. Check for
two impacts inside the tick and one tick of elapsed time.

## Results with eight workers

| Test | First tick, ms | Projections | Next 60 median, ms | 95th percentile, ms | Maximum, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Standard rocket, nine bodies | 5.65 | 58 | 0.41 | 5.78 | 6.17 |
| 100 separate parts | 0.95 | 104 | 2.19 | 3.16 | 3.66 |
| 1,000 separate parts | 8.55 | 1,004 | 13.09 | 14.91 | 15.23 |
| 1,000 parts, three still attached | 9.18 | 1,000 | 13.05 | 14.91 | 14.94 |
| 1,000 overlapping parts | 11.37 | 1,000 | 13.12 | 13.55 | 14.04 |

With 1,000 separate parts, the first force calculation took 5.39 ms.
The median was 4.73 ms. The first tick had 356 impacts. With three
parts still attached, the previous search took 20.17 s for the
first tick. It made 2,058 projections and found 365 impacts. The
new search found 355 impacts. The two searches use different tests
for small relative motion and can give different impact counts.

With 256 overlapping parts, the first tick decreased from 41.98 ms
to 3.11 ms. The pair count decreased from 32,640 to 1,024. Both
runs had 127 impacts. With 1,000 overlapping parts, the first tick
used 4,000 pairs and limited motion on 843 bodies. The limit applied
on all 60 subsequent ticks for a total of 59,891 body steps. All
other 60-tick tests in the table kept full motion.

With one worker, the 95th percentile for the three 1,000-part
tests was 99.23 ms, 98.17 ms and 74.59 ms in table order. With
eight workers, no delay accumulated in these runs. The tests
exclude rendering.

## Ground contact measurements

Use the same eight workers. For the grid test, put 1,024 separate
parts at 1 km in 32 rows of 32. Use 10 m spacing and an upward
speed of 10 m/s. For the capsule tests, repeat the release with
three parts still attached. Put the capsule at rest on the pad
before the first tick. Let it settle under load. For the support
test, put 1,024 separate spacers on the pad in 32 rows of 32.
Use 2.5 m spacing and leave gaps for the tower and barriers.
Keep the other four parts in flight.

| Test | Previous first tick, ms | First tick, ms | Impacts | Motion limits from the debris search |
| --- | ---: | ---: | ---: | ---: |
| Grid at 1 km | 255.52 | 5.11 | 0 | 0 |
| Grid on pad | 21.90 | 10.04 | 0 | 0 |
| 100 parts with capsule on pad | 202.37 | 1.46 | 22 | 0 |
| 1,000 parts with capsule on pad | No measurement | 9.07 | 355 | 0 |

At 1 km, the previous height limit included the full
height of the surrounding terrain. Support preparation took
116.95 ms. Surface checks took 113.11 ms. The search for pairs
took 0.47 ms. With the new height limit, support preparation
and surface checks each took 0.42 ms.

On the pad, the previous solver scanned all bodies and pairs on
each pass for each independent spacer. The support time decreased
from 20.22 ms to 9.37 ms. Compare two ticks with 256, 512 and
1,024 spacers. All positions, attitudes, velocities, angular
velocities, forces, moments and support loads agreed exactly.

With 100 parts, the previous solver made 24 searches in 196.04 ms
and found 23 impacts. The new first sweep tested 115 pairs.
With 1,000 parts, the next 60 ticks took 12.89 ms at the median,
14.84 ms at the 95th percentile and 15.18 ms at the maximum.
The capsule went to sleep. All 60 ticks kept full motion. With
one worker the 95th percentile was 97.78 ms.

## Independent stacks

Put 128 stacks in 16 columns and 8 rows at 4 m intervals on the
pad. Put two spacers on each site. Give a third spacer a downward
speed of 10 m/s. For stack i from 0 to 127, set the initial gap
to (0.06 + 0.05 i / 128) m. Measure one tick. Alternate the two
versions five times on the same eight CPUs.

| Impact times | Median tick, ms | Passes | Impacts on first pass | Total impacts |
| --- | ---: | ---: | ---: | ---: |
| One time for all groups | 75.92 | 129 | 1 | 128 |
| One time per connected set | 13.20 | 2 | 128 | 128 |

All stacks kept full motion in both tests. These measurements
exclude rendering.

## Breakup with a second flight

Use the [mission tests](../../experiments/aero/fragments.crs). Separate
the stack at 1 km altitude. Start a second vehicle 5 km away. Compare
the position, velocity and spin of each fragment after one tick with
the results for one vehicle. Require the same impact count and the
same number of pressure calculations. Then put the second vehicle
4 m from the capsule. Give it a closing speed of 220 m/s. Check the
identity of the other flight, the contact time and the impulse.

The [mission scheduler](../../src/native/mission.crs) prepares the loads
for all vehicles. A docked assembly uses the joint contact search.
For a separate flight that has used its contact budget, sort local
impacts by time and part index. Compare the next local time with
the first impact between flights. Resolve earlier local impacts
first. Repeat the search between flights after a change of motion.
Skip contacts for fragments that have used their impact allowance.
Build a new list if a mount breaks and the body count changes.

Start a new queue only for bodies that can take a full step.
When you continue a queue, skip bodies that already took an impact.
If a local impact involves a support group with members from different
launches, use the time of this impact as a limit for all launches.
Complete earlier independent impacts first.

The [stack test](../../experiments/aero/ground_debris.crs) uses two launches
with 100 parts each. Put a disc from the second launch on a disc from
the first launch. Drop a third disc onto the stack. Make two other discs
collide before the third disc hits the stack. Check that the queue
processes the independent collision and that the lower disc stays on
the pad.

The table gives individual tick times in milliseconds with eight
workers. Each row uses the same pressure mesh. The tests exclude
rendering. The two columns for a distant launch show the effect
of the debris queue on the full mission.

| Parts | One flight | Distant, repeated search | Distant, queue | Crossing, repeated search | Crossing, queue |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100 | 1.32 | 196.81 | 1.57 | 205.08 | 7.30 |
| 1,000 | 8.82 | — | 8.99 | — | 16.47 |

Before the [change to one force calculation per tick](collision-performance.md#one-force-calculation-per-tick),
the distant launch kept the same 104 and 1,004 pressure passes.
The crossing tests used 120 and 1,019 passes. The second vehicle
had 16 and 15 contacts. Each contact can change the next time of
impact between flights. The 1,000-part crossing also took 21.78 ms
in a separate run. This exceeds the 16.67 ms interval.

With one force calculation per tick, the fragment cloud used 100 and
1,000 pressure projections in both tests. The incoming vehicle used
one projection in each crossing. The two crossings registered 14 and
13 contacts. The [flight benchmark](collision-performance.md#one-force-calculation-per-tick)
gives the times and the impulse comparison.
