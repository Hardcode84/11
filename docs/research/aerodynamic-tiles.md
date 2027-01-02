<!-- SPDX-License-Identifier: Apache-2.0 -->

# Task size for direct pressure

[Research record](README.md) · Results apply to the test conditions in this report.

Use one Crust task per tile. The [direct pressure test](aerodynamic-pixels.md)
uses a target area of 12,288 pixels and a binary reduction tree.
The worker count limits the number of tasks that can run at the same time.
The raster dimensions determine the number of tasks.
See [adaptive sampling](aerodynamic-adaptive.md) for variable pixel
spacing and reduction trees with different branch depths.
See [parallel geometry](aerodynamic-projection.md) for independent
projection tasks and shared cylinder sections.

## Partition and dependencies

For an image of width `W` and height `H`, use full rows when the width
fits the target area `A`. Set the number of raster tasks to
`ceil(W × H / A)`. Divide the rows as evenly as possible. Adjacent
tiles can differ by one row. If a single row exceeds the target,
split each row into pieces of up to `A` pixels. For square tiles of
side `s`, use `ceil(W / s) × ceil(H / s)` tasks. Clip the edge tiles.

The [rasterizer](../../experiments/aero/host.crs) assigns parts to tiles
before it starts the tasks. For a cylinder with a closed cap, use the
range of the visible wall in each row of tiles. The full projected
bounds include much of the hidden cap. At 1° on the large stack,
the tighter bounds reduced the number of part and tile pairs from
1.97 million to about 92,000 for 8 × 8 tiles.

Each raster task owns its depth row and its partial loads. The
[reduction tree](../../src/aero/native/reduction.crs) uses Crust task
events. The first reduction of each group depends only on the raster
tasks in that group. It sums the loads by part. Each higher reduction
depends only on its child reductions. It adds their arrays into the
leftmost array in order. A last group can have fewer inputs.
The host waits once for the task scope. The serial check uses the
same arithmetic order.

For example, the 3,045 × 87 image gives 22 raster tasks. The first
11 pairs can finish independently. The next levels combine adjacent
results. A single remaining result passes directly to its next parent.
There are 21 reduction tasks in total. The first array is the final
output. The other ten arrays each contain one load per part.

## Test conditions

Run `make bench-aero`. Find "Empty tasks" and "Image budget side" in
the output. The [test](../../experiments/aero/tiles.crs) uses four vehicles
and attitudes at 15° azimuth.

- Use 12 long tanks and one booster at 70° pitch.
- Use three long tanks and six boosters at 10°.
- Use the 1,000-part stack at 70° and at 1°.

Compare per-part area, force and moment after every pass. Require
exact agreement with the serial execution of the selected tree.
For other tile boundaries or addition orders, limit the sum of
the absolute differences and vector difference magnitudes to 10⁻⁷
in the test units.

Use a Threadripper PRO 7995WX, CPUs 16–23, and Crust `7784a16`.
Warm each case once and measure 51 passes. The tables give the median
of three runs. Include projection, part assignment, rasterization,
reduction, task submission and waits. Exclude the structural solver
and the rest of the physics tick.

## Scheduling cost

Run the same Crust task submission and wait with empty callbacks.
The median times for 16, 64, 1,024 and 4,096 tasks were 5, 22, 332
and 1,318 µs. A 3,045 × 87 raster needs 4,191 tasks at 8 × 8 pixels
or 1,146 at 16 × 16. The workers can execute tasks during submission.
Do not add the empty task time to the measured pass time.

## Tile shape

Use a 512² pixel budget and the same aspect ratio in each comparison.
First use a serial sum after all raster tasks to isolate the effect of
tile shape. Times are median microseconds per pass on eight workers.

| Tile | One booster | Six boosters | Stack at 70° | Stack at 1° |
|---|---:|---:|---:|---:|
| 8 × 8 | 1,156 | 1,138 | 1,612 | 4,435 |
| 16 × 16 | 342 | 351 | 883 | 2,795 |
| 32 × 32 | 248 | 173 | 657 | 2,222 |
| 64 × 64 | 155 | 143 | 544 | 1,913 |
| 96 × 96 | 152 | 139 | 476 | 1,853 |
| 128 × 128 | 120 | 143 | 487 | 2,317 |
| 192 × 192 | 117 | 167 | 512 | 3,515 |
| 256 × 256 | 145 | 252 | 492 | 4,087 |
| Full rows, 12,288 pixels | 119 | 110 | 605 | 1,252 |

A square tile can split a long interval of constant pressure into many
pieces. Each piece requires another test of the geometry and another
partial load. Full rows avoid this work. On the stack at 70°, a square
tile also avoids assigning all 1,000 parts to each strip. This accounts
for the different results at the two attitudes.

## Reduction and selection

Compare the complete passes with the same raster tasks. Use two,
four or eight inputs per reduction. The serial sum is the control.
Times are median microseconds at 12,288 pixels per tile and a 512²
image budget.

| Reduction | One booster | Six boosters | Stack at 70° | Stack at 1° |
|---|---:|---:|---:|---:|
| Serial | 119 | 110 | 605 | 1,252 |
| Two inputs | 125 | 115 | 605 | 1,252 |
| Four inputs | 122 | 114 | 634 | 1,278 |
| Eight inputs | 122 | 113 | 656 | 1,293 |

With 22 tiles, the binary tree gave the shortest times of the three
trees on the large stack. At 65 tiles it reduced the time from 934
to 821 µs at 70° and from 1,583 to 1,463 µs at 1°. It added 8 and
11 µs on the two smaller vehicles at that tile count.

To select one area, test the binary tree at 256², 512² and 1,024²
pixels. This gives 12 cases. For each case, divide the median time
by the shortest median time for that case. Select the area with the
smallest maximum ratio. This gives equal weight to small and large
vehicles.

| Target pixels per tile | Maximum ratio | Sum of 12 medians, µs |
|---:|---:|---:|
| 4,096 | 4.66 | 14,523 |
| 8,192 | 1.36 | 9,134 |
| 12,288 | 1.21 | 8,392 |
| 18,432 | 1.47 | 8,538 |
| 36,864 | 2.48 | 9,205 |

The selected area gave 6, 22 and 86 raster tasks at the three image
sizes. An area of 36,864 gave shorter times on the large stack at
512². At 256² it gave only two raster tasks. The selected area still
exceeded the [complete tick target](../vehicle-physics.md#timing-experiment-and-decision)
on the stack at 1° and 512².

The tree has a cost for each dependency and each partial array. Its
benefit depends on the number of parts and tiles. Keep the serial sum
in the experiment to measure this cost. See the [flight test](../aerodynamic-flight.md) for the complete calculation.
