<!-- SPDX-License-Identifier: Apache-2.0 -->

# Four-lane SIMD for the pressure mesh

[Research record](README.md) · Results apply to the test conditions in this report.

See the [powered flight test](../aerodynamic-flight.md) for complete tick times and damage results.

The [pressure mesh experiment](aerodynamic-depth.md) uses Crust SIMD
for projection, triangle preparation and rasterization. Run
`make bench-aero`. Find "Shared mesh checks" and then "Depth blocks"
for each pitch.

## Data layout

1. At catalog creation, pack the positions and the two fixed offsets
   into five contiguous arrays per mesh. Each task packs one mesh.
   The arrays contain complete groups of four vertices. They use 20
   additional bytes per packed vertex. The original mesh supplies
   indices and the remaining vertices.
2. [Project four vertices](../../src/aero/simd/project.crs)
   per group. Read each coordinate with one vector load. Apply the
   original operations in order. Keep the projected points in index
   order for triangle assembly.
3. [Prepare four triangles](../../src/aero/simd/triangles.crs)
   per group. Sort each triangle by height and then by horizontal
   position. Calculate the normal and pressure on each lane. Exclude
   edge-on faces. Split the index range at removed caps. Use scalar
   operations for the last one to three triangles of each range.
4. Calculate each column center once per pass. Use separate arrays for
   depths and unsigned triangle IDs. The two arrays together use eight
   bytes per pixel. Each tile task owns its pixels through both passes
   and the load calculation.
5. Keep the horizontal offsets of repeated placements in a separate
   array in [phase order](aerodynamic-spans.md). For each row of a
   triangle, [clip four translated spans](../../src/aero/simd/raster.crs)
   at a time. Write the spans in order because their pixels can overlap.
   Within a span, compare four adjacent depths at a time. Select both
   the depth and the ID with the same mask. At equal depth, the lowest
   unsigned triangle ID wins.
6. Use scalar clipping for incomplete groups and for tile limits above
   the unsigned 32-bit range. The cap pass keeps its scalar block
   rejection test. The audit uses scalar clipping and pixel tests for
   the reference image.

The [SIMD build program](../../tools/simd/build.crs) registers the
operations for a separate LLVM object at `-O3`. Both compilers read
the same [record declarations](../../src/aero/layout.crs).
The host owns the arrays across all kernel calls.

## Measurements

Compare revision `27966b8` with the packed arrays. Use the same
compiler, processor and cases as in the first test below. Alternate
the two executables. Each value is the median of four run medians
in microseconds. The complete pass includes preparation, rasterization
and reduction. Catalog creation is outside the timed interval.

| Vehicle and pitch | Control | Packed | Time saved |
| --- | ---: | ---: | ---: |
| 12 parts, 40° | 273.5 | 245.5 | 10.2% |
| 1,000 parts, 70° | 956 | 862.5 | 9.8% |
| 1,000 parts, 1° | 1,584.5 | 1,487.5 | 6.1% |

At 70°, preparation of all 1,000 placements decreased from 760.5
to 577 µs. With shared projections, preparation decreased from
138 to 136.5 µs. Most of the time saved on the shared pass was
in the raster and reduction interval.

The [checks](../../experiments/aero/instance_tests.crs) compare the
vertices, bounds, sorted triangles, pressure vectors and part IDs
with scalar results. Compare the shared raster and the serial audit
at each pixel. Require equal area, force and moment for each part.
The tests also cover clipped spans, equal depths, unsigned IDs above
2³¹ and writes next to a tile boundary.

## First test with interleaved pixels

The test used Apsides revision `0a616dd`, Crust revision `c67f293`
and LLVM 23.1.3 at `-O3` on x86-64. The control used the same compiler
and permitted automatic vectorization.

The [SIMD library](../../crust/lib/simd/README.md) needs the Crust loop
expansion stage. The game uses the ownership and conditional stages.
If you add `crust/lib/simd/simd.crs` directly to the game inputs,
the reader stops at the first `unroll` statement. The standard LLVM
output callback also lacks the operation registrations.

