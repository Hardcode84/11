# Lyra terrain experiment

Run `make terrain` from the repository root. This command builds and starts the SDL3 and Vulkan viewer. The viewer uses the presentation loop and the Crust shaders from Apsides. It has a separate executable and a separate session. The flight solver still uses its original surface.

## Inspect the planet

| Control | Action |
| --- | --- |
| Mouse wheel or W and S | Change the height above the ground from 2 m to 950 km. |
| Right mouse button and drag | Move across the surface. |
| Middle mouse button and vertical drag | Change the camera angle. |
| Q and E | Turn about the local vertical axis. |
| A and D | Move to a distant site to the left or right. |
| T | Change between a vertical and an inclined view. |
| 1, 2 and 3 | View the same site from 365 km, 8 km or 16 m. |
| L | Move to the launch site. Keep the current height and camera angle. |
| R | Return to the initial orbit view. |
| Esc | Exit. |

Use **1**, **2** and **3** to inspect the coast and the mountain range. Use the wheel to examine the changes between these views. Select **L**, then **3**, to inspect the level launch site.

**AGL** gives the camera height above the local surface. **ELEV** gives the elevation of that surface above the reference sphere. Both values are in metres. **LEVEL** gives the highest detail level. **TILES** counts the tiles that cover the planet. **NEW** counts the tiles that the viewer must generate for this frame.

## Surface model

Lyra has a reference radius of 180 km. The [generator](../experiments/terrain/geology.crs) uses seed 7619. It projects six square grids onto the sphere. Each grid has 257 samples on each side. All faces that meet at an edge use the same sample on that edge.

The generator uses the distance to the two nearest plate centres to locate mountain belts. It changes the shape of the belts with noise in three dimensions. Rain flows to the lowest adjacent sample in a lower elevation band. The generator cuts channels along the flow. Each band is 1 m high. Water that reaches a local minimum stays there.

The [surface function](../experiments/terrain/surface.crs) adds ridges and small rocks to this grid. It levels the area within 80 m of the launch site. The viewer uses the depth below sea level to select the ocean colour. The surface at sea level is solid. This experiment has no buoyancy model.

## Detail and contact

Each [tile](../experiments/terrain/tiles.crs) contains 8 by 8 cells. A diagonal divides each cell into two triangles. Each division of a tile produces four smaller tiles. The smallest cells at the centre of a face have a width of approximately 17 cm.

The viewer selects tiles from the position and height of the camera. It moves each new vertex from the midpoint of a parent edge or diagonal to the calculated surface. At a boundary with a larger tile, the intermediate vertices stay on the edge of that tile.

The [contact query](../experiments/terrain/physical.crs) takes a nonzero direction from the centre of Lyra. It finds the cell at level 18, selects the triangle and calculates the intersection with the radial line. The result includes the position and the outward normal. The query works before the viewer loads the tile. The finest mesh near the camera uses the same triangle. At a distance, the viewer uses an approximation. A vehicle contact solver must also test the swept volume of each part against the triangles in its path.

## Verification

Run `make test-terrain` to test the default task pool and one worker. Run `./build/lyra --smoke` after the viewer build to test Vulkan presentation on a display. The smoke test opens all three views and exits.

The [geometry checks](../experiments/terrain/boundaries.crs) compare both sides of each tile boundary over a mountain site and near a cube corner. They cover all 12 cube edges. They also compare all four child grids with the parent surface at a change of level. The contact checks use the centres of both triangles in a cell. The position tolerance is 0.00000001 m in body coordinates before projection.

The [regeneration checks](../experiments/terrain/checks.crs) compare every sample of a second planet with the first. They also force the cache to replace a tile and compare all 81 samples after its return. A repeated frame must load zero new tiles.

## Measurements

The test route includes 24 descent steps and eight large changes of site. The test repeats each frame once. Timing includes the radial query, tile selection, generation, projection and preparation of the vertex lists. It excludes GPU transfer, display and the wait for the next refresh.

One run on an AMD Ryzen Threadripper PRO 7995WX gave these results at 1280 by 800 pixels.

| Measurement | 8 workers | 1 worker |
| --- | ---: | ---: |
| Initial planet generation | 33.58 ms | 181.04 ms |
| First orbit frame | 5.40 ms | 29.34 ms |
| Maximum during descent | 3.17 ms | 19.50 ms |
| Median for the route | 2.43 ms | 14.84 ms |
| 95th percentile for the route | 14.56 ms | 90.15 ms |
| Maximum for the route | 14.97 ms | 92.37 ms |
| Mean for repeated frames | 2.05 ms | 12.57 ms |
| New tiles per second during the route | 112,163 | 18,469 |

The route generated 17,386 tiles. At most 2,535 tiles were active at one time. The planet grid, the 4,096 cache slots and the active tile list use 31,531,240 bytes. Drainage uses a further 3,235,888 bytes during generation. These counts exclude the draw lists, display buffers and task pool.

A large change of site can use most of the 16.67 ms available at 60 frames per second before the GPU receives the frame. The viewer waits for all required tiles. Before flight integration, measure a moving vehicle with the contact solver active and include the time for GPU transfer and display.
