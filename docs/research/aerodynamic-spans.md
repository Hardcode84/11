<!-- SPDX-License-Identifier: Apache-2.0 -->

# Empty spans in the pressure raster

[Research record](README.md) · Results apply to the test conditions in this report.

The [shared projection test](aerodynamic-instances.md#raster-work)
found 7,168,942 translated spans on the 1,000-part stack at 1° pitch.
Only 468,998 contained a sample. Use the horizontal position of each
copy within a pixel to exclude empty spans before the column tests.
Keep the experiment separate from flight.

## Method

The [index](../../src/aero/native/span_index.crs) applies to consecutive
placements that use the same triangle, row offset and cap selection.
Make the index once per view. Give each raster task read access to it.

Let `du` be the pixel width, `lo` the left edge of the image and `x`
the translation of one copy. The center of column `k` in the local
coordinates of that copy is

```
lo - x + (k + 0.5) * du
```

All these positions have the same fractional part after division by
`du`. This fraction is the phase. Use the phase to sort the copies
into bins. Keep a second copy of the sorted list after the first.
A range that crosses phase zero then needs only one loop.

For a span narrower than one pixel, use the two local endpoints to
find the first and last possible bins. Include a margin at each end.
Check the original column limits and depth for each candidate.
Keep the lowest logical triangle ID at equal depth. For a full pixel
or a full cycle of bins, check all copies.

### Rounding

Use single precision. Let `B` be the number of bins. For each group,
calculate a bound `R` in pixels from the maximum absolute local
vertex coordinate, maximum absolute translation and image origin.

```
R = (max(abs(vertex.x)) + max(abs(x)) + abs(lo) + du) / du
margin = 2 + floor(16 * 2^-23 * R * B)
```

Conversion to signed integers truncates each scaled coordinate toward
zero. Allow two bins for the two conversions. The second term allows
for rounding in the translated column calculation, the local endpoint
and the phase. Use all copies if the rounding allowance reaches
a quarter of a pixel. The index only excludes candidates. The original
column calculation determines coverage.

## Checks

Run `make bench-aero`. Find "Span audit pitch" and "Indexed spans".

The [checks](../../experiments/aero/instance_tests.crs) compare the
indexed and unfiltered shared projections. Require the same depth and
triangle ID at each pixel and the same area, force and moment on each
part. Run the [structural comparisons](aerodynamic-instances.md#accuracy)
against direct projection.

In a separate serial pass, calculate the two column limits of every
rejected span. Require equal limits before the depth test. This check
also detects errors on surfaces behind other parts. Exclude these
checks from the timings.

| Pitch | Azimuth | Pixel budget | Translated spans | Candidates |
| ---: | ---: | ---: | ---: | ---: |
| 70° | 15° | 512² | 1,347,820 | 498,945 |
| 1° | 15° | 512² | 7,168,942 | 801,245 |
| 0° | 0° | 255² | 76,494 | 76,494 |
| 0.0001° | 90° | 257² | 2,167,314 | 174,668 |
| 179.9999° | 45° | 256² | 1,954,780 | 172,846 |
| −1° | 270° | 511² | 7,455,181 | 819,727 |
| 89.999° | 0° | 1,024² | 2,559,026 | 1,381,349 |

All 18,804,283 rejected spans had equal column limits.
At exactly 0°, the repeated cylindrical walls project to lines.
The index kept all remaining spans. At 1°, 1,646 ranges crossed
the end of the bin table. The indexed and unfiltered calculations
gave equal pixel and part results. The set of failed mounts agreed
with the direct calculation in all 370 states.

## Timing

Use a Threadripper PRO 7995WX, CPUs 48–55, eight workers and Crust
`7784a16`. Use the 512² pixel budget. Run one warm-up and 51 timed
passes per case. Take the median of three runs. Include preparation,
index construction, rasterization and reduction. Exclude catalog
construction and checks.

The two cases in the table use the same array of offsets, depths and
triangle IDs. The unfiltered case checks every copy in placement order.
The indexed case sorts the copies and checks the selected bins.

| Parts | Pitch | Azimuth | Unfiltered p50, µs | Indexed p50, µs | Indexed p95, µs |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 12 | 40° | 135° | 472 | 470 | 479 |
| 1,000 | 70° | 15° | 2,457 | 2,037 | 2,052 |
| 1,000 | 1° | 15° | 6,264 | 3,071 | 3,086 |

The 12-part vehicle used the direct raster in both cases.
A separate run of the previous shared raster gave 471, 2,478
and 6,352 µs respectively. Both stack views still exceeded the
[1 ms target for a complete physics tick](../vehicle-physics.md#timing-experiment-and-decision).

### Table size

Set `phaseStride` to the maximum number of bin entries per placement.
For each group, use the largest power of two that fits the allocation,
up to 1,024 bins. Check every copy if fewer than 32 bins fit.
Reuse the memory from the table that groups matching meshes.

| Entries per placement | Candidates at 1° | Total p50 at 1°, µs | Total p50 at 70°, µs |
| ---: | ---: | ---: | ---: |
| 1 | 933,000 | 3,143 | 2,039 |
| 4 | 801,245 | 3,071 | 2,037 |
| 16 | 678,094 | 3,036 | 2,023 |

Use four entries per placement. The increase to 16 entries saved
35 µs at 1° and 14 µs at 70°. It required 96 more bytes of bin
storage per placement on this machine.

## Remaining depth tests

In a separate serial pass, count the samples in each candidate
after column clipping. Identify tank end caps by their original
triangle ranges before cap removal.

| Pitch | All depth tests | Depth tests on retained tank caps |
| ---: | ---: | ---: |
| 70° | 719,773 | 23,738 |
| 1° | 2,767,942 | 2,002,754 |

The retained tank caps accounted for 72.4% of the depth tests
at 1°. These spans contain samples. A narrower phase range cannot
remove that work. Any test that skips these samples must preserve
the [depth order at axial joints](aerodynamic-instances.md#procedure).

See the [depth test on retained tank ends](aerodynamic-depth.md)
for the cost of skipping covered spans.
