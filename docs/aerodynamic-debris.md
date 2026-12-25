# Air loads after separation

Run `make bench-aero`. Read the output between "Wind trials" and
"Wind trials complete". Use the [flight test](aerodynamic-flight.md)
for the processor, compiler and timing procedure. The game uses its
standard forces and contact search.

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

Use a [task per detached part](../experiments/aero/loose.crs) when
the part is the only member of its body. Keep all meshes of the
part in one image. Use one output slot for the force and moment.
Each task owns its transformed geometry and image. The tasks read
the same mesh catalog. Keep the 304² budget for the primary body
and all assemblies.

During a repeat calculation at the same time in a tick, reuse a
detached part's pressure result only if its velocity and spin in
body coordinates agree exactly. Exclude parts with movable legs
from this reuse. Apply the density, damping and canopy loads again.

For a body with one part, let P be its mass times its airspeed.
Let F be the total air force and h the duration of the proposed
step. For positive P, multiply the air force and moment by
P / (P + h |F|). For drag opposite the velocity with a constant
quadratic drag coefficient, this gives the exact speed at the
end of the step. For other force directions, it limits the air
impulse to less than P. In the 1,000-part test, the largest
opposing impulse decreased from 160.1% to 60.6% of P.

Separate the [mixed vehicle](../experiments/aero/vehicles.crs).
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

Use the [debris search](../experiments/aero/debris_host.crs) after
the solver uses its contact budget. All bodies must share a local
frame. A body can have one or more parts. It must be at rest on
the ground or have a full tick of local motion left. This includes
bodies in contact with the ground. Use the standard search for
orbital thrust, partial steps and motion after an impact.

1. Select the axis with the largest spread of part centres. Subtract
   a common velocity and acceleration along this axis. Include the
   rotation of each part in its interval. Test pairs with overlapping
   intervals. Skip pairs on the same body and pairs at rest.
2. For N parts, permit 16 N interval comparisons and at most
   max(1,024, 4 N) pairs. If the search needs more, discard the list
   before starting the contact tasks. Repeat the search with the
   [3D tree](../experiments/aero/debris_tree.crs).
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

Apply the support loads before the search. Use the same travel
limit for the search and for the motion of a body that can hit
the ground. A dense cloud can reduce this limit further.

For impacts on groups of bodies that support each other, find the
earliest impact time. Stop each affected group and its projectiles
at that time. Apply the first impulses and repeat the contact test
for the remaining time. Exclude bodies that already received an
impact. Independent debris can finish its motion in the same tick.
For a body with no support links to other bodies, solve only the
forces at its own points of contact.

The [ground tests](../experiments/aero/ground_debris.crs) include a
free crossing during an impact on a stack. Check that the members
of the stack reach the same impact time. In a separate test, fire
two discs from opposite sides at different members of one stack.
Check that both projectiles transfer momentum. Drop two other discs
at the same speed. Check that they collide when the ground limits
the motion of the lower disc. Break a mount on a separate stage
while a capsule falls onto the pad. Check that the flight log puts
the earlier mount failure before the crash.

The terrain near the launch site is a mixture of local hills and
the surrounding terrain. To bound the height, use the maximum
hill height and the larger of the two height limits. Use the
mixture ratio at the maximum distance from the launch site in
the swept region. The [terrain test](../tests/game/terrain.crs)
compares this limit with the surface triangles in 16 directions.

## Search in a dense cloud

Use the full swept bounds in the local frame. Split each box at
the median part centre along the longest axis. For each part,
search its own branch first. Visit at most 64 nodes and add at
most four new pairs. Skip pairs already in the list. The two
searches together permit at most 80 N visits. This count excludes
the sort and tree construction. The storage requirement is linear
in N. A minimum queue size of 1,024 permits the 100-part release
to run at full speed. That test needed up to 642 pairs per tick.

A pair can be absent from the list only if the searches for both
parts stop early. If all incomplete searches belong to one body,
keep full motion. Otherwise, limit the motion of each body with
an incomplete search. Keep a stricter ground limit if applicable.
Use half the smallest overlap allowance as the maximum travel for
translation and rotation together. Keep the full time interval for
velocity and spin updates. If neither part completes
its search, the limit on their combined travel is one overlap
allowance before the first impact.
This permits temporary penetration. A cloud that stays dense can
keep the motion limit for many ticks.

The [contact tests](../experiments/aero/crowd.crs) check these cases.

- A projectile at 500 m/s breaks two mounts at the time of impact.
- A falling part wakes a body at rest on the pad.
- All 1,600 parts on a grid with 10 m spacing keep full motion.
- A spacer at 1,500 m/s hits a motor even if the search for the
  spacer stops early. All other parts complete their searches.
- Two parts approach the same target near a dense cloud. The earlier
  impact has the larger part indices and must take priority.

A separate crossing test sends two pairs of thin parts through each
other at 180 m/s relative speed. A third pair moves apart. Check for
two impacts inside the tick and one tick of elapsed time.

## Results with eight workers

| Test | First tick, ms | Projections | Next 60 median, ms | 95th percentile, ms | Maximum, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Standard rocket, nine bodies | 5.55 | 58 | 5.42 | 6.47 | 6.63 |
| 100 separate parts | 0.95 | 104 | 2.20 | 3.13 | 3.64 |
| 1,000 separate parts | 8.46 | 1,004 | 13.14 | 14.78 | 14.89 |
| 1,000 parts, three still attached | 9.28 | 1,000 | 13.03 | 14.90 | 14.94 |
| 1,000 overlapping parts | 10.66 | 1,000 | 12.89 | 13.15 | 13.22 |

With 1,000 separate parts, the first force calculation took 5.12 ms.
The median was 4.73 ms. The first tick had 356 impacts. With three
parts still attached, the previous search took 20.17 s for the
first tick. It made 2,058 projections and found 365 impacts. The
new search found 355 impacts. The two searches use different tests
for small relative motion and can give different impact counts.

With 256 overlapping parts, the first tick decreased from 41.98 ms
to 2.82 ms. The pair count decreased from 32,640 to 1,024. Both
runs had 127 impacts. With 1,000 overlapping parts, the first tick
used 4,000 pairs and limited motion on 839 bodies. The limit applied
on all 60 subsequent ticks for a total of 58,396 body steps. All
other 60-tick tests in the table kept full motion.

With one worker, the 95th percentile for the three 1,000-part
tests was 98.07 ms, 97.99 ms and 74.89 ms in table order. With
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
| Grid at 1 km | 255.52 | 5.30 | 0 | 0 |
| Grid on pad | 21.90 | 11.19 | 0 | 0 |
| 100 parts with capsule on pad | 202.37 | 1.50 | 22 | 0 |
| 1,000 parts with capsule on pad | No measurement | 9.18 | 355 | 0 |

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
With 1,000 parts, the next 60 ticks took 12.92 ms at the median,
14.77 ms at the 95th percentile and 14.97 ms at the maximum.
The capsule went to sleep. All 60 ticks kept full motion. With
one worker the 95th percentile was 97.33 ms.
