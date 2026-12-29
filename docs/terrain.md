<!-- SPDX-License-Identifier: Apache-2.0 -->

# Planetary terrain

The flight view and the contact solver use the same surface on each solid body. The [catalogue](../src/solar/catalogue.crs) specifies the radius, terrain type, seed and maximum relief of each body. The launch site selection has no effect on the terrain.

The [surface generator](../src/terrain/worlds.crs) uses the drainage atlas for Lyra. For the other solid bodies, it samples noise in three dimensions along the radial unit vector. The terrain type selects a profile for crater rims, ice ridges, volcanic plateaus or dunes. The profile changes gradually to a level surface around the launch pad. The grid level decreases on small bodies to keep the size of the contact triangles in the same range. The terrain caches use the seed to distinguish the surfaces.

Veld, Veil and Vesper have no solid surface. For Veld and Veil, apply drag down to the reference radius. Anvil has a metallic equatorial ridge. Use the same rotating coordinates for its terrain, pad and contact points.

Cinder rotates once per orbit. Its spin axis is perpendicular to its circular orbit. Use the orbital phase at time zero to find the direction to Vesper in surface coordinates. The day side has plains and dark cracks. The night side has crater rims. At the reference radius the band of partial sunlight is approximately 55 km wide. The star has an angular diameter of 20.85°. Terrain can hide part of the disc in the flight view. The power and heat calculations use the reference sphere for the shadow.

See the [surface colour audit](terrain-audit.md) for measurements of changes in detail on all bodies.

## Lyra terrain viewer

Run `make terrain` from the repository root to inspect it in a separate SDL3 and Vulkan viewer. The viewer uses the same tile selection, projection and Crust shaders as the game.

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

The [body definition](../src/forecast/core/bodies.crs) sets the reference radius. The [generator](../src/terrain/geology.crs) uses the seed from the [surface model](../src/terrain/surface.crs). It projects six square grids onto the sphere. Each grid has 257 samples on each side. All faces that meet at an edge use the same sample on that edge.

The generator uses the distance to the two nearest plate centres to locate mountain belts. It changes the shape of the belts with noise in three dimensions. Rain flows to the lowest adjacent sample in a lower elevation band. The generator cuts channels along the flow. Each band is 1 m high. Water that reaches a local minimum stays there.

The [surface function](../src/terrain/surface.crs) adds ridges and small rocks to this grid. It levels the launch area out to `launchPlateauRadius`. The viewer uses the depth below sea level to select the ocean colour. A vehicle can rest on the ocean. The solver treats the ocean as a solid surface without buoyancy.

## Detail and contact

Each [tile](../src/render/tiles.crs) contains 8 by 8 cells. A diagonal divides each cell into two triangles. Each division of a tile produces four smaller tiles. At the centre of a face, the approximate width of a cell at the finest level is `2 × radius / (grid × 2^groundLevel)`. The surface model sets `grid` and `groundLevel`.

The viewer selects tiles from the position and height of the camera. It moves each new vertex from the midpoint of a parent edge or diagonal to the calculated surface. At the midpoint, use the mean of the two endpoint colours and the mean of their material values. Change the colour and material value at the same rate as the position. If you calculate the colour from the mean soil properties, the colour can change suddenly when the tile divides.

Where a small tile touches a large tile, use only the shared vertices along the edge. This keeps both sides of the edge on the same line after the GPU rounds the screen coordinates.

In the flight view, the distance from the camera to the vehicle sets a lower limit on cell size. As you move the camera closer, the renderer uses smaller cells. On the flat launch area, the renderer can use larger cells. This extra allowance decreases to zero at the edge of the area. The contact query always uses the full resolution.

For each tile, measure the lateral distance `d` from the focus on the unit cube. Divide the camera height above ground by the body radius to get `h`. Use the largest of the camera detail limit, `d / 2` and `2 × d − h`. This keeps more small tiles near the focus. Use the same distance rule for tile division and vertex movement. Divide a tile when the adjusted distance is less than three tile widths. Across one tile, the adjusted distance can increase by up to two widths. Thus, the parent vertices must stay at their surface positions up to five widths. Move the intermediate vertices to the parent edges between five and six widths.

