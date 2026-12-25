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
3. For each stack, measure the first force calculation. Repeat the
   calculation 20 times without a change of state. Measure the first
   complete tick separately. Exclude the force tests from the count
   of projections in that tick.
4. For each mesh test, measure the next 60 ticks. Start with zero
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
the solver uses its contact budget. All bodies must be independent
single parts in free flight in the same local frame. Each must have
a full tick left. Keep the standard search for ground contact,
linked groups, partial steps and assemblies.

1. Subtract a common velocity and acceleration along the sweep axis.
   Include the relative displacement and the rotation of each part
   in its interval. Test pairs with overlapping intervals.
2. If the bound on relative travel is within the overlap allowance
   of both parts, test contact at the end of the tick. Otherwise,
   use the flight traffic test. This permits small temporary overlap.
3. Sort the results by time and then by part indices. Accept a pair
   only if both parts are free. The exhausted contact budget permits
   one impact per body in this tick. Advance each body to its own
   impact time. Apply the impulses in order. Complete the tick with
   new loads on the bodies that have time left.

The crossing test sends two pairs of thin parts through each other
at 180 m/s relative speed. A third pair moves apart. Check for two
impacts inside the tick and one tick of elapsed time.

## Results with eight workers

| Test | First tick, ms | Projections | Next 60 median, ms | 95th percentile, ms | Maximum, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Standard rocket, nine bodies | 5.64 | 58 | 5.41 | 6.60 | 6.80 |
| 100 separate parts | 0.95 | 104 | 2.19 | 3.14 | 3.62 |
| 1,000 separate parts | 8.35 | 1,004 | 13.08 | 14.76 | 14.84 |

The first force calculation for 1,000 parts took 5.28 ms. The median
was 4.72 ms. The first tick had 356 impacts. No delay accumulated in
these three runs. With one worker, the 1,000-part test took 95.13 ms
at the 95th percentile. The tests exclude rendering.

These times depend on the separation pattern. The pair list stores
one entry per candidate. If all swept volumes overlap, the list can
grow as N (N − 1) / 2. A packed cloud needs a separate test of peak
storage and task count. A mixture of assemblies and single parts
can also repeat the full search after each impact. Measure that case
with the same release velocities before using the search in the game.