The test used a separate Crust object. To build this type of object,
use the [Crust example](../../crust/examples/simd/main.crs) with the
[project optimization level](../../tools/llvm/options.crs).

1. Read the SIMD library first. Read the kernel source in the same
   program. Use `gu_init`, `gu_read` and `gu_check`.
2. Call `llvm_simd_init` and `simd_register`. Supply the syntax unit of
   the library. Call `llvm_simd_build` with a null entry and object
   output. Export only the kernel functions.
3. Pass pointers and scalar arguments from the mesh tasks. Keep the
   buffers in the task owner. Each call must finish before the task
   releases its buffers. Each raster task writes only its own pixels.
4. Check for `fmul <4 x float>` and vector `select` in the LLVM IR.
   The test object contained packed multiplies and comparisons.

### Test conditions

Use the [instance timing cases](../../experiments/aero/instance_tests.crs)
with eight workers on CPUs 48 through 55 of a Threadripper PRO 7995WX.
Keep the 512² pixel budget, tile boundaries, depth rejection and load
reduction. Measure the complete pass, including preparation. Each value
is the median of four runs. Each run has one warmup and 51 timed passes.
Repeat a run if it overlaps the correctness audit on the same CPUs.

* For [vertex projection](../../src/aero/native/catalog.crs), read four
  mesh vertices. Put each coordinate in a separate `Simd!(f32, 4)`.
  Apply scale, fixed offsets, placement, roll and pitch in the original
  order. Write the projected vertices and update bounds in vertex order.
  Keep indexed triangle assembly and normal calculation scalar.
* For [direct spans](../../src/aero/native/facets.crs), test four adjacent
  depths. Update depth and ID together only for a nearer surface.
  For [shared spans](../../src/aero/native/instances.crs), also select the
  smaller unsigned triangle ID at equal depth. Use separate vectors for
  depth and ID. Keep the interleaved pixel buffer.
* Add the offsets 0.5, 1.5, 2.5 and 3.5 to the first column as `f32`.
  Use this calculation only for an exclusive end at or below 2²³.
  Above that limit, a half step can lose precision. Use the original
  scalar loop for larger indices and for incomplete groups.

| Complete pass, µs | 12 parts, 40° | 1,000 parts, 70° | 1,000 parts, 1° |
| --- | ---: | ---: | ---: |
| Control | 273 | 954 | 1,584.5 |
| Vertex SIMD only | 272 | 948.5 | 1,577.5 |
| Pixel SIMD only | 263.5 | 986.5 | 1,615.5 |
| Both | 258 | 980.5 | 1,612.5 |
| Both, pixel SIMD from 16 samples per span | 258.5 | 975.5 | 1,617 |

The 12-part vehicle uses the direct path. The stack uses shared
projections. The pixel-only row uses the corresponding kernel for
each path. With direct projection of all 1,000 placements at 70°,
vertex SIMD reduced preparation from 758.5 to 666.5 µs. With reuse,
the mesh has 26 models and 9,680 projected triangles. Preparation
decreased from 138 to 134.5 µs.

### Span coverage

Count nonempty spans after clipping and depth rejection. Count only
complete groups of four in the last column.

| Stack pitch | Spans | Spans with at least four samples | Pixel tests | Tests in full groups |
| --- | ---: | ---: | ---: | ---: |
| 70° | 430,183 | 20,128 | 719,773 | 94,832 |
| 1° | 398,348 | 28,288 | 1,031,415 | 611,144 |

At 70°, only 13.2% of the tests fit a full group. At 1°, 59.3% fit.
The test includes a length check on each span, a separate call for
each eligible span and conversion between pixels and vectors. The
measurements do not isolate these costs. The second test above changed
the layout and the number of spans per call together.

In a separate audit, compare each group of four with the scalar
projection or pixel test. Check each pixel depth and ID and each
part's area, force and moment. The checks passed. Both 185-state
sweeps retained the same survival results and sets of failed mounts.
