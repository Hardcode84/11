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
the ground or have a full tick of free flight left. Use the standard
search if any body needs active ground contact, coupled motion,
an orbital thrust step or a partial step.

1. Select the axis with the largest spread of part centres. Subtract
   a common velocity and acceleration along this axis. Include the
   rotation of each part in its interval. Test pairs with overlapping
   intervals. Skip pairs on the same body and pairs at rest.
2. For N parts, permit 16 N interval comparisons and at most
   max(1,024, 4 N) pairs. If the search needs more, discard the list
   before starting the contact tasks. Repeat the search with the
   [3D tree](../experiments/aero/debris_tree.crs).
3. Start one task per pair. If relative travel is within the overlap
   allowance of both parts, test contact at the end of the tick.
   Do the same if both bodies have a motion limit. Otherwise, use
   the flight traffic test to find crossings during the tick.
4. Sort impacts by time and then by part indices. Accept a pair
   only if both bodies are free. Advance each body to its first
   accepted impact. Apply impulses in order. Record the time of each
   mount failure. Release the broken mounts together. Calculate new
   loads for the time left on each body.

## Search in a dense cloud

Use the full swept bounds in the local frame. Split each box at
the median part centre along the longest axis. For each part,
search its own branch first. Visit at most 64 nodes and add at
most four new pairs. Skip pairs already in the list. The two
searches together permit at most 80 N visits. This count excludes
the sort and tree construction. The storage requirement is linear
in N. A minimum queue size of 1,024 permits the 100-part release
to run at full speed. That test needed up to 642 pairs per tick.

If the search for a part stops early, limit the motion of its body.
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
exclude rendering. An active terrain contact can still cause the
standard search to run again after each impact.
