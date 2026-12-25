# Parallel geometry for direct pressure

Use one task per range of 128 parts for the next test on uniform
strips. Calculate the cylinder section for each row in the raster
task. At 1° on the large stack, the median time for the pressure
pass decreased from 1,312 to 786 µs. The 95th percentile decreased
from 1,331 to 800 µs. The [1 ms target](vehicle-physics.md#timing-experiment-and-decision)
applies to the complete physics tick. Flight still uses the
[part force model](../src/sim/forces.crs).

## Procedure

Run `make bench-aero`. Find "Projection at 40". For a check with
one worker, run `./build/aero-bench --single-worker --test`.
The [test](../experiments/aero/partition.crs) uses the
[direct pressure law](aerodynamic-experiment.md#test-conditions)
and a 512² pixel budget. Keep the same grid, depth test, part order,
tile size and binary reduction for all runs. Exclude wake recovery.

Use the [original strips](aerodynamic-tiles.md) as the control.
Require exact agreement with a serial run of the control for the
area, force and moment on each part. Compare the time for the complete
pressure pass on the 1,000-part stack at 1° and 70°. Check the cost
on a 15-part vehicle and a diagonal column of tanks. Reject a separate
pass for row geometry if it increases the time for both stack cases.

## Work and dependencies

The [projection](../experiments/aero/sections.crs) uses one Crust
task per range of part indices. The range size is independent of
the grid and worker count. Each task reads the vehicle state, including
parents outside its range. It writes the following data in its own range.

- The bounds of the projection of all parts in the range.
- The upper and lower axial limits for each part.
- A group for consecutive parts with the same transverse center,
  radius and cap visibility. End each group at the range boundary.

Wait for the ranges and combine their bounds to set the grid spacing.
The test compares two methods to calculate wall positions and normals.

1. In each raster task, calculate the wall profile once per group
   that intersects the row. Use this profile for all parts in the
   group. Each part keeps its own ends and load index.
2. In a separate pass, assign one task per 1,024 pairs of groups
   and rows. Store four numbers per pair. Wait for these tasks
   before rasterization. Read a profile only for a row inside
   the transverse bounds of its group.

Each raster task initializes its own part load array. This removes
the two serial passes that counted and assigned parts to strips.
Clip each projected interval to the tile. Store a chord and test
its depth only if the interval contains a pixel center. The
[reduction](../experiments/aero/reduction.crs) waits for each pair
of children and adds loads in a fixed order.

The separate pass reserves 32 bytes per group and row. Both methods
reserve one chord and one load entry per part and tile. The original
strips reserve these entries only for parts that can intersect the
tile. On a sparse projection, the new methods also check each group
on every row. To reduce these checks, build a list of groups in
each tile task from the transverse limits. Keep the part order
when removing groups outside the tile.

## Results

Use a Threadripper PRO 7995WX, CPUs 16–23, eight workers and Crust
`7784a16`. Use one warm-up and 51 timed passes. Take the median of
three runs. Reuse storage and rebuild the geometry in each pass.
Include projection, tile setup, submission, waits and reduction.
Exclude the structural solver. Times are median microseconds.

The inline column uses the same groups of up to 128 parts as the
two task columns. Only the projection runs on the host in this
column. The last column also uses tasks for row geometry.

| Vehicle and pitch | Original strips | Inline | Projection tasks | Both passes in tasks |
|---|---:|---:|---:|---:|
| 15 parts, 40° | 109 | 111 | 112 | 116 |
| 15 parts, 56° | 126 | 127 | 128 | 135 |
| 1,000 parts, 70° | 623 | 489 | 459 | 476 |
| 1,000 parts, 1° | 1,312 | 820 | 786 | 800 |
| 34 parts, diagonal, 0° | 58 | 66 | 66 | 71 |

At 1°, preparation took 186, 35, 19 and 36 µs in table order.
The change to groups, local tile setup and early rejection of empty
intervals saved 492 µs with inline projection. Parallel projection
saved another 34 µs. The separate pass for row geometry increased
the total by 14 µs. With one worker on CPU 32, the control took
6,914 µs and the projection tasks took 4,537 µs.

Compare range sizes with row geometry in each raster task.

| Parts per task | Tasks for 1,000 parts | 70° median µs | 1° median µs |
|---|---:|---:|---:|
| 32 | 32 | 457 | 788 |
| 64 | 16 | 458 | 785 |
| 128 | 8 | 459 | 786 |
| 256 | 4 | 465 | 792 |
| 512 | 2 | 468 | 796 |

The first three sizes were within 3 µs of each other on both views.
Use 128 to reduce the task count and the number of group boundaries.
A 15-part vehicle uses one projection task.

## Load checks

Both methods matched the control on all timed passes. Also check
91 pitches from 0° to 90° on the 15-part vehicle. Cycle through
azimuths from 0° to 162° in steps of 27°. Test a single tile at
64² on the transverse column and split rows at 2,048² on the large
stack at 70°. All checks passed with one and eight workers.

The pressure at the first mount failure was unchanged at each of
the five timed attitudes. On the stack it was 94,810 Pa at 1° and
170.64 Pa at 70°. At 650 m/s on the 15-part vehicle, all mounts
survived at 40° pitch and 135° azimuth. Parts 9 and 10 failed at
56° pitch and 0° azimuth. These results retain the two
[disagreements with the span reference](aerodynamic-pixels.md).
