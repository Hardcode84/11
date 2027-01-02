<!-- SPDX-License-Identifier: Apache-2.0 -->

# Parallel geometry for direct pressure

[Research record](README.md) · Results apply to the test conditions in this report.

See the [mesh test](aerodynamic-facets.md) for arbitrary part shapes
and the single-precision results.

Use one task per range of 128 parts for uniform strips.
Calculate the cylinder section for each row in the raster task.
Use [tile culling](#tile-culling) to skip empty areas.
In the initial test at 1° on the large stack, the median pressure
pass decreased from 1,312 to 786 µs. The 95th percentile decreased
from 1,331 to 800 µs. The [1 ms target](../vehicle-physics.md#timing-experiment-and-decision)
applies to the complete physics tick. See the
[flight model](../aerodynamic-flight.md) for the calculation in the game.

## Procedure

Run `make bench-aero`. Find "Projection at 40".
The [test](../../experiments/aero/partition.crs) uses the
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

The [projection](../../experiments/aero/sections.crs) uses one Crust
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
[reduction](../../src/aero/native/reduction.crs) waits for each pair
of children and adds loads in a fixed order.

The separate pass reserves 16 bytes per group and row in single
precision. The original test used 32 bytes. Both methods
reserve one chord and one load entry per part and tile. The original
strips reserve these entries only for parts that can intersect the
tile. Without culling, the two projection methods check each group
on every row.

## Initial results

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

## Tile culling

Find "Tile culling" in the output of `make bench-aero`.
Compare the original strips, parallel projection with all groups,
and parallel projection with tile culling. Use 128 parts per projection
task. Keep one task per raster tile and the same reduction tree.
Require exact agreement with the serial control for each part. Require
fewer group checks and fewer scanned pixels on both diagonal columns.
Compare complete pass times on the diagonal columns and on the stack
at both attitudes.

Each projection task counts its groups. It calculates the left and
right limits of each group from all its parts. Parts with the same
wall profile can have different axial limits. The first part alone
can give too small a width.

Each raster task builds a list in part order. Keep groups that can
intersect the interval between the first and last row centers.
For split rows, also test the column limits. Clip the tile to the
outer columns of the retained groups. Use the same column rounding
rule as the depth test. Keep the original pixel centers and areas.
Clear the part loads even if the tile has no columns to scan.

For G groups and T tiles, reserve T × (G + 1) indices in the work
array. Each task owns its list and count. The tasks need no additional
wait. On the 1,000-part stack at 1°, nine groups and 22 tiles use
1,760 bytes for the lists with 64-bit indices.

The group check count is the sum of the list length times the number
of rows in each tile. It excludes the test of each group during list
construction. The pixel count includes the empty pixels between
groups in each clipped tile.

| Vehicle and pitch | Group checks before | After | Pixels before | After |
|---|---:|---:|---:|---:|
| 15 parts, 40° | 360 | 229 | 262,320 | 196,881 |
| 15 parts, 56° | 273 | 240 | 263,900 | 263,900 |
| 1,000 parts, 70° | 585 | 585 | 262,860 | 262,860 |
| 1,000 parts, 1° | 3,150 | 3,150 | 263,200 | 263,200 |
| 34 parts, diagonal | 16,896 | 1,419 | 262,144 | 25,362 |
| 130 parts, diagonal | 66,048 | 3,538 | 262,144 | 14,806 |

At 45° azimuth and 0° pitch, the tank columns cross the image
diagonally. Each strip intersects a short length of the column.
At 1° and 70° on the stack, all groups can intersect each strip.
In these cases the list adds work and skips no pixels.

### Time per pressure pass

Use the same CPU and compiler as in the initial test. Pin eight
workers to CPUs 16–23. Alternate the previous and current test builds
five times. Compare methods within the current build to isolate the
cost of culling. Each run uses one pass with new work arrays and
51 passes with the same storage. Take the median of the five results
for each column. Times are in microseconds.

The first three columns give medians with reused storage.
The last two columns give the 95th percentile with culling and
the first pass with culling. The first pass includes allocation
of the work arrays. The allocator can reuse memory from earlier
tests in the same process.

| Vehicle and pitch | Original strips | All groups | Culling | Culling p95 | First pass |
|---|---:|---:|---:|---:|---:|
| 15 parts, 40° | 111 | 111 | 99 | 104 | 114 |
| 15 parts, 56° | 126 | 125 | 125 | 129 | 148 |
| 1,000 parts, 70° | 623 | 445 | 445 | 456 | 557 |
| 1,000 parts, 1° | 1,308 | 764 | 767 | 783 | 879 |
| 34 parts, diagonal | 58 | 68 | 35 | 38 | 43 |
| 130 parts, diagonal | 69 | 93 | 51 | 64 | 68 |

Culling reduced the median time by 49% and 45% on the diagonal
columns. The change on the stack was 0 µs at 70° and 3 µs at 1°.
The previous build took 67 µs on the short diagonal column and
788 µs on the stack at 1°. With one worker on CPU 32, the short
diagonal column decreased from 276 to 93 µs in the current build.

All three projection methods matched the serial control on the
91 attitudes, the single tile and the split rows. Culling preserved
the pressure at first mount failure for all six timed attitudes.
The two differences from the span reference at 650 m/s remain.
These times apply to the pressure pass alone.

A separate check reused the work arrays while the projection changed.
Use the two diagonal columns and the 11-part vehicle with six boosters.
For each vehicle, increase azimuth from 0° through 359° in steps of
1°. Cycle pitch from 0° through 90° in steps of 1°. Cycle the pixel
budget side through 64, 256, 384, 512 and 513. All 1,080 passes
matched the serial control exactly for part areas, forces and moments.
