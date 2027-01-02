<!-- SPDX-License-Identifier: Apache-2.0 -->

# Depth tests on retained tank ends

[Research record](README.md) · Results apply to the test conditions in this report.

The [empty span test](aerodynamic-spans.md#remaining-depth-tests)
found 2,002,754 depth tests on tank end caps at 1° pitch.
These caps stay in the mesh to preserve the [depth order at axial
joints](aerodynamic-instances.md#procedure). Test whether the surfaces
of other parts hide a complete span of a cap. The [flight model](../aerodynamic-flight.md)
uses this depth test.

## Procedure

Run `make bench-aero`. Find "Cap samples" and "Depth blocks".

1. Get the range of retained cap triangles for each group of copies.
   Sum their projected areas. Multiply each area by the number of
   copies. Stop the sum when it reaches the area of the image.
2. If the sum is smaller than the image area, use the indexed raster
   in its original drawing order. The extra pass to read the depth
   buffer costs one read per image pixel. Use area only to estimate
   this cost relative to the number of cap samples.
3. Otherwise, draw all surfaces except the retained caps first.
   Keep the original triangle IDs. In each raster task, find the
   minimum depth in each block of eight adjacent pixels in a row.
   Include empty pixels and the last partial block. Each task owns
   complete blocks. The tasks need no additional synchronization.
4. Draw the retained caps in the same task. Use the original
   [phase index](aerodynamic-spans.md#method) and column limits.
   For spans of four or more samples, compare the maximum span depth
   with the minimum depth of each block that the span touches.
   Skip the span only if every block minimum is strictly greater.
5. For all other spans, use the original pixel tests. At equal
   depth, the lowest logical triangle ID wins. Apply the original
   load reduction after both passes.

The [depth calculation](../../src/aero/native/depth.crs) uses the same
single-precision operations as the pixel loop. Depth varies linearly
along a span. For a positive slope, the last sample has the maximum
depth. For a negative or zero slope, use the first sample. The block
minimum includes samples outside the span. These samples can prevent
rejection. As the tasks draw the caps, pixel depths can only increase.
The earlier minimum stays a lower bound.

## Checks

The [audit](../../experiments/aero/instance_tests.crs) forces the depth
test even when the projected area is small. For each skipped sample,
calculate the original depth and require a strictly nearer surface.
Compare the serial audit and the parallel depth test with the
unfiltered depth buffer from the indexed raster. Require equal depth
and triangle ID at every pixel and equal area, force and moment for
each part.

| Vehicle | Pitch | Azimuth | Pixel budget | Cap samples | Skipped |
| --- | ---: | ---: | ---: | ---: | ---: |
| 34 parts, side tanks | 65° | 0° | 512² | 326,102 | 123,118 |
| 1,000 parts, stack | 70° | 15° | 512² | 23,738 | 4,372 |
| Stack | 1° | 15° | 512² | 2,002,754 | 1,736,527 |
| Stack | 0° | 0° | 255² | 1,013,826 | 740,454 |
| Stack | 0.0001° | 90° | 257² | 1,035,328 | 731,502 |
| Stack | 179.9999° | 45° | 256² | 1,024,748 | 723,008 |
| Stack | −1° | 270° | 511² | 1,985,628 | 1,717,352 |
| Stack | 89.999° | 0° | 1,024² | 0 | 0 |
| Stack | 70° | 15° | 2,048² | 378,100 | 328,636 |

All 6,104,969 skipped samples passed the strict depth check.
The largest grid splits rows across raster tasks. The area selection
also passed the [370 structural comparisons](aerodynamic-instances.md#accuracy).

## Block width

Use the same 1° stack view at 512² for each width. Change
`depthBlock` and rebuild. The first implementation tested for a
depth table inside the loop over copies. The table gives the
median time for that implementation and its indexed control in
the same executable.

| Pixels per block | Skipped samples | Indexed, µs | With blocks, µs | Saving, µs |
| ---: | ---: | ---: | ---: | ---: |
| 4 | 1,799,053 | 3,071 | 2,741 | 330 |
| 8 | 1,736,527 | 3,128 | 2,794 | 334 |
| 16 | 1,684,547 | 3,128 | 2,808 | 320 |
| 32 | 1,626,112 | 3,130 | 2,814 | 316 |

Use eight pixels per block. Four and eight gave similar savings.
Eight needs half the storage of four for full blocks.

## Timing

Use a Threadripper PRO 7995WX, CPUs 48–55, eight workers and Crust
`7784a16`. Use a 512² pixel budget. Run one warm-up and 51 timed
passes per case. Take the median of three runs. Include preparation,
the depth table, rasterization and reduction. Exclude catalog
construction, serial reference calculations and audits.

The final implementation selects the loop once for each row
intersection. The two loops share the column and pixel calculations.
Use four cases in the same executable to separate the costs.

- **Indexed** uses the original drawing order with the phase index.
- **Late caps** draws the retained caps last and tests each sample.
- **All caps** builds the block table whenever there are retained caps.
- **Area selection** uses the projected area test.

The previous column gives the indexed time in the executable from
before this experiment. Alternate the two executables for each run.

| Parts | Pitch | Azimuth | Previous p50, µs | Indexed p50, µs | Late caps p50, µs | All caps p50, µs | Area selection p50, µs | Area selection p95, µs |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | 40° | 135° | 471 | 473 | 473 | 473 | 473 | 480 |
| 1,000 | 70° | 15° | 2,034 | 2,063 | 2,067 | 2,090 | 2,062 | 2,083 |
| 1,000 | 1° | 15° | 3,065 | 2,852 | 2,856 | 2,653 | 2,654 | 2,669 |

At 1°, the total saving was 411 µs. The indexed control accounted
for 213 µs of this change. Area selection saved a further 198 µs.
At 70°, area selection avoided the cost of the depth table.
The total time still increased by 28 µs from the previous executable.
The 12-part vehicle used the direct raster in all cases.
Both stack views exceeded the [1 ms target for a complete physics tick](../vehicle-physics.md#timing-experiment-and-decision).

### Change of pitch

Repeat the stack test at 15° azimuth and 512² pixels. Use
`phaseCase` and the three indicated `faceTrial` modes in a separate
run. Keep the same processor settings and repetition counts.
The times are medians in microseconds.

| Pitch | Cap samples | Indexed | All caps | Area selection |
| ---: | ---: | ---: | ---: | ---: |
| 0° | 4,098,688 | 1,738 | 1,342 | 1,343 |
| 1° | 2,002,754 | 2,847 | 2,649 | 2,647 |
| 3° | 981,750 | 2,815 | 2,746 | 2,746 |
| 6° | 554,389 | 2,708 | 2,678 | 2,678 |
| 9° | 385,032 | 2,630 | 2,618 | 2,620 |
| 12° | 293,738 | 2,598 | 2,596 | 2,596 |
| 15° | 235,377 | 2,431 | 2,439 | 2,436 |
| 30° | 111,645 | 2,274 | 2,293 | 2,272 |
| 70° | 23,738 | 2,051 | 2,079 | 2,052 |
| 179° | 2,002,750 | 2,908 | 2,678 | 2,680 |

The block test saved 396 µs at 0°. At 12°, the saving fell
to 2 µs. At 15°, the test increased the time by 8 µs.
The projected area criterion selects the cheaper method on each
side of this transition without a pitch limit.

See the [four-lane SIMD test](aerodynamic-simd.md) for the number
of adjacent pixel tests that remain after depth rejection.
