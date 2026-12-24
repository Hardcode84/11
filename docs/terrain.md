# Lyra terrain

The flight view and the contact solver use the same surface on Lyra. Run `make terrain` from the repository root to inspect it in a separate SDL3 and Vulkan viewer. The viewer uses the same tile selection, projection and Crust shaders as the game.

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

Lyra has a reference radius of 180 km. The [generator](../src/terrain/geology.crs) uses seed 7619. It projects six square grids onto the sphere. Each grid has 257 samples on each side. All faces that meet at an edge use the same sample on that edge.

The generator uses the distance to the two nearest plate centres to locate mountain belts. It changes the shape of the belts with noise in three dimensions. Rain flows to the lowest adjacent sample in a lower elevation band. The generator cuts channels along the flow. Each band is 1 m high. Water that reaches a local minimum stays there.

The [surface function](../src/terrain/surface.crs) adds ridges and small rocks to this grid. It levels the area within 80 m of the launch site. The viewer uses the depth below sea level to select the ocean colour. A vehicle can rest on the ocean. The solver treats the ocean as a solid surface without buoyancy.

## Detail and contact

Each [tile](../src/render/tiles.crs) contains 8 by 8 cells. A diagonal divides each cell into two triangles. Each division of a tile produces four smaller tiles. The smallest cells at the centre of a face have a width of approximately 17 cm.

The viewer selects tiles from the position and height of the camera. It moves each new vertex from the midpoint of a parent edge or diagonal to the calculated surface. At a boundary with a larger tile, the intermediate vertices stay on the edge of that tile.

The [contact query](../src/terrain/physical.crs) takes a nonzero direction from the centre of Lyra. It finds the cell at level 18, selects the triangle and calculates the intersection with the radial line. The result includes the position and the outward normal. The query works before the viewer loads the tile. The finest mesh near the camera uses the same triangle. At a distance, the viewer uses an approximation.

## Vehicle contact

The [height check](../src/sim/terrain_bounds.crs) includes the radius of the vehicle about its centre of mass and the distance it can move during the step. It checks each cube face in range. It uses the maximum bed height and a bound on the added relief. If the entire area is below sea level, the solver uses the reference sphere. Inside the level launch area it uses the plane of the pad.

For other sites, the [sweep](../src/sim/terrain_sweep.crs) checks each rigid part and each extended foot. It includes translation and rotation. It checks the triangles at level 18, independent of the camera position. The [triangle tests](../src/sim/facets.crs) use face normals and the cross products of edges. A separating plane can exclude a time interval if the gap stays positive after allowance for acceleration and rotation. The solver searches the earlier part of the interval first.

Each body has a separate [cache](../src/sim/terrain_cache.crs) of terrain blocks. Each block contains 4 by 4 cells. Its key includes the cube face and both grid coordinates. The motion tasks share the planet data. Each task can write only to the cache of its own body. The display has a separate tile cache.

A contact on one body can divide a tick into shorter steps. Keep the result of a sweep for a body that has yet to move. Use it again only for the same interval, force and torque. Discard it after a change of motion, a change of support or a structural failure.

The [ground solver](flight-design.md#ground-contact-and-relaunch) uses the normal at each contact. Each landing leg has its own point of support. The solver measures leg compression along the vehicle axis. The launch tower, road and buildings are scenery.

## Verification

Run `make test` to check [vehicle contact](../tests/game/terrain.crs). A rocket moves 13 m in one tick. Both ends of the step are clear of a ridge. Check that the engine rim hits the uphill slope before the tick ends. Repeat with the vehicle at the point of impact. For a landing on a slope, check the load and position of each foot. Advance ten minutes and check that the vehicle stays at rest.

Run `make test-terrain` to test the default task pool and one worker. Run `./build/lyra --smoke` after the viewer build to test Vulkan presentation on a display. The smoke test opens all three views and exits.

The [geometry checks](../experiments/terrain/boundaries.crs) compare both sides of each tile boundary over a mountain site and near a cube corner. They cover all 12 cube edges. They also compare all four child grids with the parent surface at a change of level. The contact checks use the centres of both triangles in a cell. The position tolerance is 0.00000001 m in body coordinates before projection.

The [regeneration checks](../experiments/terrain/checks.crs) compare every sample of a second planet with the first. They also force the cache to replace a tile and compare all 81 samples after its return. A repeated frame must load zero new tiles.

## Measurements

The test route includes 24 descent steps and eight large changes of site. The test repeats each frame once. Timing includes the radial query, tile selection, generation, projection and preparation of the vertex lists. It excludes GPU transfer, display and the wait for the next refresh.

One run on an AMD Ryzen Threadripper PRO 7995WX gave these results at 1280 by 800 pixels.

| Measurement | 8 workers | 1 worker |
| --- | ---: | ---: |
| Initial planet generation | 33.45 ms | 178.57 ms |
| First orbit frame | 5.663 ms | 30.459 ms |
| Maximum during descent | 3.194 ms | 19.532 ms |
| Median for the route | 2.445 ms | 16.091 ms |
| 95th percentile for the route | 14.843 ms | 89.928 ms |
| Maximum for the route | 14.885 ms | 93.157 ms |
| Mean for repeated frames | 2.117 ms | 12.759 ms |
| New tiles per second during the route | 111,347 | 18,546 |

The route generated 17,386 tiles. At most 2,535 tiles were active at one time. The planet grid, the 4,096 cache slots and the active tile list use 31,531,240 bytes. Drainage uses a further 3,235,888 bytes during generation. These counts exclude the draw lists, display buffers and task pool. The game also reserves 1,024 blocks for each of the 48 body slots. The physical caches use 30.75 MiB in total.

A large change of site can use most of the 16.67 ms available at 60 frames per second before the GPU receives the frame. The viewer waits for all required tiles. The table gives the times for the viewer. A flight frame also includes vehicle simulation, drawing and presentation.

### Contact time during flight

To measure the cost of debris impacts, run the [six-booster flight](../tests/game/orbit.crs) with the default task pool. Measure the elapsed time in `integrateTick`. Count calls to `stepBodies` in each tick. Exclude drawing and presentation.

In one run, 453 ticks took more than 16.67 ms each. Tick 26,104 took 368 ms for 57 calls. Tick 28,918 took 293 ms for 617 calls. Other tests ran at the same time. The solver repeats the support calculation for a body at rest near the sleep threshold when another body needs a shorter step. A separate support calculation for each independent group would permit reuse until the motion, loads or contacts change.