The [contact query](../src/terrain/physical.crs) takes a nonzero direction from the centre of the body. It finds the cell at the physical grid level, selects the triangle and calculates the intersection with the radial line. The result includes the position and the outward normal. The query works before the viewer loads the tile. The finest mesh near the camera uses the same triangle. At a distance, the viewer uses an approximation.

## Surface colour

The [fragment shader](../shaders/solid.crs) uses the signed elevation at each pixel to locate the shore. On Lyra, the drainage map supplies the moisture, flow and slope for the ground colour. Steep slopes show more rock and less snow. The shader calculates light and haze at each pixel.

The fourth colour component contains the signed elevation on ocean worlds. On metal worlds it contains a signed value that crosses zero at the centre of a vein. Three layers of relief noise add bends to the broad vein pattern. Interpolate this value before calculating the brightness of the vein. The shader reduces the contrast when the pixel width approaches the width of the vein. Other mineral surfaces use a constant value outside the vein range.

On mineral worlds, measure the slope over an offset of 1/256 of the body radius. This reduces the effect of small rocks on the colour of large triangles. Only the fragment shader adds fine grain.

The surface pattern uses the seed of the body and coordinates fixed to the body. The [vertex shader](../shaders/land.crs) separates the position into an origin and a local offset. The origin moves in steps of 96 m. This keeps the local coordinates small near the ground. Each step is a multiple of three so that the sum of the three origin coordinates divided by three is an integer.

The [surface pattern](../shaders/strata.crs) has eight layers. The largest grid spacing is 4,096 m. Each subsequent layer has one quarter of the grid spacing and 91% of the amplitude of the preceding layer. The smallest spacing is 0.25 m.

The shader estimates the ground width of a pixel from the camera lens, screen resolution, range and view angle. A layer starts to appear when this width decreases to 29% of its grid spacing. It reaches full amplitude at 9%. As the camera gets closer, the shader adds the finer layers. Each fully visible layer keeps its position, scale and amplitude. The surface pattern affects only the image. The contact query uses the same physical triangles at all view angles and resolutions.

Run `make test-terrain` to check the amplitude of each layer, the surface pattern across a change of origin and the colour change at level 10 on all solid bodies.

## Terrain buffer

The [device buffer](../src/native/terrain_buffer.crs) holds 4,096 tiles and their index data. It requires 36.375 MiB. Each tile has 81 vertices. Each vertex contains the surface position, the displacement to the parent surface, the cube coordinates, and the colour and material value at both levels. The [vertex shader](../shaders/land.crs) subtracts the camera position in two parts to keep small differences near the ground.

The CPU checks four blocks of 4 by 4 cells in each tile. A block can move out of view and return without a new vertex transfer. When a different tile takes its slot, load its vertices before the first draw. Keep the visible blocks together in one index range. Fill gaps with new blocks or with blocks from the end of the range. When the level of a neighbour changes, update the indices of the blocks along the shared edge. Each change to a block requires 96 indices.

Both frame slots use the same device buffer. Before a transfer, wait for the previous vertex and index reads. Complete the transfer before the next draw reads the buffer. A frame with the same visible geometry requires only 96 bytes of camera data for terrain. The map and the editor retain the cache. A new swapchain starts with an empty cache.

## Vehicle contact

The [height check](../src/sim/terrain_bounds.crs) includes the radius of the vehicle about its centre of mass and the distance it can move during the step. It checks each cube face in range. It uses the maximum bed height and a bound on the added relief. If the entire area is below sea level, the solver uses the reference sphere. Inside the level launch area it uses the plane of the pad.

For other sites, the [sweep](../src/sim/terrain_sweep.crs) checks each rigid part and each extended foot. It includes translation and rotation. It checks the triangles at the physical grid level, independent of the camera position. For a rigid part, use its 18 face normals at the start of the step to find the possible times of contact with each cell. Skip a cell if these time intervals have no common point before the first known strike.

