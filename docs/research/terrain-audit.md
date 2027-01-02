<!-- SPDX-License-Identifier: Apache-2.0 -->

# Surface colour during descent

[Research record](README.md) · Results apply to the test conditions in this report.

At revision `2956597`, the size of the bright marks on Anvil follows the size of the terrain triangles. All 16 mineral bodies also have a change in brightness as the mesh becomes finer. Lyra uses a separate colour calculation.

## Causes at revision `2956597`

1. **Metal veins on Anvil.** The [palette](../../src/render/palette.crs) selects a bright colour when the absolute value of `grit + 0.21 × relative height` is below 0.0625. The smallest noise cells on Anvil are about 2.26 m wide. At the centre of a cube face, the vertex spacing is 48.8 m at level 9 and 12.2 m at level 11. One bright vertex can thus produce a wide white patch. New vertices inside that patch can have a dark colour.
2. **Grain on all mineral bodies.** In [mineralRelief](../../src/terrain/worlds.crs), each new noise layer reduces the contribution of the previous layers by a factor of 0.72. The finest layer has the most weight in `grit`. [terrainTint](../../src/render/terrain.crs) uses this value to change the brightness by up to 10% at each vertex. The height calculation has separate weights that decrease with frequency.
3. **Slope shading.** [fillTerrain](../../src/render/tiles.crs) uses the height difference over a 24 m offset for mineral surfaces. This includes fine relief even when the mesh is coarse. Lyra uses the drainage atlas and a 1,200 m offset.

A new vertex starts with the colour of the parent triangle. As it moves to its final position, its colour changes to the local sample. A continuous transition can thus change the apparent size of a feature.

## Baseline measurements

For the baseline vertex measurements, run `make audit-terrain` at revision `dc06f9b`. The [audit](../../experiments/terrain/audit.crs) selects one tile in each cell of an 8 × 8 grid on each of the six cube faces. It uses the same seed at each level. Each tile has 56 new vertices. The level columns give the percentage of 21,504 new vertices where at least one RGB channel changes by more than 0.05 from the parent value. The samples include the sea bed. These values measure the full colour change before the fragment shader.

The image columns give results from a 1280 × 800 capture of a 1920 × 1080 Vulkan window on llvmpipe. Each body has one equatorial test site. Use the initial [survey](../../experiments/terrain/camera.crs) orientation and the flight renderer. Set the height above the surface to 3% of the body radius and the focal length to 860. Keep the camera fixed.

- For the mesh comparison, multiply the flight detail scale by four, then restore it. The maximum tile level changes from 9 to 11. In the central 280 × 180 pixels, take the largest absolute RGB channel difference per pixel. P95 gives the 95th percentile on a scale of 0 to 255.
- For the zoom comparison, keep the fine mesh and multiply the focal length by four. Average each 4 × 4 pixel block of the central 1120 × 720 pixels.
- For both correlations, average the RGB channels. Subtract the 29 × 29 box average from the 7 × 7 box average. Exclude a 15 pixel border. Calculate the Pearson correlation between the two images. A value near 1 indicates that the features at these scales stay in the same positions with similar shapes.

| Body | Level 10 (%) | Level 13 (%) | Level 16 (%) | Mesh P95 | Mesh correlation | Zoom correlation |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Flint | 14.23 | 4.13 | 0.00 | 10 | 0.804 | 0.996 |
| Pip | 27.83 | 10.71 | 0.00 | 21 | 0.726 | 0.988 |
| Lyra | 0.00 | 0.00 | 0.00 | 1 | 0.996 | 0.978 |
| Loom | 44.47 | 24.52 | 0.00 | 23 | 0.723 | 0.987 |
| Reed | 16.91 | 4.68 | 0.00 | 10 | 0.788 | 0.995 |
| Bell | 11.98 | 3.03 | 0.00 | 13 | 0.780 | 0.996 |
| Keel | 41.87 | 22.09 | 0.00 | 21 | 0.765 | 0.996 |
| Kiln | 13.84 | 3.82 | 0.00 | 16 | 0.756 | 0.996 |
| Spindle | 44.06 | 23.44 | 0.00 | 21 | 0.786 | 0.996 |
| Rime | 25.67 | 9.64 | 0.00 | 18 | 0.795 | 0.988 |
| Wisp | 42.50 | 23.19 | 0.00 | 23 | 0.807 | 0.995 |
| Echo | 19.95 | 6.60 | 0.00 | 16 | 0.715 | 0.989 |
| Needle | 22.65 | 8.23 | 0.00 | 16 | 0.768 | 0.996 |
| Anvil | 20.08 | 20.45 | 16.99 | 50 | 0.252 | 0.999 |
| Hush | 2.61 | 1.01 | 0.00 | 5 | 0.773 | 0.996 |
| Exile | 40.99 | 20.82 | 0.00 | 23 | 0.753 | 0.997 |
| Cinder | 10.23 | 2.95 | 0.00 | 12 | 0.705 | 0.986 |

