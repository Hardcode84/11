<!-- SPDX-License-Identifier: Apache-2.0 -->

# CPU test of aerodynamic exposure

[Research record](README.md) · Results apply to the test conditions in this report.

This report describes an earlier experiment. Its reference is the
[fixed area model](../../experiments/aero/default.crs). See the
[pressure mesh](../aerodynamic-flight.md) for the model in the game.

Read the [flight accuracy audit](aerodynamic-audit.md) before selecting
a model. The limits in this report are numerical test targets. See the
[flight calibration](aerodynamic-calibration.md) for the new load and
flexure checks. See the [depth map trial](aerodynamic-raster.md) for
the effect of raster coverage on flight and damage.
See [direct pressure from pixels](aerodynamic-pixels.md) for higher
resolutions, worker counts and a test without wake recovery.
See [adaptive sampling](aerodynamic-adaptive.md) for variable pixel
spacing and reduction trees with different branch depths.
See [parallel geometry](aerodynamic-projection.md) for independent
projection tasks and shared cylinder sections.

Run `make bench-aero`. The [test](../../experiments/aero/bench.crs)
uses the vehicle assembly code and the Crust task pool. The test uses
[fixed areas](../../experiments/aero/default.crs) for comparison. See [one rule for all
vehicles](#one-rule-for-all-vehicles) for the pressure sweep. See the
[local flow test](#local-flow-test) for rotation, lift and changes in shape.
See [partial wake coverage](#partial-wake-coverage) for the integration
rule and [bounds on ray travel](#bounds-on-ray-travel) for the search.
See [wall friction](#separate-exposure-for-wall-friction) for flush joints,
[free flight](#free-flight) for damping and time step error, and
[abrupt changes](#abrupt-changes-in-flight) for staging, fin reversal
and parachute deployment. See [repeated fin commands](#repeated-fin-commands)
for steering and rapid rotation. See [wall samples during steering](#wall-samples-during-steering)
for the current sampling rule and the checks at fixed vehicle states.

## Test conditions

Represent each part, including the capsule and engine, by its parallel
cylinder. Use the radius, height, position and center of mass from assembly.
Use one air velocity for the vehicle. Measure pitch from the positive vehicle
axis. Test pitch angles from 0 to 90 degrees in steps of 1 degree. At each
step, use the next azimuth in the sequence 0, 27, 54, 81, 108, 135, 162 degrees.
Repeat the sequence.

Project the cylinders onto a plane perpendicular to the velocity. Omit a
top face if the axial parent above it covers the full face. Use the first
surface on each ray. For a unit outward normal **n** and a unit direction
**v** of motion through the air, use the following pressure load per unit
dynamic pressure on projected area dA.

```
dF = -2 (n · v) n dA
dM = (surface position - center of mass) × dF
```

This law isolates errors in exposure and integration. The test excludes
skin friction, wakes, lift from circulation, rotation and deformation.
A surface behind another part receives zero pressure at all distances.
Use separate measurements or reference data to validate a flight model.

## Integration and tasks

- **Pixels.** Use the depth at each pixel center to select the part.
  Fit a fixed number of pixels to each axis or increase the number along
  the long axis to keep approximately equal spacing.
- **Spans.** Cut each cylinder at the scanline. Sort the intervals by
  their start position. Keep the intervals that intersect the current
  position. Split at each start, end and change from a cap to a wall.
  The cylinders have disjoint interiors. Thus the nearest surface stays
  the same within each span. Its normal is constant along the span.
  Use the midpoint to integrate force and moment exactly along this axis.
  Across the rows, split at each cylinder edge and use two Gauss points
  per interval.
- **Tasks.** Use one projection grid. Divide the grid into square tiles
  or into bands of full rows. The last tile can be smaller. The initial
  tests assigned tiles to at most eight tasks. The [tile size test](aerodynamic-tiles.md)
  uses one task per tile and compares reduction orders.

The test checks the area, force and moment of a stack against a continuous
cylinder. It checks the force on a tank behind a booster. It then reverses
the flow and checks that the tank hides the booster. For the same division of work, the serial
and task results must agree exactly. For different divisions, the sum of
absolute area differences and force and moment difference magnitudes must
stay below 1e-7 in the test units.

## Initial measurements

For the original comparison, long projections with many parts gave shorter
median times with square tiles. A long part can cross many tiles and cause
repeated work. Row bands reduced this cost. The next test uses one sweep
for both conditions.

These results use a Ryzen Threadripper PRO 7995WX with CPU affinity 8–15.
Use `taskset -c 8-15 ./build/aero-bench --test` on a machine with these CPUs.
Each time is the median of the specified percentile from three runs.
For each method, do one warm-up. Then time 101 evaluations of the
vehicle with one booster or 51 evaluations of each other case. The clock includes
projection, assignment to tiles, integration, task waits and reduction.
It excludes assembly and the rest of the physics step.

The first vehicle has 12 long tanks, a capsule, an engine and one booster
on the last tank. Times use 70 degrees of pitch and 15 degrees of azimuth.
At this angle the dense grid uses 36 square tiles. The error columns give
the maxima over the angle sweep. The reference uses 1,024 transverse
intervals and the same span solver. Divide the sum of the force error
magnitudes on the parts by the magnitude of the reference net force.
Divide the net moment error magnitude by the same force to get an equivalent
lever arm.

| Method | Median µs | 95th percentile µs | Part force error | Lever arm error |
|---|---:|---:|---:|---:|
| 32 × 32 fitted pixels | 22 | 22 | 22.08% | 777.74 mm |
| Dense pixels, 32 across, serial | 468 | 504 | 1.60% | 61.47 mm |
| Dense pixels, square tasks | 105 | 192 | 1.60% | 61.47 mm |
| 16 span intervals, serial | 19 | 20 | 0.120% | 2.86 mm |
| 16 span intervals, square tasks | 29 | 69 | 0.120% | 2.86 mm |
| 16 span intervals, row tasks | 16 | 27 | 0.120% | 2.86 mm |
| 32 span intervals, square tasks | 48 | 88 | 0.038% | 0.98 mm |
| 32 span intervals, row tasks | 19 | 37 | 0.038% | 0.98 mm |

A second vehicle has three long tanks and six boosters. With 16 intervals,
its maximum part force error was 0.213% and its lever arm error was 1.12 mm.
The span tests require less than 1% part force error and less than 5 mm of
lever arm error on both vehicles.

### Thin sections

Use the [125 mm test section](../../benchmarks/parts/spacer.crs) between the
capsule and engine. This test measures the cost of many part boundaries.
The initial test used eight transverse intervals. The current benchmark
uses 16 for the [comparison of methods](#cost-at-one-resolution-setting).
The table gives median times in µs.

| Parts | Pitch | Serial | Square tasks | Row tasks |
|---:|---:|---:|---:|---:|
| 100 | 70° | 49 | 35 | 32 |
| 100 | 1° | 48 | 48 | 33 |
| 500 | 70° | 223 | 123 | 141 |
| 500 | 1° | 246 | 228 | 142 |
| 2,000 | 70° | 909 | 431 | 500 |
| 2,000 | 1° | 945 | 836 | 507 |

At 1 degree, only four square tiles contain the 2,000 parts. An initial
test examined every part in the tile at every span boundary. In three
alternating runs the median time fell from 59.35 ms to 0.82 ms after
removal of covered caps and use of the active intervals. Many overlapping
intervals can still increase the work. Each distinct transverse edge also
adds an integration boundary. The thin sections share the same two edges.

### Side mounts

Use 24 long tanks with one booster on each tank. Use 70 degrees of pitch,
11 degrees of azimuth and 16 transverse intervals. First, align the
boosters in one column. Then move each successive booster one slot around
the axis. The second vehicle has more distinct transverse edges. The wider
projection also reduces the number of square tiles from 70 to 32. The
serial test uses the same number of rows for both vehicles.

| Mounts | Serial µs | Square tasks µs | Row tasks µs |
|---|---:|---:|---:|
| Aligned | 87 | 50 | 29 |
| Staggered | 164 | 59 | 58 |

The table gives median times. With staggered boosters, the 95th
percentile was 164 µs for squares and 65 µs for row tasks.

## One rule for all vehicles

Use the [transverse sweep](../../experiments/aero/sweep.crs) for the
pressure timing comparison. The benchmark calls this method `Cyclic`. It uses the same
integration and task assignment for every vehicle. The only resolution
setting is 16 intervals per diameter.

1. Sort the transverse limits of all cylinders. Each pair of adjacent limits
   defines a strip. Keep the cylinders that intersect that strip.
2. For a nonempty strip of width `h`, find the smallest active diameter
   `d`. Divide the unit interval into `ceil(16 h / d)` equal intervals.
3. Use two Gauss points in each interval. For each point `t`, use position
   `z = lower + h t² (3 − 2 t)` and multiply its weight by `6 h t (1 − t)`.
   This puts more points near the curved edges. Integrate the visible
   spans at that position.
4. Assign successive intervals to eight groups in rotation. Keep the two
   Gauss points together. The same worker can process several groups.
   Each group has separate storage for part loads and intersections.
5. For a fleet, start one set of Crust tasks. Change the first group
   assigned to each worker by one position for each successive vehicle.
   Keep the projections separate. Add the loads in group order.

The eight groups correspond to the maximum width of the game task pool.
A change in worker count keeps the same summation order. The test compares
each part with a serial run of the same sweep. It requires equal area,
force and moment for separate and combined task submissions.

### Accuracy

A fixed grid of 16 intervals across a vehicle gave a 3.95957% area error
with 128 circular faces side by side. The individual edges split the
grid, but each face had only two sample points. Local spacing reduced the
error to 0.05834%. The change of variable reduced it to 0.00015% with the
same number of points as local spacing.

For an independent check, use one capsule, one long tank and one engine.
Attach the other tanks to the side in one line. At zero pitch and 90 degrees
of azimuth, the exposed surfaces are unit disks. Check each area and the
sum of the moments about the center of mass against the disk values.

For oblique flow, use the 91 directions in the test conditions. The
reference uses evenly spaced rows with extra cuts at cylinder edges.
The maximum errors for the sweep are as follows.

| Vehicle | Reference intervals | Part force error | Lever arm error |
|---|---:|---:|---:|
| One booster | 1,024 | 0.0109% | 0.560 mm |
| Six boosters | 1,024 | 0.0484% | 0.401 mm |
| 32 disks | 8,192 | 0.1460% | 3.112 mm |
| 128 disks | 32,768 | 0.1506% | 3.357 mm |

### Cost at one resolution setting

Use the same processor, affinity and timing procedure as above. Use 16
as the resolution setting for all four methods, including the thin sections.
The actual numbers of samples differ. The first three methods set the
spacing from the short side of the projection. The sweep uses local
diameters. The times include the cost of the different work assignments.

Times are in µs. The first four columns of times give medians.

| Test | Serial | Squares | Row bands | Sweep | Sweep 95th percentile |
|---|---:|---:|---:|---:|---:|
| Three parts, 1° | 4 | 8 | 9 | 8 | 12 |
| Six boosters | 14 | 18 | 15 | 16 | 18 |
| 24 aligned boosters | 94 | 52 | 29 | 30 | 31 |
| 24 staggered boosters | 149 | 60 | 57 | 43 | 47 |
| 100 parts, 70° | 89 | 35 | 42 | 29 | 32 |
| 100 parts, 1° | 89 | 79 | 43 | 29 | 30 |
| 500 parts, 70° | 411 | 162 | 168 | 138 | 147 |
| 500 parts, 1° | 448 | 408 | 171 | 138 | 145 |
| 2,000 parts, 70° | 1659 | 571 | 610 | 460 | 472 |
| 2,000 parts, 1° | 1664 | 1361 | 612 | 460 | 469 |
| 32 disks, axial | 129 | 20 | 16 | 17 | 21 |
| 128 disks, axial | 1342 | 73 | 79 | 75 | 79 |

The fleet test uses the three-part stack, the vehicle with one booster,
the vehicle with six boosters and the 32-disk vehicle. Use 101 timed
evaluations after one warm-up. One task group for all four vehicles reduced
the median time from 46 to 34 µs. The 95th percentile fell from 63 to 36 µs.

The fixed groups add work for a single small vehicle. One task submission
for the fleet shares that cost. The scratch space for the sweep grows
linearly with part count. The time also depends on how many cylinders
intersect each strip. A group of cylinders with many different offsets
and extensive overlap can require repeated tests of the same parts.
The measurements apply to parallel cylinders at a single air velocity.

## Local flow test

The [atmosphere requirement](../flight-requirements.md) includes changes in
attitude and shape. A single projection has one flow direction. During a
tumble, the nose and tail can move in opposite directions through the air.
At zero speed of the center of mass, a spinning cylinder can still have
a torque from skin friction.

Use the same [surface calculation](../../experiments/aero/flow.crs) for each
vehicle. Compare it with the pressure sweep. For the 12-part and 15-part
vehicles, use these test targets.

- Keep the median time per evaluation below 500 µs.
- Keep the sum of part force error magnitudes below 1% of the reference
  net force magnitude.
- Keep the equivalent lever arm error below 5 mm.

### Geometry and load calculation

1. Read the current member list for each body. Get the local density from
   the flight model. Subtract the specified wind velocity in the body
   frame. Use one density and one wind vector per body.
2. Get the [surface geometry](../../experiments/aero/surface.crs) from the
   mount and the elastic displacement. Use round sections for tanks,
   engines and pods. Use the actual axis for radial ports. Use the tip
   offset for a flush cone. Move the base of each leg to the shoe.
   Use a thin triangle for each fin. Rotate its chord about the span
   axis by the specified control angle. The test supplies this angle in
   radians for each fin.
3. Remove fully covered end faces at aligned joints. Build a tree of
   bounding boxes for each body. Split the member list into halves at
   each level. Update the tree on each evaluation. After release, each
   body has its own set of obstructions. This excludes wakes between
   separate bodies.
4. Sample the wall, each remaining end face and each fin. Use the same
   number of samples for each surface. Distribute the samples in angle
   and height. Reflect them across the two radial planes and the plane
   at half height. Use the square root of the height fraction for disk
   radius and triangle coordinates. Multiply the cone wall weight by the
   local radius fraction.
5. Calculate the velocity at the sample. Include rigid rotation about
   the center of mass, elastic translation, elastic rotation about the
   displaced part center and leg travel. Trace a ray upstream from the
   sample. Intersect the other surfaces in the body. For each hit, divide
   the gap by four times the diameter of the obstruction. For a fin, use
   the span in place of the diameter. Set `f` to the smallest ratio, with
   an upper limit of one. Use one for a clear ray.
6. In the first test, multiply the dynamic pressure by the sample area,
   the wake factor
   `f² (3 − 2 f)` and the Mach factor below. Apply the force at the
   sample position. Sum the force and the moment about the displaced
   part center. Use eight groups with a fixed summation order. One set of
   Crust tasks processes all bodies in the test world.
7. For an open parachute, add the canopy force once at the part center.
   Use the [reference drag area](../../experiments/aero/default.crs) of
   `1200 / (1 + (speed / 14)²)` m² with speed in m/s. The canopy is a
   separate drag load. Its fabric has no geometry in the ray test.
8. For the [flight checks](../../experiments/aero/trials.crs), transfer the
   moment to the nominal part center. Use the flight functions
   `totalForces`, `forceLoads` and `advance` to check the resulting motion
   and mount reactions. Isolate aerodynamic loads during these checks.

### Test coefficients

These coefficients are experimental. The numerical comparisons measure
integration error. They cannot establish agreement with flight data.

Let `v` be the unit direction of motion through the air, `n` the unit surface
normal and `s = n · v`. Use a skin friction coefficient `k = 0.004`. Use a
test speed of sound of 340 m/s. For Mach number `M`, the pressure multiplier
is `1 + 0.35 M² / (M² + 4 (M² − 1)²)`. This gives a peak at Mach one.
The multiplier and the steady wake factor are approximations. They omit
shock propagation and the time delay of a wake.

For round parts, use the pressure coefficient vector
`−2 max(s, 0)² n`. On the wall, add `−k (v − s n)` for skin friction.
For fins, use the following two-sided load. The denominator in the lift
term reduces the lift from circulation at high incidence.

```
L = −4 s (n − s v) / (1 + (s / 0.32)⁴)
C = L − 2 s |s| n − (2 k + 0.06 |L|²) v
```

### Checks

The [vehicle tests](../../experiments/aero/vehicles.crs) use parts from
the assembly catalog.

- Check axial force and torque against a circular face. Check a cone
  with a height of two radii. Its axial pressure force is one fifth of
  that on a flat disk with the same radius.
- Check zero drag in air that moves with the craft. Cross the atmosphere
  boundary at 450 m/s and advance 60 steps. Check the increase in drag
  and the decrease in descent speed.
- Reverse the flow across a 3 m gap between two tanks. Check partial
  recovery and full recovery. Check cap exposure after a stage command
  and after a mount breaks under pressure.
- Check roll damping and opposite forces on the ends of a tumbling
  vehicle. Check the restoring torque from aft fins, both signs of a
  control command and the change in lift at high incidence.
- Check an inclined port, an offset cone, a deflected fin and elastic
  point velocity. Check three leg positions and the force, moment and
  mount reaction during parachute deployment. Check canopy collapse.
- Compare each part load with a serial reduction. Repeat the test with
  one worker. A ray parallel to a cylinder wall at its radius must pass
  the wall. Counting a grazing ray as a hit made opposite fin commands
  give different torque magnitudes on a symmetric vehicle.

### Measurements

Use the processor, affinity and three-run procedure in
[initial measurements](#initial-measurements). Time 51 evaluations after
one warm-up. Include surface preparation, the box tree, visibility,
loads, task waits and reduction. Allocate the sample tables and work
arrays before timing. Exclude assembly, structural response and motion
integration.

The initial [comparison](../../experiments/aero/accuracy.crs) used 13 pitch angles
from 0 to 180 degrees in steps of 15 degrees. Use the same azimuth
sequence as in the pressure test. Set speed to 225 m/s and wind velocity
to (−5, 3, 2) m/s. Use 65,536 samples per surface as the reference.
The reference uses the same load law and visibility calculation.

- The 12-part craft has a side tank, a flush cone, a radial port with
  elastic motion and four fins. Set spin to (−0.2, 0.1, 0.35) rad/s.
  For timing, use velocity (12, 163, −8) m/s and zero wind.
- The 15-part craft has one booster and 12 long tanks. Set spin to
  (0.3, 0.2, 0.1) rad/s. For timing, use velocity (70, 160, −50) m/s
  and zero wind. Use this motion for the two large vehicles.

| Parts | Samples per surface | Median µs | 95th percentile µs | Max part force error | Max lever arm error |
|---:|---:|---:|---:|---:|---:|
| 12 | 256 | 86 | 168 | 1.8053% | 84.029 mm |
| 12 | 1,024 | 316 | 364 | 0.5650% | 11.733 mm |
| 12 | 4,096 | 1,257 | 1,335 | 0.3155% | 10.885 mm |
| 12 | 16,384 | 4,950 | 5,156 | 0.1126% | 6.398 mm |
| 15 | 256 | 144 | 238 | 0.3276% | 85.665 mm |
| 15 | 1,024 | 345 | 566 | 0.1691% | 16.407 mm |
| 15 | 4,096 | 1,189 | 2,180 | 0.0344% | 10.860 mm |
| 15 | 16,384 | 4,674 | 7,972 | 0.0163% | 2.730 mm |

At 1,024 samples per surface, the 100-part stack with thin sections took
5,640 µs at the median and 8,443 µs at the 95th percentile. The 130-part
transverse stack took 5,332 µs and 5,611 µs. Each remaining wall on the
100-part stack requires 1,024 samples. Thus even the 125 mm sections
require as many samples as a long tank.

Use the 15-part craft for a separate comparison at 100 m/s, 70 degrees
of pitch and 15 degrees of azimuth. Set spin and wind to zero. The
pressure sweep took 13 µs at the median. The full model at 1,024 samples
per surface took 291 µs. The load laws differ in this timing comparison.

For an independent check of integration, set skin friction to zero and
the wake length to 10¹² diameters. Divide out dynamic pressure and the
Mach multiplier. Compare each part with the span solution at 1,024
transverse intervals across the 91 original directions. With 1,024
samples per surface, the maximum part force error was 0.1790%. The
maximum lever arm error was 56.376 mm. This check uses a different
visibility calculation from the local flow reference.

No fixed sample count in this test met all three targets on both
vehicles. At 1,024 samples per surface the
force and median time met their targets. The torque error exceeded the
target on both vehicles. Increasing the sample count by a factor of 16
still gave a 6.398 mm error on the 12-part vehicle.

## Partial wake coverage

The [patch calculation](../../experiments/aero/coverage.crs) uses the local
flow model above. It changes the integration of a partly shielded
surface. A point can move from full pressure to a small fraction of that
pressure when its ray crosses an obstruction. The change in force near
the end of a long vehicle can cause a large moment. For example, at
105 degrees of pitch, the moment errors on two adjacent tanks of the
15-part craft gave equivalent lever arms of 19.1 and 35.3 mm. The errors
partly canceled in the total of 16.4 mm.

### Method

Use the same rule for all vehicles. Keep the geometry, velocity field,
wake length and pressure coefficients fixed for the comparison.

1. Divide a round wall into 32 angular sectors and six height intervals.
   Use angle and radius on a disk. Use an eight by four grid on a fin.
   Map the square to the triangle. Include the change in area for each
   surface in the integration weights.
2. Find possible obstructions for each patch. For a clear patch, use
   two Gauss points on each axis. Also use this rule on a cylinder wall
   if the radial velocity at the patch center is inward. Keep the skin
   load and the visibility calculation at each sample.
3. For other patches, check the wake factor just inside the corners.
   If the range is less than 0.15, check the four Gauss points. Also
   check the center of the original wall patch and the four points
   between adjacent Gauss points. The [original steering tests](#repeated-fin-commands)
   used only the center and two points halfway to the angular limits.
   These points can detect a narrow shadow between the Gauss points.
   If the range stays below 0.15, keep the four Gauss loads.
4. Calculate the change in wake factor along each of two opposite
   edges, in the same direction. If the product exceeds 0.15², use
   two parallel integration lines in that direction. On each line,
   compare the factors at its ends. For a difference of at least
   0.15, bisect the line nine times. At each step, keep the half with
   the larger change. Cut the line at the middle of the last interval.
   Apply two Gauss points to each side of the cut. For a smaller
   difference, use two points for the whole line.
5. If neither pair of edges identifies a direction, divide the patch
   into four. Permit three divisions along each path. At the limit,
   use the four Gauss points. The bound applies to each patch.
   Total work also depends on the number of possible obstructions.

A test that only divided patches took 2,478 µs on the 12-part craft and
2,188 µs on the 15-part craft. It used 24 sectors, four height intervals,
a wake factor range of 0.1 and four divisions. At the original 13
directions, its maximum lever arm errors were 8.19 and 2.93 mm.
Locating the crossing on each line reduces the need for subdivision.

### Obstruction search

Use the four corners to bound the patch. On round parts, expand each
side of the box by `radius × halfAngle² / 2`. Use radians. This bounds
the difference between a circular arc and its chord. The surface varies
linearly along the other coordinate.

Calculate velocity at the box center. Bound the velocity change by the
angular speed times half the box diagonal plus the change from leg
travel. For each axis, calculate the interval of ray travel times in
which the patch can reach an obstruction box. Intersect the three
intervals. If the lower speed bound is positive, limit the time by
the wake length divided by that speed. Keep each box with a nonempty
interval. Use this list for all rays in the patch and its subdivisions.

In this first test, each of the eight groups had space for one box index
per vehicle part.
The first patch assigned to a group changes with the part and the row.
The storage stays with the group. Sharing storage by first patch number
caused concurrent writes when two workers reached different parts.

For each direction, repeat the patch calculation on one worker with
a full tree search for each ray. Require equal area, force and moment
on every part. Also run the flight checks for both integration methods,
including roll damping and a tumble with opposite velocities at the ends.

### Results

The [benchmark](../../experiments/aero/accuracy.crs) now checks 61 directions
on each moving vehicle. Use pitch angles from 0 to 180 degrees in steps
of three degrees. For pitch `p` in degrees, use azimuth `27 × (p mod 7)`
degrees. This includes the original 13 directions. Use the same
65,536-point reference, wind, vehicle motion and timing procedure as
in the local flow test. The errors are maxima over the directions.
The times are for the specified timing velocities.

| Parts | Method | Median µs | 95th percentile µs | Max part force error | Max lever arm error |
|---|---|---:|---:|---:|---:|
| 12 | 1,024 points | 325 | 342 | 0.5650% | 13.160 mm |
| 12 | Patches | 432 | 467 | 0.0695% | 4.720 mm |
| 15 | 1,024 points | 308 | 314 | 0.1691% | 22.899 mm |
| 15 | Patches | 373 | 389 | 0.0297% | 1.645 mm |

For a separate test, use steps of one degree from 0 to 180 degrees.
Multiply the pitch by 137.507764 to get the azimuth in degrees. This
changes the direction of flow relative to the fins and side mounts.
For the 181 directions, maximum patch errors were 0.0784% and 4.631 mm
on the 12-part craft and 0.0282% and 2.211 mm on the 15-part craft.

For the 91-direction pressure comparison against the span solution,
the maximum part force error decreased from 0.1790% to 0.0053%. The
maximum lever arm error decreased from 56.376 to 0.468 mm. At 70 degrees
of pitch with zero spin, the pressure sweep took 9 µs. The full model
took 299 µs with 1,024 points per surface and 362 µs with patches.

| Vehicle | 1,024 points, median µs | Patches, median µs | Patches, 95th percentile µs |
|---|---:|---:|---:|
| 100 parts with thin sections | 5,862 | 5,103 | 5,145 |
| 130 parts in a transverse stack | 5,832 | 6,760 | 6,850 |

### Decision

Patch integration met the force, moment and median time targets on both
moving test vehicles. The 500 µs target applies to the median. On the
15-part craft, the 95th percentile reached 693 µs in one run. The tests
check the numerical integration of the specified load law. A narrow shadow can pass
between all the probes. Two crossings on one line can also give equal
values at its ends. Both conditions can cause a larger error on other
vehicles or at other flow directions.

## Shared obstruction search

The transverse stack has 128 exposed tank disks on the windward side.
There are 192 initial patches per disk. With a separate search for
each patch, the solver repeats many of the same box tests.

### Cost of the search

Use the same velocity and rotation as in the two large vehicle tests.
For this measurement, use one worker on CPU 8. In a separate build, stop
each patch before integration. Add the number of possible obstructions
to a counter in the load record. Keep the vehicle preparation and the
final reduction. Subtract this time from the full time to estimate the
cost of the ray tests and the load calculations. Use the median of
three runs with 51 timed evaluations each.

| Parts | Search | Search and preparation, ms | Ray tests and loads, ms | Total, ms | Sum of list lengths |
|---|---|---:|---:|---:|---:|
| 100 thin | Per patch | 6.276 | 29.294 | 35.570 | 222,739 |
| 100 thin | Shared | 5.743 | 28.374 | 34.117 | 222,739 |
| 130 transverse | Per patch | 12.558 | 34.507 | 47.065 | 11,734 |
| 130 transverse | Shared | 6.652 | 34.531 | 41.183 | 11,734 |

The shared search includes the test for an entire disk given below.
Both builds used the same edge probes. On the transverse stack, the
search took 47% less time. On the thin stack, many boxes remain in the
list for each patch. Each ray can require many part intersection tests.

### Calculation

1. For each part in a task group, use its full box to bound the ray
   origins. Calculate the velocity at the box center and at half travel.
   Add half the leg travel speed to the bound for rotation. Search the
   tree once for this group and part. Keep the possible obstructions in
   tree order.
2. Check the normal velocity at the center of each disk. Across a disk
   of radius `r`, the maximum change in this velocity is
   `r × |axis × angular velocity|`. The leg travel speed is constant on
   the disk. Omit a disk only if the entire disk is on the leeward side.
   Include a margin of 1e-10 m/s.
3. For each patch, apply the patch bounds to the list from step 1.
   If the part list is empty, omit the patch search. Each of the eight
   groups has two lists with space for one index per part in each list.
   On a 64-bit machine, the second list adds 64 bytes per part across
   all groups.
4. For a probe that locates an edge, calculate the local ray and wake
   factor. Only a disk requires a test of the normal velocity here.
   Calculate wall normals, area weights and loads at integration points.

### Checks and times

For the serial reference, use the full surface calculation with zero
weight at each edge probe. Search the tree for each ray. Compare area
and each force and moment component for exact equality. Include a leg
at half travel and a rotating disk with opposite flow directions on its
two sides of the diameter. With rotation omitted from the disk bound,
the comparison failed on the tumbling vehicle.

Use eight workers for the full calculation. Repeat the original test
and the revised test three times each. The table gives the median of
each percentile in microseconds. The two fixed sampling columns show
the variation of the control between builds.

| Vehicle | Fixed before | Fixed after | Patches before | Patches after | Patches after, 95th percentile |
|---|---:|---:|---:|---:|---:|
| 12 mixed | 322 | 350 | 435 | 377 | 406 |
| 15 without spin | 296 | 347 | 364 | 322 | 329 |
| 15 with spin | 310 | 356 | 373 | 322 | 334 |
| 100 thin | 6,016 | 6,072 | 5,026 | 4,681 | 4,713 |
| 130 transverse | 5,684 | 6,045 | 6,794 | 5,474 | 5,511 |

The [61-direction tests](../../experiments/aero/accuracy.crs) gave the
same maximum errors as before. Both moving vehicles met the 500 µs
median target. The two large vehicles use the same search and
integration rules.

### Effect of the flow direction

In a separate test, set the speed to 225 m/s and the angular velocity
to (0.3, 0.2, 0.1) rad/s. For each integer `i` from 0 to 12, set pitch
to `15 × i` degrees and azimuth to `137.507764 × i` degrees. Use one
run of 51 timed evaluations for each direction and method. Repeat the
serial comparison at each direction. All 26 comparisons passed.

| Parts | Median of 13 patch medians before | Median after | Range after | Directions faster than fixed sampling in the revised build |
|---|---:|---:|---:|---:|
| 100 thin | 3.976 ms | 3.717 ms | 1.849–14.922 ms | 7 of 13 |
| 130 transverse | 5.631 ms | 4.683 ms | 3.893–6.280 ms | 13 of 13 |

In a separate build, count each call to the part intersection test
in the patch calculation. On the thin stack, the number of rays
increased by 46% between 90 and 180 degrees. The number of
intersection tests increased by a factor of 121.

| Pitch | Rays | Intersection tests | Patch median | Fixed median |
|---|---:|---:|---:|---:|
| 0° | 158,361 | 6,648,758 | 14.137 ms | 15.281 ms |
| 90° | 108,753 | 56,529 | 1.849 ms | 2.266 ms |
| 180° | 158,361 | 6,841,583 | 14.922 ms | 8.700 ms |

### Decision

Keep the shared search in the CPU experiment. At 180 degrees, the boxes
of many thin sections overlap the ray path within the wake length.
The patch test kept 829,552 of 855,360 possible obstructions across
all patches. The ray test then checks each entry until it finds a zero
gap or reaches the end of the list. A small positive gap can reduce
the wake factor without a reduction in the number of tests.

## Bounds on ray travel

Use the [same 13 directions](#effect-of-the-flow-direction). For the
100-part vehicle at 180 degrees, a full sort by the lower bound on
gap divided by wake length reduced the time from 14.856 to 12.178 ms.
If the ray misses all obstructions, the current wake factor stays at
one. The sort can then save very few intersection tests.

### Comparison at 180 degrees

Each row gives the median of 51 evaluations on eight workers in one
run. The times include the sort or partition, the calculation of the
bounds and the task waits. Count calls to the part intersection test
in a separate run. All methods used 158,361 rays.

| Method | Intersection tests | Median |
|---|---:|---:|
| Shared list in tree order | 6,841,583 | 14.856 ms |
| Heap sort on the part list | 4,844,185 | 12.178 ms |
| Heap sort and enclosing cylinder | 188,352 | 3.991 ms |
| Two groups and enclosing cylinder | 212,151 | 3.979 ms |

Use two groups. The partition takes one pass over the part list. Both
lists still use one index per entry. A full sort required an additional
distance ratio per entry. The sorted and partitioned times were close.

### Calculation

1. Use the first possible time of entry into each box from the search
   for the full part. Multiply this time by the lower bound on speed.
   Subtract the contact tolerance of 1e-10 m. Put all entries with a
   zero or negative result first. Keep this group order when you filter
   the list for a patch.
2. For the second group, keep the minimum positive distance and the
   minimum ratio of distance to wake length. These minima can come
   from different parts. The [overlap test](../../experiments/aero/vehicles.crs)
   puts a narrow port 2.45 m from a tank face. A wider tank at 3 m
   has the stronger wake because 3 / 8 is less than 2.45 / 4.64.
3. Enclose the second group in an infinite cylinder about the axis of
   the part that supplies the rays. For a round obstruction use the
   larger radial distance of its two end centers plus its radius.
   For a fin use the largest radial distance of its three vertices.
   Each obstruction is inside the convex hull of these end disks or
   vertices.
4. For uniform velocity, use the same test for a ray parallel to a
   cylinder wall as in the [part intersection](../../experiments/aero/surface.crs).
   For these rays, a hit requires a squared radius below
   `r² × (1 − 1e-12)` at entry. Use that radius for the bound.
   Increase the enclosing radius by a rounding allowance of 64 times
   the machine epsilon for a double times the sum of the position,
   extent and gap scales.
5. Test the first group. If the current factor is at or below the
   minimum ratio, stop. Otherwise evaluate the ray at the minimum
   positive distance. Let **x** be its displacement from the axis and
   **d** its direction perpendicular to the axis. If the point is
   outside the cylinder and `x · d ≥ 0`, stop. For any further
   distance `s ≥ 0`, the squared radial distance increases by
   `2s(x · d) + s²(d · d) ≥ 0`. Otherwise test the second group.

### Results with two groups

The [direction checks](../../experiments/aero/trials.crs) compare the
results with the full serial search for each ray. They include the 13
directions on both large vehicles, exact axial flow, a small transverse
velocity and roll. Area and all force and moment components matched
exactly. In separate timing runs, use 51 evaluations per direction.
The table gives the mean of two run medians for each direction.
The times include the parallel flow test for grazing rays.

| Thin stack pitch | Before, ms | After, ms | Intersection tests before | Tests after |
|---|---:|---:|---:|---:|
| 0° | 14.175 | 3.990 | 6,648,758 | 213,304 |
| 90° | 1.855 | 1.862 | 56,529 | 56,529 |
| 180° | 14.930 | 4.097 | 6,841,583 | 212,151 |

Across the 13 directions, the median time on the thin stack decreased
from 3.719 to 3.138 ms. On the transverse stack, it increased from
4.687 to 4.731 ms. Many short lists on this vehicle already end after
one test. The additional bounds then save little work.

For the standard moving vehicle test, use three runs as before. On
the 12-part vehicle, the median was 411 µs. On the 15-part vehicle,
it was 338 µs. Both met the 500 µs target. The maximum errors in the
61-direction comparison stayed the same.

For a separate test, give the thin stack an axial velocity of −225 m/s.
Use one run of 51 evaluations per case. With zero spin and zero
transverse velocity, the median was 16.165 ms before the change and
4.877 ms after it. With a roll rate of 1 rad/s it decreased from
52.697 to 6.795 ms. At zero spin and a transverse velocity of 1e-8 m/s,
the time decreased from 21.143 to 8.353 ms.

### Check of skin friction at a joint

Use the same axial velocity and zero spin. Vary only the transverse
velocity along the x axis. Apply the patch loads to the body and
measure the torque about the z axis. Use the same capsule and engine
on each stack. The first two stacks have the same outer dimensions.
The last stack is the 100-part timing case. Use a skin coefficient
of 0.004.

| Tank sections | Tank length, m | Torque at −1e-8 m/s | Torque at zero | Torque at +1e-8 m/s |
|---|---:|---:|---:|---:|
| 2 | 12 | −2,252.65 N·m | 0 | 2,252.65 N·m |
| 96 | 12 | −3,210.12 N·m | 0 | 3,210.12 N·m |
| 98 | 12.25 | −3,266.88 N·m | 0 | 3,266.88 N·m |

For the 100-part stack, the axial force decreased from 189,971.52 N
to 184,839.72 N with the positive transverse velocity. With the skin
coefficient set to zero, the force was 178,377 N and the torque was
zero to the displayed precision at all three velocities. The original
search and the revised search gave the same results.

At exactly parallel flow, the ray passes the wall of the adjacent
section. With a small inward transverse component, the ray enters
the end disk of that section. The pressure term tends to zero at
grazing incidence. The tangential skin load remains finite. Applying
the same wake factor to both terms removes much of the skin load on
one side of the stack. Each additional joint changes the distance
to the next disk and thus the wake factor.

## Separate exposure for wall friction

Use the [joint test](#check-of-skin-friction-at-a-joint) as the
control. Keep the two groups of obstructions. Compare two rules for
the friction load on a round wall.

1. In the first test, exclude other sections of the same straight,
   continuous cylinder from the search. Require equal radii and
   contact at the ends. This removed the torque jump at an aligned
   joint. Then move the upper half of the two-tank stack by 1e-8 m
   along the axis. At a transverse velocity of 1e-8 m/s, the torque
   increased to 908.46 N·m. The contact test put the two halves in
   separate groups.
2. In the second test, measure how far each obstruction extends past
   the local tangent plane. A part that stays on the inner side of
   this plane cannot reduce the skin load. Use this rule for all
   round walls, including cones. Keep the pressure rule for the end
   disks and the two-sided load rule for fins.

### Calculation

For each hit, let `g` be the gap divided by the recovery length. For
the point **x** on the wall with unit outward normal **n**, let `h`
be the maximum of `n · (y − x)` over all points **y** on the
obstruction. Let `r` be the obstruction radius. For a fin, use half
the span.

Use the [surface calculation](../../experiments/aero/surface.crs) to
find `h`. On a disk with center **c** and radius vectors **u** and
**v**, the maximum is

```
n · (c − x) + sqrt((n · u)² + (n · v)²).
```

Take the larger result for the two end disks. For a cone, use its tip
in place of the second disk. For a fin, take the largest result for
the three vertices.

Start both ratios at one. Use the same ray for both loads. Update
the ratios for each hit.

```
pressure = min(pressure, g)
skin     = min(skin, max(g, 1 − h/r))
```

Apply `f² (3 − 2f)` to each final ratio. Multiply the normal pressure
and projected area by the pressure factor. Multiply the tangential
load by the skin factor. Use the obstruction radius as the distance
for the transition to full shielding. This is a choice for the test
model. It requires comparison with measured loads.

The skin ratio is always at least the pressure ratio. Use the skin
ratio to limit ray travel in both the tree search and the patch
search. A hit that stops pressure can leave some friction. For the
probes that only locate pressure edges, calculate only the pressure
factor.

If only the wall of a straight cylinder remains after the end contact
tests, omit round obstructions entirely inside the infinite cylinder
with the same axis and radius. To check containment, add the obstruction
radius to the radial distance of each end center. Both sums must be at
most the wall radius. Such an obstruction stays inside every wall
tangent plane. A windward ray cannot enter it, and its height for the
skin calculation is at most zero. Keep the obstruction if either end
disk of the source cylinder can receive a load.

### Checks

The [skin tests](../../experiments/aero/skin.crs) use both fixed samples
and patches. Apply the loads to the body. Compare the moments about
the capsule center because the two assemblies have different centers
of mass.

- Use 12 m of tank, a 2.3 m capsule and a 1.7 m engine. At 225 m/s
  along the axis, the total drag was 189,793.12 N. This agrees with
  the load on one end disk and the friction on 16 m of wall.
- Divide the tank into two or 96 sections. Use transverse velocities
  of 0, ±1e-8 and 4 m/s. The force differences stayed below 1e-4 N.
  The moment differences stayed below 1e-3 N·m. At the three smallest
  speeds, the sum of the two moment magnitudes was below 1e-4 N·m.
- Open an axial gap of 1e-8 m in the two-tank stack. Then test a
  lateral step of 1e-8 m. Both moment magnitudes stayed below
  1e-3 N·m.
- Put a port with a radius of 0.58 m behind a tank with a radius of
  1 m. The distance from the tank to points on the port wall varies
  from 2.45 to 3 m. The height above the tangent plane is 0.42 m.
  For an 8 m wake, `1 − h/r = 0.58` exceeds all the gap ratios.
  Subtract the disk pressure from the measured axial force. The
  remaining friction was 61.8976% of the clear value. For a 2 m
  wake the port recovered 100% of the clear load.

Repeat the original 100-part test. At both signs of 1e-8 m/s, axial
force stayed at 189,971.52 N and torque rounded to 0.000 N·m. At
0.01 and 0.1 m/s the torques were −0.482 and −5.228 N·m.

### Cost and integration error

Use eight workers, a warm-up and 51 timed evaluations. Each entry is
the median of three runs of the patch calculation. In one control run
the small vehicles took 595 to 701 µs. The other two control runs
gave medians between 328 and 404 µs.

| Vehicle | Before, µs | After, µs | After, 95th percentile, µs |
|---|---:|---:|---:|
| 12 mixed | 404 | 392 | 418 |
| 15 without spin | 335 | 244 | 248 |
| 15 with spin | 329 | 241 | 253 |
| 100 thin | 3,486 | 1,222 | 1,230 |
| 130 transverse | 5,544 | 5,882 | 5,975 |

The transverse stack has exposed end disks. These parts still require
the full list of obstructions. Each hit on a wall can now require a
height calculation. On the thin stack the containment test removes
most of this work before the patch search.

Compare the patch calculation with 65,536 samples per surface using
the same load rule. Use the same two [direction sets](#partial-wake-coverage)
as before. The table gives maximum errors.

| Vehicle | Directions | Sum of part force errors | Equivalent lever arm |
|---|---:|---:|---:|
| 12 mixed | 61 | 0.0697% | 4.688 mm |
| 15 with spin | 61 | 0.0080% | 1.672 mm |
| 12 mixed | 181 | 0.0756% | 4.596 mm |
| 15 with spin | 181 | 0.0101% | 2.179 mm |

The pressure comparison with the span solution gave a maximum part
force error of 0.0056% and a lever arm error of 0.468 mm. Omitting
contained obstructions can change which patches require subdivision.

In a separate run of the 13 directions, the patch medians ranged
from 1.357 to 1.675 ms on the thin stack and from 4.390 to 7.034 ms
on the transverse stack. At 180 degrees on the thin stack, the patch
median was 1.671 ms. Fixed sampling took 25.126 ms. The fixed method
repeats the containment test for each ray that reaches a leaf. The
patch method can remove that leaf once per part and task group.

### Decision

Keep the separate wall exposure rule in the CPU experiment. It passed
the joint and gap checks. The integration comparisons use the same
geometry and load law in both calculations. They measure numerical
error. The next test lets the loads change the attitude.

## Free flight

Use [the motion test](../../experiments/aero/damping.crs) and
[the vehicles](../../experiments/aero/response.crs). Start 1 km above
the surface in still air. Use a rigid vehicle with a constant mass.
Calculate the air density again at each load evaluation. Apply only
aerodynamic loads. Omit thrust, gravity, contact, control inputs and
elastic motion. Use the flight functions `totalForces` and `advance`
for force and moment sums, velocity and rotation.

### Load time and position

Run each case for eight seconds. Save position, velocity, attitude and
body angular velocity at the end of each 1/60 s interval. Compare all
480 samples. Use the largest angle of rotation between the two sets of
body axes for the attitude error. Use the largest length of the vector
difference for each of the other errors.

1. For the control, calculate loads at the start of each step. Use
   the final velocity for the change in position, as in flight.
2. For the prediction, move the vehicle half a step at the initial
   velocity and angular velocity. Estimate the velocity and angular
   velocity at that time from the previous load calculation. Use
   acceleration in world axes and angular acceleration in body axes.
   Set both to zero at the start of each run.
3. Calculate loads once at the predicted midpoint. Express the force
   and moment in the initial body axes. Restore the initial state and
   apply these loads for the full step.
4. Repeat the prediction with one change. Use the average of the
   initial and final velocities for the change in position. Test this
   rule at 60 and 120 Hz.
5. For the reference, use average velocity at 240 Hz. Calculate loads
   twice per step. Use the first calculation to get the accelerations
   at the start of the step. Use the second calculation at the midpoint
   to advance the vehicle.

Check that the power is negative at the load sample and that total
kinetic energy decreases on every step. Include rotation in both
calculations. Sum power times step duration and compare this work with
the change in kinetic energy. Limit the absolute difference to 0.01%
of the energy loss for the midpoint methods.

### Damping and motion

Use a capsule, two full long tanks and an engine. Start with a
5° angle between the nose and the velocity and zero angular velocity.
For the fin tests, attach four fins to the aft tank. For roll, start
with the nose along the velocity and an angular velocity of 1 rad/s
about the vehicle axis. For the mixed vehicle, keep the displacement
and angle of the radial port fixed. Set the velocity to (12, 163, −8) m/s
and the angular velocity to (−0.2, 0.1, 0.35) rad/s.

The table gives maximum attitude errors in degrees relative to the
240 Hz reference. The prediction columns use average velocity.

| Vehicle and motion | Load at start, 60 Hz | Prediction, 60 Hz | Prediction, 120 Hz |
|---|---:|---:|---:|
| Bare, pitch at 225 m/s | 0.001705 | 0.000009 | 0.000003 |
| Fins, pitch at 225 m/s | 0.31907 | 0.00144 | 0.00030 |
| Fins, yaw at 225 m/s | 0.31907 | 0.00144 | 0.00030 |
| Fins, roll at 225 m/s | 0.45633 | 0.00125 | 0.00036 |
| Fins, pitch at 450 m/s | 0.88737 | 0.00738 | 0.00151 |
| Fins, empty tanks, pitch at 450 m/s | 0.85349 | 0.01229 | 0.00262 |
| 12 mixed | 0.56584 | 0.01380 | 0.00558 |

At 60 Hz with prediction and average velocity, the angle to the
velocity increased to 8.484° on the bare stack. With fins at 225 m/s,
the maximum angle during the last four seconds was 4.175° in pitch
and yaw. The roll rate decreased on every tick to 0.104 rad/s. On
the mixed vehicle the angle reached 50.355°. Total kinetic energy
decreased on every step in all runs. Energy loss alone cannot show
that a vehicle returns to its initial direction.

The empty tanks at 450 m/s gave the largest errors in angular velocity
(0.001385 rad/s), velocity (0.02090 m/s) and position (8.89 mm) with
prediction and average velocity at 60 Hz. The work error was 0.00341%
of the energy loss. The control gave 0.28563%. These checks compare
numerical methods with the same aerodynamic law.

### Position error

In the empty tank test, the control gave a maximum position error of
6.318 m. Prediction alone reduced the error to 3.003 m. The final
velocity gives too little travel during deceleration. With average
velocity, the error decreased to 8.89 mm at 60 Hz and 2.51 mm at
120 Hz. In a separate check, increase the reference rate to 480 Hz.
The 60 Hz error was 8.62 mm. The difference between the two reference
positions reached 0.924 mm.

### Wall division

Replace the two tanks with 96 sections of the same total length.
Give each section 1/48 of the mass of one full tank. Calculate the
mass, center of mass and inertia tensor again and check that all three
agree with the original stack. Start at (0.4, 225, 0) m/s with an
angular velocity of (0, 0, 0.1) rad/s. The lateral velocity changes
sign along the vehicle. Use prediction and average velocity at 60 Hz.
The angle to the velocity reached 36.146°. At all 480 samples, the
two positions agreed within 1 µm and the attitudes within 0.000001°.
The angular velocity difference was less than 1e-8 rad/s and the
velocity difference was less than 1e-7 m/s.

### Cost per step

Use eight workers on CPUs 8 to 15. Start the transverse stack at
(70, 160, −50) m/s with an angular velocity of (0.3, 0.2, 0.1) rad/s.
Use one step to prepare each vehicle. Measure the next 51 steps at
60 Hz with prediction and average velocity. Include the surface search,
load calculation, summation, motion and energy checks. Exclude assembly
and storage allocation. Take the median of each statistic from three runs.

| Vehicle | Median, µs | 95th percentile, µs |
|---|---:|---:|
| 12 mixed | 428 | 484 |
| 130 transverse | 5,894 | 6,119 |

The mixed vehicle met the 500 µs median target. The transverse stack
used 35% of a 16.67 ms tick for this calculation alone. In one run
with a single worker, the medians were 2.490 ms and 41.549 ms.

### Decision

Keep midpoint prediction and average velocity in the CPU experiment.
For all seven motion cases the maximum errors at 60 Hz were below
0.05°, 0.003 rad/s, 0.05 m/s and 0.05 m. Using 120 Hz reduced each
error. The reference uses the same surface geometry and load law.
These results measure time integration error.

A stage separation changes the mass, inertia and exposed surfaces.
The next test measures the effect of this change on both bodies.

## Abrupt changes in flight

Run the [event tests](../../experiments/aero/events.crs) with `make bench-aero`.
Use the same air, rigid body and load rules as in [free flight](#free-flight).
Test one change at a time. Use one step at 60 Hz before the change to
get the last midpoint acceleration. Apply the change at the tick boundary.
Save the body states at that time. Start each comparison from these states.

| Change | Initial velocity, m/s | Initial angular velocity, rad/s |
|---|---|---|
| Separate a six-part stack | (30, 450, −25) | (0.25, 0.2, −0.15) |
| Reverse two opposite fins | (0, 450, 0) | (0, 0, 0) |
| Open one side parachute, full tank | (2, −14, 1) | (0.1, 0.2, 0.1) |
| Open the same parachute, empty tank | (2, −14, 1) | (0.1, 0.2, 0.1) |

Use the flight staging command for separation and canopy opening.
At separation the game changes the centers of mass, changes the
inertia tensors and applies the separation impulse. Start the
measurement after these operations. Calculate loads on both bodies
in the same task batch. Each body has its own search tree and motion.
For the fin test, change the angles from +0.12 and −0.12 rad to
−0.12 and +0.12 rad. Keep the angles fixed after the change.

### First tick

Compare four methods at 60 Hz. All four use average velocity to
advance the position. Only the last load calculation advances the body.

1. **Retain.** Use the last midpoint acceleration. At separation,
   give both bodies the acceleration of the old assembly.
2. **Clear.** Set the initial acceleration estimate to zero.
3. **Refresh.** Calculate the acceleration at the start of the tick.
   Use it to predict the midpoint. Calculate the loads again there.
4. **Correct.** Start with the two calculations in Refresh. Use the
   midpoint accelerations to calculate the midpoint velocities again.
   For position and attitude at the midpoint, use the average of the
   initial and new midpoint velocities and angular velocities. Calculate
   the loads a third time at this corrected state.

Use 32 equal steps of Refresh as the reference for the first tick.
Calculate aerodynamic angular impulse from the change in angular
momentum about each center of mass in world axes. Divide the length
of the error vector by the length of the reference impulse.

| Body | Reference, N m s | Retain, % | Clear, % | Refresh, % | Correct, % |
|---|---:|---:|---:|---:|---:|
| Upper stage | 29.592 | 0.0586 | 0.3299 | 0.0536 | 0.0504 |
| Released stage | 85.342 | 0.1826 | 0.2267 | 0.0458 | 0.0045 |
| Fins | 9,220.262 | 0.5750 | 0.4439 | 0.0720 | 0.0184 |
| Canopy, full | 1,594.962 | 0.6235 | 0.6300 | 0.0161 | 0.0043 |
| Canopy, empty | 1,505.972 | 1.9903 | 2.0078 | 0.0932 | 0.0303 |

Set test limits of 0.1% for angular impulse error and 0.01% for
work error relative to kinetic energy loss. Check the two quantities
separately. With Retain, fin reversal gave a work error of 0.00714%
and an impulse error of 0.575%. With Refresh, the empty tank gave a
work error of 0.03506% and an impulse error of 0.0932%. Correct met
both limits on all five bodies.

### Motion after the change

Compare 30 successive ticks, including the first tick. For the
reference, use 16 steps of Refresh per tick after the first tick.
Repeat the reference at half both rates. The largest differences
between the references were 0.000326° in attitude, 0.000017 rad/s
in angular velocity, 0.000013 m/s in velocity and 0.012 mm in position.

Use Correct on the first tick. Test two predictions on the next 29
ticks. Each prediction needs one load calculation per tick.

- Use the last midpoint acceleration as in the free flight test.
- Extrapolate the midpoint acceleration from the last two samples.
  For equal time steps, use twice the latest value minus the previous
  value. Use world axes for linear acceleration and body axes for
  angular acceleration. Use the same midpoint position and attitude
  rule as in Correct. At the change, put the corrected acceleration
  in both history entries for each body. This keeps all samples from
  before the change out of the prediction.

The table gives maximum attitude errors in degrees and work errors
as a percentage of the total energy loss at 0.5 s. For separation,
take the larger error of the two bodies for each quantity.

| Change | Last sample, ° | Extrapolation, ° | Last sample, work % | Extrapolation, work % |
|---|---:|---:|---:|---:|
| Separation | 0.00218 | 0.00127 | 0.001993 | 0.000066 |
| Fin reversal | 0.00098 | 0.00110 | 0.000374 | 0.000016 |
| Canopy, full | 0.00864 | 0.00198 | 0.006972 | 0.000157 |
| Canopy, empty | 0.06498 | 0.00937 | 0.053626 | 0.002425 |

After canopy opening with an empty tank, the last sample gave a
maximum angular velocity error of 0.00329 rad/s. Extrapolation reduced
it to 0.000895 rad/s. After fin reversal, extrapolation increased the
maximum velocity error from 0.000169 to 0.000639 m/s. All four cases
with extrapolation met the motion and work limits.

Repeat the seven eight-second free flight tests with Correct on the
first tick and extrapolation on subsequent ticks. Against the 240 Hz
reference, the maximum errors were 0.01047° in attitude, 0.000578 rad/s
in angular velocity, 0.00207 m/s in velocity and 2.37 mm in position.

### Cost of the first tick

Use eight workers on CPUs 8 to 15. Restore the same state before
each of 51 measurements. Include all surface calculations, integration
and energy checks. Exclude state restoration, assembly changes and
the separation impulse. The table gives the median of three runs in
microseconds. The separation row includes both bodies.

| Change | Retain | Clear | Refresh | Correct | Correct, 95th percentile |
|---|---:|---:|---:|---:|---:|
| Separation | 145 | 148 | 284 | 428 | 437 |
| Fin reversal | 125 | 125 | 249 | 374 | 378 |
| Canopy, full | 174 | 173 | 342 | 510 | 525 |
| Canopy, empty | 172 | 172 | 335 | 499 | 512 |

### Decision

Keep Correct followed by extrapolation in the CPU experiment for
isolated changes. The first tick uses three load calculations. The
full tank canopy test exceeded the 500 µs median target by 10 µs on
that tick. The subsequent ticks use one calculation each.

The fin test holds the command for 30 ticks. If the command changes
on every tick, resetting the history each time would require three
load calculations per tick. The next test compares this method with
predictions that use the command history.

## Repeated fin commands

The results in this section use the original three checks inside
each wall patch in addition to the Gauss points. For results with five
checks, see [wall samples during steering](#wall-samples-during-steering).

Run the [steering tests](../../experiments/aero/steering.crs) with
`make bench-aero`. Use the same rigid body and still air as in the
[free flight test](#free-flight). Start at 450 m/s along the vehicle
axis with zero spin. Take one neutral step with Correct. Then give two
opposite fins equal and opposite commands for 120 ticks at 60 Hz.
The maximum deflection is 0.12 rad in each direction. Apply the command
at the start of the tick. Hold it constant during all steps in that tick.
This test assumes an immediate change of fin angle.

Use the eight-part vehicle with four aft fins and the 12-part mixed
vehicle with the radial port fixed in its displaced position. Test four
inputs on each vehicle.

| Input | Command |
|---|---|
| Alternate | Reverse the angle every tick |
| Hold | Reverse the angle every six ticks |
| Sine | Follow a 2 Hz sine wave |
| Ramp | Move from one limit to the other in 15 equal increments. Hold for 15 ticks. Repeat in the other direction. |

For a separate test, attach a tank on the side of the upper tank
of the eight-part vehicle. Put the four fins at the top of the lower
tank. Put one of the two controlled fins directly below the side tank.
Test all four inputs on this nine-part vehicle.

### Prediction

Test these methods with one integration step per tick.

- **Reset on change.** Use Correct at each command change. Otherwise,
  extrapolate the last two accelerations.
- **Extrapolate.** Use the last two accelerations, including when a
  command changes.
- **Recheck midpoint.** Extrapolate, calculate the loads and use the
  resulting acceleration to correct the midpoint. Calculate the loads
  again at the corrected midpoint.
- **Full fin area.** Correct the extrapolation for the command change
  with a load estimate at each controlled fin's centroid. Use the full
  triangular area for this estimate.
- **Previous exposed area.** Use the same correction with the area
  from the previous load calculation. Sum the surface area times
  the pressure exposure factor on each fin. Use the area before
  projection so the estimate also works at zero incidence.

For the last two methods, let `a1` and `a2` be the latest and preceding
midpoint accelerations. Let `d0`, `d1` and `d2` be the current and two
preceding step durations. Calculate the approximate acceleration
contributions `c0`, `c1` and `c2` from the controlled fins for the three
commands. Use the **same current body state** for all three estimates.
Use the local velocity at the centroid and the panel force law, with
the moment about the center of mass.

```
r = (d0 + d1) / (d1 + d2)
predicted acceleration = a1 + r (a1 - a2) + (c0 - c1) - r (c1 - c2)
```

This removes the extrapolated effect of the old commands and adds the
effect of the current command. Apply the correction to world linear
acceleration and body angular acceleration. Use the result only to
predict the midpoint. Calculate all surface loads once at that midpoint
with the current angles, geometry and exposure. Advance the vehicle
with those loads.

For two more tests, use the previous exposed area and
choose the step count at the start of each tick. Multiply the initial
angular speed by the tick duration and convert the result to degrees.
Use one step plus one for each complete 0.5° of rotation. Repeat with
0.125°. Limit both tests to eight steps per tick. The actual rotation
per step can exceed the selected angle.
Update the two command and acceleration samples after each step.
For comparison, also use eight fixed steps on the nine-part vehicle.

### Measurements

Use Refresh at 16 steps per tick as the reference for the eight-part
and 12-part vehicles. Use 64 steps per tick for the nine-part vehicle.
Repeat each reference at half the step count. Compare the results at
the same 120 tick boundaries.

- Get the angular impulse vector from the change in angular momentum
  about the center of mass in world axes. Divide the largest tick error
  by the largest reference impulse magnitude.
- Sum the impulse error vectors from the start through each tick. Divide
  the largest magnitude of this running sum by the sum of all reference
  impulse magnitudes. This measure detects errors that cancel later.
- Project each impulse on the first controlled fin's span direction
  at the start of the tick. Compare the amplitude and phase of this
  signal with the reference at the command frequency. Convert phase
  error to equivalent time. A positive value indicates a delay relative
  to the reference. For alternating commands, only the sign and amplitude
  are available at 60 Hz. Check that the sign agrees.
- Add the absolute differences between aerodynamic work and the change
  in kinetic energy on each tick. Divide by the total kinetic energy loss.

### Accuracy at 60 Hz

The table gives the largest errors over the eight runs on the eight-part
and 12-part vehicles. The last column excludes alternating commands.

| Method | Peak impulse, % | Running sum, % | Work, % | Absolute phase error, µs |
|---|---:|---:|---:|---:|
| Reset on change | 0.03949 | 0.00376 | 0.000050 | 11.71 |
| Extrapolate | 1.28183 | 0.03730 | 0.013626 | 12.06 |
| Recheck midpoint | 0.03975 | 0.00376 | 0.000032 | 11.96 |
| Full fin area | 0.08365 | 0.00387 | 0.001062 | 13.17 |
| Previous exposed area | 0.04159 | 0.00380 | 0.000064 | 12.99 |
| 0.5° | 0.02703 | 0.00380 | 0.000064 | 10.02 |
| 0.125° | 0.02703 | 0.00252 | 0.000064 | 2.55 |

The two reference rates differed by at most 0.00244% of the peak
impulse. Extrapolation alone gave the largest errors on alternating
commands. On the 12-part vehicle, using the previous exposed area
decreased the peak error from 0.71466% to 0.01487%. The amplitude error
decreased from 0.87437% to 0.00950%. Both methods calculated all surface
loads once per tick.

### Rapid rotation

On the nine-part vehicle, the reference angular speed reached 6.30 rad/s
during the ramp test. The exposed area of the first fin varied from
0.026 to 0.666 m². Even Reset on change gave a peak impulse error of
0.386% with the ramp. Rechecking the midpoint gave 0.388%. More load
calculations at one midpoint could not resolve the motion within the tick.

| Input | Method | Steps in 2 s | Peak impulse error, % | Maximum attitude error, ° | Maximum spin error, rad/s |
|---|---|---:|---:|---:|---:|
| Alternate | Previous exposed area | 120 | 0.14577 | 0.02744 | 0.001650 |
| Alternate | 0.5° | 341 | 0.22006 | 0.01259 | 0.000368 |
| Alternate | 0.125° | 749 | 0.04924 | 0.00244 | 0.000072 |
| Alternate | Eight fixed steps | 960 | 0.01636 | 0.00202 | 0.000062 |
| Hold | Previous exposed area | 120 | 0.24649 | 0.06545 | 0.002381 |
| Hold | 0.5° | 519 | 0.09112 | 0.01545 | 0.000371 |
| Hold | 0.125° | 860 | 0.03960 | 0.00341 | 0.000116 |
| Hold | Eight fixed steps | 960 | 0.04032 | 0.00125 | 0.000078 |
| Sine | Previous exposed area | 120 | 0.36566 | 0.02715 | 0.001125 |
| Sine | 0.5° | 567 | 0.07455 | 0.00462 | 0.000151 |
| Sine | 0.125° | 890 | 0.04324 | 0.00421 | 0.000207 |
| Sine | Eight fixed steps | 960 | 0.04299 | 0.00254 | 0.000148 |
| Ramp | Previous exposed area | 120 | 0.39293 | 0.10938 | 0.005311 |
| Ramp | 0.5° | 616 | 0.05347 | 0.02560 | 0.000900 |
| Ramp | 0.125° | 881 | 0.05662 | 0.00268 | 0.000096 |
| Ramp | Eight fixed steps | 960 | 0.05649 | 0.00174 | 0.000063 |

The two reference rates differed by 0.01211% of peak impulse on the
sine test and 0.05125% on the ramp test. The latter difference is
large enough to prevent a ranking of the subdivision methods by
peak impulse error on the ramp.

In a separate run, increase the sine reference to 128 steps per tick
and the ramp reference to 256. With the 0.5° rule,
the peak errors were 0.07984% and 0.05763%, respectively. With eight
fixed steps, the peak errors were 0.03768% and 0.06074%. The ramp
references at 128 and 256 steps differed by 0.00609%.

With the 0.125° rule and 128 reference steps, the peak errors for
Alternate, Hold, Sine and Ramp were 0.05325%, 0.03483%, 0.03792% and
0.06693%. These tests change the time step only. All references use
the same surface grid as the test.

### Torque on the lower tank

The 0.5° rule met the 0.1% peak impulse target in the first ten tests.
The two additional tests used Alternate and Hold on the nine-part
vehicle. Alternate gave a peak error of 0.22006%. The difference between
the references at 32 and 64 steps was 0.00586%.

The largest error occurred on tick 48 of Alternate. At the start of
that tick, the 32-step reference had an angular speed of 0.635 rad/s
and an incidence of 29.74°. This speed gives two steps with the 0.5°
rule and five with the 0.125° rule.

In a separate test, use the same 32 midpoint states from this tick.
At each midpoint, calculate the torque of the lower tank about the
vehicle center of mass in body axes. Change only the number of initial
surface cells on this tank. Keep the same cell subdivision rule. Use
the original grid to advance the body in all cases. The first column
gives the cell counts around the tank and along its length.

| Grid | Largest change between consecutive samples, N·m | Largest difference from the finest grid, N·m |
|---|---:|---:|
| 32 × 6 | 5745 | 5472 |
| 64 × 12 | 1208 | 421 |
| 128 × 24 | 1207 | 102 |
| 256 × 48 | 1195 | 46 |
| 512 × 96 | 1174 | 0 |

Between samples 24 and 25 the torque changed by 5745 N·m on the
original grid and 1121 N·m on the finest grid. The change in surface
resolution removed most of this jump at the same time step.
A smaller time step alone still integrates the jump on the original grid.

The two largest jumps came from the same wall cell. Its zero-based
indices are 15 around the tank and 3 along its length. At sample 24,
one of its four Gauss points had a pressure exposure factor of 0.21867.
At samples 25 to 27, all four Gauss points, all four corners and the
three points on the middle row gave 1. The
[cell test](../../experiments/aero/coverage.crs) accepted the full cell.
A separate scan along the middle column still found partial exposure
in the lower half. At sample 28, the center point gave 0.16317 and
subdivision resumed. The force along the body x-axis went from 8043 N
to 9653 N at the first change and from 9668 N to 8059 N at the second.

### CPU time for steering

Use eight workers on CPUs 8 to 15. Measure each of the 120 ticks
after the neutral step. Include the command change, prediction, all
surface calculations and body integration. Exclude assembly, storage
allocation and the accuracy comparison. For each statistic take the
median of three runs. Values are in microseconds.

For Alternate on the 12-part vehicle, each reset uses three full
load calculations. Recheck midpoint uses two. The next two methods
that use the fin area need only one.

| Method | Peak impulse error, % | Median | 95th percentile |
|---|---:|---:|---:|
| Reset on change | 0.01244 | 1135 | 1271 |
| Extrapolate | 0.71466 | 382 | 430 |
| Recheck midpoint | 0.01212 | 759 | 845 |
| Full fin area | 0.06982 | 385 | 427 |
| Previous exposed area | 0.01487 | 385 | 430 |
| 0.5° | 0.01487 | 404 | 746 |
| 0.125° | 0.01487 | 1143 | 2486 |

With the previous exposed area and one step per tick, the medians for
all four inputs were 129 to 134 µs on the eight-part vehicle and 383
to 401 µs on the 12-part vehicle. The largest 95th percentiles were
152 µs and 463 µs, respectively.

For the nine-part vehicle, each entry gives the median and the 95th
percentile in microseconds.

| Input | Previous exposed area | 0.5° | 0.125° | Eight fixed steps |
|---|---:|---:|---:|---:|
| Alternate | 221 / 288 | 471 / 1427 | 1521 / 2104 | 1717 / 2240 |
| Hold | 219 / 283 | 700 / 1685 | 1611 / 2059 | 1720 / 2305 |
| Sine | 220 / 280 | 1079 / 1723 | 1679 / 2155 | 1725 / 2206 |
| Ramp | 229 / 279 | 1234 / 1837 | 1745 / 2168 | 1773 / 2224 |

### Decision

Keep the correction from the previous exposed area in the CPU test.
With one step it met the peak impulse and 500 µs median targets for
the eight-part and 12-part vehicles. It missed the impulse target
on all four inputs with the nine-part vehicle.

Use the 0.125° rule as an accuracy check. In all 12 tests the peak
impulse error stayed below 0.1%. The running sum and work errors
stayed below 0.01%. The maximum attitude and spin errors stayed
below 0.05° and 0.003 rad/s. The amplitude error stayed below 0.1%
and the absolute phase error stayed below 100 µs where measurable.
The median cost exceeded 500 µs on both asymmetric vehicles.

Keep the flight model unchanged. Test a check for partial exposure
between the sample points on cells with a possible obstruction.
Compare torque at identical body states on tick 48 first. Then repeat
the 12 flights with one load calculation per tick. Include other
positions of the side tank to test the effect of grid alignment.

## Wall samples during steering

### Check of partial exposure

Use the four Gauss points for the loads. On a wall patch with a
possible obstruction, check the pressure exposure at the corners
and the Gauss points as before. If the range is still below 0.15,
check five more points on the initial patch. Use the center and
the midpoints between adjacent Gauss points. These nine interior
positions form a three by three grid. The five extra values control
subdivision only.

[The wall test](../../experiments/aero/resolution.crs) repeats Alternate
on the nine-part vehicle at 32 steps per tick. At the 32 midpoints
of tick 48, calculate the torque of the lower tank about the vehicle
center of mass. Use the same state and fin command for a second
calculation with 65,536 surface samples per face. Check that the
largest difference is below 1500 N·m and the largest change between
consecutive patch calculations is below 2000 N·m.

| Interior checks in addition to the Gauss points | Largest change, N·m | Largest difference, N·m |
|---|---:|---:|
| Center and two points along the circumference | 5745 | 5543 |
| Center and four points halfway to the edges | 1610 | 1045 |
| Center and four midpoints between Gauss points | 1235 | 656 |

In a separate replay, keep all 32 body states from the original test
fixed. Compare the new rule with the 512 × 96 grid from the
[lower tank test](#torque-on-the-lower-tank). The largest difference
decreased from 5472 to 390 N·m. The change between samples 24 and 25
was 1108 N·m with the new rule and 1121 N·m with the fine grid.

The halfway points failed the mixed vehicle test for convergence.
With a reference at 240 Hz, the maximum position error increased
from 1.487 mm at 60 Hz to 1.560 mm at 120 Hz. With the midpoints
between Gauss points, it decreased from 1.471 to 0.215 mm. With a
960 Hz reference, it decreased from 1.633 to 0.560 mm. Use the
midpoints between Gauss points in the CPU experiment.

### Effect of the tank position

Run the four [commands](#repeated-fin-commands) again. Use the
previous exposed area and one load calculation per tick. Move the
side tank around the upper tank by one and two assembly slots.
Keep the fins in place. This changes the mass distribution, the
motion and the position of the shadow relative to the grid.

The table gives peak angular impulse error in percent. Each entry
gives the original result followed by the result with five checks.
Use 64 reference steps per tick for this comparison. The regular
benchmark uses 32 for the two additional tank positions. The largest
difference between 32 and 64 steps with five checks was 0.01941%
for these positions and 0.05195% for the original position.

| Side tank angle | Alternate | Hold | Sine | Ramp |
|---|---:|---:|---:|---:|
| 0° | 0.14577 / 0.14289 | 0.24649 / 0.25130 | 0.36566 / 0.31583 | 0.39293 / 0.39186 |
| 15° | 0.30006 / 0.30380 | 0.29479 / 0.24161 | 0.29664 / 0.29686 | 0.36607 / 0.37333 |
| 30° | 0.18578 / 0.15452 | 0.26833 / 0.27127 | 0.20761 / 0.20702 | 0.28731 / 0.23924 |

None of these 12 flights met the 0.1% target. The eight-part and
12-part controls still met it with maximum errors of 0.04159% and
0.02088%, respectively.

For a separate cost comparison, run five pairs of tests on CPUs
16 to 23. Reverse the order of the two rules on each run. Measure
120 ticks per command after one neutral tick. For each statistic,
take the median of the five runs. The table gives the largest value
over the four commands. All times are in microseconds.

| Parts and tank angle | Original median | New median | Original 95th percentile | New 95th percentile |
|---|---:|---:|---:|---:|
| 8 | 144 | 146 | 175 | 178 |
| 12 | 435 | 444 | 510 | 513 |
| 9 at 0° | 246 | 248 | 305 | 309 |
| 9 at 15° | 258 | 260 | 347 | 351 |
| 9 at 30° | 263 | 267 | 345 | 350 |

### Error from the time of the load calculation

At each reference step, the solver has the torque at the start of
the step. Take the torque in world axes at the middle of the tick.
Multiply by the tick duration and compare with the change in angular
momentum over the tick. Repeat with the mean of the values at one
quarter and three quarters of the tick. For four samples, use the
odd eighths. Use the same normalization as for peak impulse error.

This test removes the error from predicting the midpoint and from
following a different trajectory. Each row uses the same surface
grid and the same reference motion for all three calculations.
The table gives errors in percent for the original tank position
with 64 reference steps per tick.

| Input | One sample | Two samples | Four samples |
|---|---:|---:|---:|
| Alternate | 0.16830 | 0.04846 | 0.03111 |
| Hold | 0.23918 | 0.11490 | 0.08359 |
| Sine | 0.31675 | 0.15088 | 0.07268 |
| Ramp | 0.40645 | 0.33248 | 0.27670 |

Even with the reference midpoint, one load calculation missed
the target for all four inputs. The largest error with one sample
was 0.02366% on the eight-part control and 0.02200% on the 12-part
control.

### Comparison at identical body states

For a separate test, use the nine-part vehicle with the original
tank position. Advance the body with Refresh at 32 steps per tick
and the five checks. At the same body states, calculate the torque
in world axes with each test grid. Use the same fin commands. Only
the standard grid supplies the loads for the next step.

Use 16 equally spaced samples per tick at the odd multiples of
1/32 of the tick duration. Average the torque on a grid with eight
times as many cells along each axis on every surface. Use the
largest magnitude of this average over the flight as the scale
for all errors below.

First compare the torque at the **same tick midpoint** on each grid.
Use 16 times the original number of cells along both axes for the
comparison value. The table gives the largest vector difference as
a percentage of the scale. The standard grid has 32 × 6 wall cells
and 8 × 4 fin cells. The first three rows keep the standard fin grid.

| Initial grid | Alternate | Hold | Sine | Ramp |
|---|---:|---:|---:|---:|
| Standard | 0.45184 | 0.54249 | 0.67182 | 0.57068 |
| 32 × 12 on round parts | 0.39722 | 0.36138 | 0.29155 | 0.30237 |
| 64 × 6 on round parts | 0.30878 | 0.28497 | 0.18864 | 0.25577 |
| Twice the count on each axis | 0.15308 | 0.18266 | 0.18248 | 0.11366 |
| Four times the count on each axis | 0.05682 | 0.06367 | 0.05222 | 0.04712 |
| Eight times the count on each axis | 0.02459 | 0.01977 | 0.01645 | 0.02803 |

The lower tank gave the largest part torque difference at the worst
midpoint of each flight. On Sine at tick 53 the difference for that
tank was 5943 N·m. On Hold at tick 60, wall cell (14, 3) had full
exposure at all nine interior points and all four corners. A point
on the upper edge at the right Gauss coordinate had a pressure
exposure factor below 0.2. Dividing this cell into 8 × 8 cells
changed its torque by 2399 N·m.

Next compare the **mean torque over a tick** with the 16 samples
on the grid with eight times the count on each axis. Use the
midpoints of equal time intervals for each test. The errors below
include both time and surface sampling.

| Grid | Samples per tick | Alternate | Hold | Sine | Ramp |
|---|---:|---:|---:|---:|---:|
| Standard | 1 | 0.45862 | 0.54763 | 0.67770 | 0.57589 |
| Standard | 16 | 0.45172 | 0.61780 | 0.48480 | 0.45836 |
| Four times per axis | 16 | 0.04247 | 0.04526 | 0.02642 | 0.02476 |
| Eight times per axis | 1 | 0.02943 | 0.08746 | 0.05710 | 0.13625 |
| Eight times per axis | 2 | 0.01273 | 0.07199 | 0.03249 | 0.03150 |
| Eight times per axis | 8 | 0.00144 | 0.00244 | 0.00575 | 0.00412 |

On the standard grid, 16 samples missed the 0.1% target on all
four flights. With the fine grid, the ramp still missed the target
at one sample. These differences measure numerical error for the
specified force law. The fine grid also has sampling error.

### Local subdivision

Use the same midpoint states to test two changes separately.

- On a wall cell that would pass the exposure check, also check
  the two ends of each of the three interior rows and columns.
- For a wall cell that requires an exposure check and has a fin
  in its list of possible obstructions, divide the cell along both
  axes. Apply the usual integration rule to each new cell. Also
  test an increase in the number of cells on the fins themselves.

Use the same midpoint comparison with 16 times the original cell
count on each axis. Each entry gives the maximum error in percent.

| Rule | Alternate | Hold | Sine | Ramp |
|---|---:|---:|---:|---:|
| Additional edge checks | 0.45186 | 0.46360 | 0.61499 | 0.42888 |
| 2 × 2 wall cells | 0.15920 | 0.16210 | 0.19199 | 0.14367 |
| 4 × 4 wall cells | 0.17668 | 0.15684 | 0.10769 | 0.16097 |
| 4 × 4 wall cells and 16 × 8 fin grid | 0.06358 | 0.10032 | 0.06578 | 0.08180 |
| 4 × 4 wall cells and 32 × 16 fin grid | 0.06273 | 0.09954 | 0.06501 | 0.06174 |

The difference between the last two results on Hold is smaller than
the difference between the two finest reference grids. Use the
16 × 8 fin grid for a separate flight and cost check.

Use one load calculation per tick with the previous exposed area.
Compare with Refresh on the same local subdivision at 32 steps per
tick. For both control vehicles use 16 reference steps. Measure one
run on CPUs 16 to 23. Include the command, prediction and integration
in each time. The table gives the results for the original side tank
position.

| Input | Peak impulse error, % | Median, µs | 95th percentile, µs |
|---|---:|---:|---:|
| Alternate | 0.06366 | 413 | 685 |
| Hold | 0.08909 | 428 | 597 |
| Sine | 0.08004 | 427 | 692 |
| Ramp | 0.15627 | 421 | 685 |

The ramp also gave an attitude error of 0.115° and an absolute
phase error of 171 µs. The median time was 317 to 365 µs on the
eight-part control and 714 to 743 µs on the 12-part control.

Repeat the test with the two additional side tank positions.

| Angle | Alternate, % | Hold, % | Sine, % | Ramp, % | Range of median times, µs |
|---|---:|---:|---:|---:|---:|
| 15° | 0.07038 | 0.27033 | 0.16597 | 0.29093 | 448 to 480 |
| 30° | 0.10607 | 0.09679 | 0.17212 | 0.15860 | 464 to 498 |

### Decision

Keep the five interior checks in the CPU experiment. They remove
the jump on tick 48 at a small cost. Keep the standard cell counts.
The extra subdivision missed the impulse target on seven of the
12 flights with a side tank. It also exceeded the median time target
on the mixed control vehicle. Keep flight physics unchanged.

The [flight accuracy audit](aerodynamic-audit.md#decision-for-the-next-test)
gives priority to force calibration and cost per tick. If a missed
shadow changes a flight result, find where the projected edges of an
obstruction cross a wall cell. Use the crossings to divide the integration lines.
Check both entry and exit when both ends of a line are clear. Measure
the error on the same body states before another flight comparison.
Use Sine at tick 53 and Hold at tick 60 as checks for missed shadows.
Use the ramp to test whether two samples of the affected loads per
tick are necessary.