The [triangle tests](../src/sim/facets.crs) use face normals and the cross products of edges. For a fraction `u` of the remaining interval, the gap along a separating axis has a lower bound of `(1 − u) g₀ + u g₁ − C u (1 − u)`. Use the same axis in the frame of the part to measure both end gaps `g₀` and `g₁`. The value of `C` includes translation, rotation and the distance to the farthest triangle vertex. Advance to the first zero of the bound. At each trial time, transform the triangle into the initial frame of the part and check the gap again.

For a rigid part on a body with ground support, check for sliding contact within 0.5 mm of the surface. Clip the triangle to the part. Use the maximum approach speed at the vertices of the contact area. Limit the approach speed to 0.3 m/s. Allow a temporary overlap of up to 10 mm. For a thin part, reduce the limit to 10% of the smaller of its diameter and height. For a faster approach or a landing foot, use the time of first contact.

If the mesh gives no contact at the current position, check the centre of the rigid part. A part fully below the surface can miss all the triangles. If its centre is below the local triangle, use the plane of that triangle to calculate the penetration depth and the outward reaction.

For a supported body, calculate an upper bound on the speed of each rigid part. Include acceleration and rotation. If the bound is at most 0.3 m/s and the travel plus 2 mm fits within the overlap limit, check the end position directly. Keep the separate sweep for each extended foot.

The solver has eight [terrain caches](../src/sim/terrain_cache.crs), one for each lane of the ground tasks. Each block contains 4 by 4 cells. Its key includes the cube face and both grid coordinates. The motion tasks share the planet data. The display has a separate tile cache.

Before a search, count the blocks in the search area on all cube faces. The limit is 256 blocks per search and 2,048 blocks per lane per physics tick. Include blocks that are already in the cache. All vehicles in the same tick share these limits.

If the search exceeds either limit, use [surface samples](../src/sim/terrain_probe.crs) for the entire search. At each sample, find the triangle below the centre of the part or the foot. Check the hull or foot against the plane of this triangle. For a stationary check, use the points on the rim to find the support area. For a sweep, divide the path into 24 time intervals. At the first change from clearance to contact, divide the interval in half 20 times to find the impact time. A narrow ridge between samples can escape detection. A change in slope across a part can also change the impact time. The block limit bounds the work on the terrain mesh. The number of sample checks still depends on the number of parts and motion steps.

For a body in free flight, project the motion of the centre of each part onto the cube face. Visit the rows and columns of blocks in the direction of travel. An early strike reduces the time available for contact in the remaining cells. Keep the same set of blocks and the same order of cells in each block. Keep the grid order for a check at a single instant or for a body with ground support. For a check at a single instant, project the hull only once on each axis. Both ends of the interval have the same position and attitude.

Bodies that support each other move as a group. Use the shortest step in the group. Advance the groups in time order. If a collision occurs between groups, advance both groups to the time of impact. Keep the forces, support loads and sweep results for each group that waits. Discard them when that group moves. If two parts already touch and approach faster than 0.3 m/s, check for collisions at the current time before further terrain sweeps. After impact, keep the results for waiting groups whose steps started earlier. Clear all pending local results after a structural failure.