At Anvil's maximum level (18), 6.22% of new vertices still exceeded the threshold. On the other solid bodies, the result at maximum level rounded to 0.00%.

Vesper, Veld and Veil have no solid surface. The two mesh settings gave identical pixels in the test area. The [map](../../src/render/draw.crs) uses a separate [globe shader](../../shaders/atmosphere.crs). It uses the same rock pattern with different tints for ordinary mineral bodies. The map has no terrain tiles or metal vein samples. This check of the map was by code inspection.

## Isolation tests and priorities

The following trials used the same camera and physical surface.

| Change to the renderer | Anvil mesh P95 | Anvil mesh correlation |
| --- | ---: | ---: |
| Baseline | 50 | 0.252 |
| Remove only the grain multiplier | 51 | 0.244 |
| Use the broad noise field at frequency 17 only for the vein calculation | 12 | 0.684 |
| Combine both changes and use a slope offset of 1/128 of the body radius | 2 | 0.996 |

With only the grain multiplier removed, mesh P95 fell to 2–5 on the other 15 mineral bodies. With all three changes, mesh P95 was at most 3 on all solid bodies. The combined trial also removed the bright flecks from the Anvil test site. The score alone cannot verify that a metal vein keeps its shape.

## Results after the change

Run `make audit-terrain` to repeat the six-face check. The check now also counts a change above 0.05 in metal vein coverage. It uses the same [coverage function](../../shaders/strata.crs) as the fragment shader with a fully resolved pixel. At level 10 and all finer levels in the check, the percentage rounded to 0.00% for each solid body. On Anvil, 4.82% of level 10 samples had more than half coverage. At level 16, this fraction was 5.21%.

The coarser level 7 still has changes, particularly on ice ridges. Wisp had the largest fraction at 6.76%. The level 10 test permits fewer than 1% of the samples to exceed the threshold. It also checks that the metal veins remain visible.

Repeat the Vulkan mesh comparison with a 1280 × 800 window for both builds. Use the full window for capture. The table gives results for the same central area and filters as above.

| Body | P95 before | P95 after | Correlation before | Correlation after |
| --- | ---: | ---: | ---: | ---: |
| Flint | 10 | 1 | 0.804 | 1.000 |
| Pip | 21 | 1 | 0.688 | 1.000 |
| Lyra | 1 | 1 | 0.997 | 0.997 |
| Loom | 23 | 1 | 0.747 | 1.000 |
| Reed | 10 | 1 | 0.771 | 1.000 |
| Bell | 14 | 1 | 0.777 | 0.999 |
| Keel | 22 | 3 | 0.796 | 0.999 |
| Kiln | 15 | 1 | 0.792 | 1.000 |
| Spindle | 21 | 1 | 0.788 | 1.000 |
| Rime | 18 | 1 | 0.804 | 0.999 |
| Wisp | 23 | 1 | 0.827 | 1.000 |
| Echo | 16 | 1 | 0.766 | 1.000 |
| Needle | 16 | 1 | 0.768 | 0.999 |
| Anvil | 60 | 1 | 0.253 | 0.998 |
| Hush | 5 | 1 | 0.776 | 1.000 |
| Exile | 23 | 1 | 0.745 | 0.999 |
| Cinder | 13 | 1 | 0.715 | 0.999 |

For a second site on Anvil, call `surveyPan` with offsets −0.035 and 0.008 from the initial survey orientation. A bright vein crosses the image. Select pixels with a mean RGB value above 170 out of 255 in the full window. Divide the area common to the coarse and fine selections by the area of their union. The overlap increased from 24.62% to 99.42%. The bright area was 5.72% of the image at both mesh settings.

## GPU time

Use the second Anvil site at level 11 and 1920 × 1080. Keep the camera fixed. Record Vulkan timestamps before the terrain update and after the indexed terrain draw. Exclude the sky and subsequent draws. Run each build twice for 160 frames under headless Weston. Reverse the order for the second pair. Discard the first 20 frames of each run.

| GPU | Median before (ms) | Median after (ms) | P95 before (ms) | P95 after (ms) |
| --- | ---: | ---: | ---: | ---: |
| Radeon PRO W7900 | 0.694 | 0.693 | 0.695 | 0.694 |
| Arc Pro B60 | 1.982 | 2.031 | 2.521 | 2.553 |

These measurements use tiles in the device cache. They exclude the CPU time to generate new tiles during flight.