The [ground solver](flight-design.md#ground-contact-and-relaunch) uses the normal at each contact. Each landing leg has its own point of support. The solver measures leg compression along the vehicle axis.

### Launch site

The renderer and the [contact solver](../src/sim/site_contact.crs) use the same [panels](../src/sim/site.crs). These panels form the tower, braces, decks, mast, beacon, barriers and hangars. The structures stay fixed during an impact. The road, pad and painted marks use the ground plane.

Before launch, check each part against the structures. If a part touches a structure, keep the vehicle in assembly. Change the mount position or the vehicle dimensions to get clearance.

During flight, check the swept volume of each part and the path of each extended foot. Include detached parts. Check both sides of each brace. Keep the openings between panels clear. Use the first contact time for the ground or a structure. A part can have support from the ground and a structure at the same time. If the vehicle slides into a wall, use the approach speed at the wall to calculate impact damage.

For a roof landing, include rim points within 0.5 mm of the panel. Keep up to four outer points and one point of deepest contact for each part on the structure. Use a separate set of points for the ground. Check each landing foot along its suspension travel. Before the legs move, check the path of each foot at the current vehicle position. If a panel blocks the path, reject the command. During leg travel, check each step again as the vehicle moves.

## Verification

Run `make test` to check [vehicle contact](../tests/game/terrain.crs). A rocket moves 13 m in one tick. Both ends of the step are clear of a ridge. Check that the engine rim hits the uphill slope before the tick ends. Repeat with the vehicle at the point of impact. Then start at the far end of the step. Reverse the velocity and add a sideways speed of 25 m/s and a roll rate of 2.87 rad/s. Check that the engine rim hits the other side of the ridge at 10.310 ms with a normal approach speed of 296.17 m/s. For a landing on a slope, check the load and position of each foot. Advance ten minutes and check that the vehicle stays at rest.

The [launch site tests](../tests/game/site.crs) move a rocket through the tower at 900 m/s. Check that the first impact breaks a mount before the end of the tick. Check a strike on the beacon and a pass beside the mast. Slide the rocket into a barrier. Start 0.3 mm from the barrier at 20 m/s. Check that the impact occurs after 15 microseconds. Check that a detached motor rebounds from the tower. Hit a hangar wall with one extended foot. Check that the other legs stay down. Land on the hangar roof with the engine and then with four legs. Check that the vehicle stays at rest and that the load on each leg is equal.

The sliding test starts an empty motor on the terrain with the velocity from the recovery at tick 28,918. Check that the gap is at most 0.5 mm and the overlap is at most 2 mm. The motor must complete the tick in at most 32 steps. Repeat with a damaged motor. The extra rolling resistance must decrease the final speed from 1.903 m/s to 1.898 m/s, with a tolerance of 0.001 m/s. Compare the supported rocket with a second run that puts the motor above the terrain. The position, velocity, attitude and spin of the rocket must agree exactly.

The [recovery test](../tests/game/landing.crs) starts a vehicle with its engine 8 mm below the pad. Check the depth after each of six ticks. The load must stay within 0.01% of the vehicle weight. The speed at the rim must stay below 0.1 mm/s. Check that the vehicle goes to sleep.

Run `make test-terrain` to test the terrain with the default task pool. Run `./build/lyra --smoke` after the viewer build to test Vulkan presentation on a display. The smoke test opens all three views and exits.

The [geometry checks](../experiments/terrain/boundaries.crs) compare both sides of each tile boundary over a mountain site and near a cube corner. They cover all 12 cube edges. They also compare all four child grids with the parent surface at a change of level. The contact checks use the centres of both triangles in a cell. The position tolerance is 0.00000001 m in body coordinates before projection.

The [driving test](../tests/game/rendering.crs) advances the rover one tick per frame for 720 frames. It crosses the edge of the launch area. Check that the mean terrain transfer is less than 20 kB per frame. The count includes the camera, tile vertices and changed indices. It excludes the first load before the drive.

The [regeneration checks](../experiments/terrain/checks.crs) compare every sample of a second planet with the first. They also force the cache to replace a tile and compare all 81 samples after its return. A repeated frame must load zero new tiles.

## Measurements

These measurements precede the change in planet size. The impact ticks in the tables apply to those flights. To repeat a comparison, use the same terrain and initial vehicle state in both builds.

The test route includes 24 descent steps and eight large changes of site. The test repeats each frame once. Timing includes the radial query, tile selection, generation, visibility checks and preparation of changed vertices. It excludes GPU transfer, display and the wait for the next refresh.

One run on an AMD Ryzen Threadripper PRO 7995WX gave these results at 1280 by 800 pixels.

| Measurement | 8 workers | 1 worker |
| --- | ---: | ---: |
| Initial planet generation | 33.67 ms | 183.80 ms |
| First orbit frame | 4.417 ms | 23.749 ms |
| Maximum during descent | 1.615 ms | 8.479 ms |
| Median for the route | 1.393 ms | 7.345 ms |
| 95th percentile for the route | 4.918 ms | 29.925 ms |
| Maximum for the route | 5.212 ms | 30.855 ms |
| Mean for repeated frames | 0.277 ms | 0.595 ms |
| New tiles per second during the route | 140,749 | 26,563 |

The original route generated 7,602 tiles. At most 1,212 tiles were active at one time. The planet grid, the 4,096 cache slots and the active tile list used 31,531,240 bytes. With the [current data types](precision.md), `make test-terrain` reports 22,536,324 bytes. Drainage uses a further 3,235,888 bytes during generation. These counts exclude the draw lists, display buffers and task pool. The host also reserves 30.375 MiB for terrain vertex transfers and separate storage for the block lists. The game also reserves 1,024 blocks for each of the eight ground task lanes.

With one worker, a large change of site can exceed the 16.67 ms available at 60 frames per second. The viewer waits for all required tiles. The table gives the times for the viewer. A flight frame also includes vehicle simulation, drawing and presentation.

### Contact time during flight

To measure the cost of debris impacts, run the [six-booster flight](../tests/game/orbit.crs) with the default task pool. Measure the elapsed time in `integrateTick`. Count calls to `stepBodies` in each tick. Exclude drawing and presentation.

The table shows the effect of solving independent groups before the addition of gradual overlap correction. The first measurement of tick 26,104 was 368 ms with other tests in progress. For the comparison below, run each build separately. Start each tick from the same saved state. Record the first run and the median of three more runs with the terrain blocks in the cache.

| Tick | First run before / after (ms) | Median before / after (ms) | Calls before / after |
| ---: | ---: | ---: | ---: |
| 25,769 | 269.4 / 10.9 | 263.6 / 6.2 | 69 / 69 |
| 26,104 | 324.7 / 5.4 | 322.6 / 3.1 | 57 / 58 |
| 28,918 | 262.1 / 10.4 | 261.8 / 9.6 | 617 / 15 |

At tick 26,104, one body with eight support points moved only once. The previous solver used 4,096 passes for each of the 57 calls. At tick 28,918, the rim of a sliding motor crossed adjacent triangles. The previous solver treated each small gap as a new approach.

In separate runs of the complete flight, the number of ticks above 16.67 ms fell from 383 to 12. The maximum fell from 322.70 ms to 38.44 ms. The longest tick after the change was 24,550. A high speed impact required 62 steps. Debris can follow different paths after contact, so use the saved states to compare individual ticks.

### Gradual overlap correction

For the second comparison, start with independent support groups. Run the same six-booster flight on each build. Time the complete test. For the peak and the number of late ticks, record each physics tick from tick 23,000 through the last debris contact.

| Measurement | Immediate correction | Gradual correction and contact reuse |
| --- | ---: | ---: |
| Complete test | 8.16 s | 6.38 s |
| Longest physics tick | 38.39 ms | 20.41 ms |
| Ticks above 16.67 ms | 13 | 1 |
| Steps at tick 24,550 | 62 | 51 |

Both runs reached the same reported periapsis and inclination. All recovered debris came to rest. In both runs the same three mounts failed under axial load at ticks 24,550, 24,811 and 24,872. Only the first run had a fourth failure. At tick 25,707, the calculated shear load on part 18 reached 50.18 times its limit at a body speed of 0.80 m/s. The first run ended with 12 bodies and the second with 11.

### Debris impact during ground contact

At tick 25,777 of a flight from an intermediate build, a 430 kg motor struck a 20 kg side decoupler against the ground. Each ground reaction pushed the decoupler back into the motor. The clock stayed at 1.238328 ms from the start of the tick for 74 collisions.

Start both builds from the same saved state. Record the first run. Then record the median of three runs with the terrain blocks in the cache.

| Measurement at tick 25,777 | Separate solutions | Combined solution |
| --- | ---: | ---: |
| Collision events | 74 | 1 |
| Calls to `stepBodies` | 235 | 89 |
| First run | 36.97 ms | 12.05 ms |
| Median with cached terrain | 30.05 ms | 6.25 ms |

The [ground impact test](../tests/game/ground_strike.crs) uses the positions and velocities at the first contact. Check the total impulse, the separation speed and the balance of impulses and moments on each part. Repeat with both parts above the surface and an additional downward speed of 12 m/s. Check that the collision conserves linear momentum before touchdown.

At tick 24,550, the high speed strike on the terrain required 62 steps in both builds. With the terrain blocks in the cache, this tick took 19.33 ms and 19.80 ms respectively. There was no collision between bodies in this tick.

### Terrain block order

For the next comparison, use the combined impact solver. Save the state before each of the three mount failures in the six-booster flight. Run each build separately from each saved state. Record the first run and the median of three more runs with the terrain blocks in the cache.

At tick 24,550, both builds made 11,680 block checks. In 2,921 of these checks, the solver also had to examine individual cells. The change in order reduced the number of triangle checks from 3,652 to 2,546. The number of trial poses fell from 17,515 to 5,938. Each build took 51 steps. The complete simulation state after each of the three ticks was identical in both builds and with one worker.

| Tick | First run in grid order (ms) | First run in travel order (ms) | Median in grid order (ms) | Median in travel order (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 24,550 | 24.109 | 15.182 | 18.801 | 11.421 |
| 24,811 | 14.272 | 13.013 | 10.619 | 9.310 |
| 24,872 | 10.892 | 10.032 | 6.101 | 5.096 |

Run the complete flight twice with each build. Reverse the order of the builds for the second pair of runs. Measure the physics time from tick 23,000 through tick 28,501.

| Measurement | Grid order | Travel order and projection reuse |
| --- | ---: | ---: |
| Maximum tick time in the first run | 20.393 ms | 12.463 ms |
| Maximum tick time in the second run | 20.025 ms | 12.764 ms |
| Ticks above 16.67 ms per run | 1 | 0 |
| Total physics time in the first run | 5.572 s | 5.558 s |
| Total physics time in the second run | 5.583 s | 5.507 s |

All four runs took 91,308 steps. The same three mounts failed at the same ticks. The reported load ratios, events and body counts agreed.

### Rolling on the reference sphere

Run the [two-booster flight](../tests/game/orbit.crs) with each build separately. Sum the elapsed time in `integrateTick` after tick 20,000. Count the calls to `stepBodies`. The time includes the recovery of all fragments. A change in the step size can change the final position and the time of rest.

| Measurement | 10 mm limit | Moving contact point |
| --- | ---: | ---: |
| Physics time | 36.98 s | 12.29 s |
| Steps | 2,336,442 | 928,819 |
| Steps at tick 86,000 | 93 | 24 |
| Ticks with more than 120 steps | 5,854 | 1,063 |
| Last tick with local motion | 101,922 | 102,046 |

For a comparison from the same state, save the flight at tick 86,000. The empty tank took 15,923 more ticks to rest with the 10 mm limit. It took 15,926 ticks with the [moving contact point](flight-design.md#ground-contact-and-relaunch) and 15,898 ticks with a 2.5 mm limit.

In the first ten seconds of this replay, the step count fell from 55,031 to 13,932. With a 2.5 mm limit, the cosine of the tank tilt angle at ten seconds was 0.39133. With the larger steps and a fixed contact point it was 0.39842. With the moving point it was 0.38996.

## Debris after launch from Anvil

Launch the [stock rocket](../tests/game/rolling.crs) from Anvil with the default scripts. Select 200× and open the [diagnostic panel](player-guide.md#diagnose-slow-time-warp). After the last booster comes to rest, check that the simulation can advance many ticks in one batch.

For a comparison with revision `42a035f`, run the flight update at 50 ms per frame with eight workers. Use idle controls and keep diagnostics on. Omit the frame deadline and rendering. Stop at 2,190 s of flight time.

On a Ryzen Threadripper PRO 7995WX, the original run took 84.70 s. The last rolling part kept detailed physics active until approximately 2,155 s of flight time. With the new ground response, three runs took 1.56 to 1.58 s. All seven fragments were at rest by 600 s. At 690 s the update advanced 600 ticks in one batch.
