<!-- SPDX-License-Identifier: Apache-2.0 -->

# Mission audit after the addition of Veil

The baseline is `c13a92d`. Use the [flight requirements](flight-requirements.md) to check the results. The next acceptance flight should start on Lyra, land on Loom and return. This report compares the original failures with the results after correction.

## Repeat the audit

Run `make audit-mission` on a source build. This command uses one worker and the game simulation. The command checks the burn stop, contact, coast and launch results. It prints timing measurements. The timing values have no pass limit.

Run `make test` for the regression checks. Run `make test-audio` for the mixer and `make smoke` for the window and graphics. The [build workflow](../.github/workflows/build.yaml) checks the source layers, archives and a short flight on Linux and Windows. Add the forecast checks and a short mission replay to CI. Keep timing measurements separate from pass conditions on shared runners.

## Flight requirements

The checks below use the stock system unless the test specifies another system. The Linux run used software Vulkan and the dummy audio driver. It did not include a Windows run or a complete return flight.

| Requirement | Evidence | Test still necessary |
| --- | --- | --- |
| F1–F3. Surface and atmosphere | [Local flight](../tests/game/worlds.crs) checks landing, rest through 1.25 turns of Anvil and lift-off. [Rolling](../tests/game/rolling.crs) checks energy loss. [Pressure](../tests/game/pressure.crs) checks drag after a reload. | Land on a slope with an asymmetric vehicle. Compare wheel clearance and contact loads before and after a reload. |
| F4–F6. Contact, damage and continuity | [Debris tests](../tests/game/ground_strike.crs) check simultaneous contact with the ground and a motor. A single vehicle retains its attitude and spin across the rotating boundary. The [boundary tests](../tests/game/mission_warp.crs) check contact in both launch orders. | Check a rotating vehicle with several parts at the boundary. |
| F7. Parking | [Live flight](../tests/game/clock.crs) checks phase after 90 days. A [forecast](../tests/forecast/plans.crs) covers 95 years of parking without force integration. | Check phase after a sequence of focus changes, saves and reloads near the edge of the parking region. |
| F8–F9. Burns and encounters | At 45 s after the node, the [long burn](../tests/game/burn.crs) had a position error of 0.306 m and a velocity error of 0.00561 m/s. A [rendezvous](../tests/game/auto_meet.crs) gave 49.966 m of separation against a plan of 49.936 m. | Compare the first encounter and the fuel reserve after several finite burns. |
| F10. Lagrange points | The [chart](player-guide.md#target-a-lagrange-point) distinguishes exact and nominal points. The [target checks](../tests/game/lagrange.crs) include a custom system. | Fly a correction near L1 and measure the drift near L4 in the rotating view. |
| F11. Time warp | Warp stops at the first manual burn cue. A settled station can coast. | Check a sequence of burns and changes of focus during a transfer. |
| F12–F13. Scale and celestial motion | Vesper has six planets and twelve moons. The [ephemeris](../src/forecast/ephemeris.crs) evaluates the prescribed orbits at the requested time. Work depends on the system size and is independent of the number of revolutions. | Verify a distant arrival and a short correction at Veil. A flight to another star requires a second stellar system. |

## Results that affect flight

### Manual burns

The [manual flight](../benchmarks/mission/coast.crs) starts in a circular orbit at 90 km. A 12 m/s maneuver at 120 s requires ignition at 119.8 s. In the baseline, one 16 ms update at 1,000,000× advanced flight time to 16,000 s. The player had no opportunity to start the engine.

The [flight loop](../src/app/flight.crs) now checks the [first manual burn](../src/game/burn_stop.crs) across all flights. The same update ended at 59.800 s. The pause screen shows the flight and node numbers. Resume at 1×. A slow frame keeps the selected rate.

The [tests](../tests/game/mission_warp.crs) change the focus, edit and delete nodes, check equal deadlines and reload the mission. The [burn test](../tests/game/burn.crs) switches the controller off and on. A flight with an active controller uses script deadlines.

### Contact across a rotating boundary

The [contact test](../benchmarks/mission/contact.crs) puts one capsule on each side of the local physics boundary. The centres are 3 m apart. The gap is 1 m and the closing speed is 100 m/s. Expect an impact after approximately 10 ms. Neither centre crosses the boundary during the first 16.67 ms tick.

| Body | Baseline | Hits after correction | Time (ms) | Impact speed (m/s) | Final clearance (m) |
| --- | --- | ---: | ---: | ---: | ---: |
| Reed | One hit at 10.003 ms | 1 | 10.003 | 100 | 0.133 |
| Anvil | No hit and 0.654 m of overlap | 1 | 10.002 | 100 | 0.133 |

The [flight bounds](../src/sim/traffic.crs), [part bounds](../src/native/encounters.crs) and [contact calculation](../src/sim/sweep.crs) use common axes. For two different frames, include the rotation of the position, velocity and part axes. Compare the rim penetration and the face penetration along the same axis. The tests check the time, speed and impulse after a reload. They include a pass without contact.

### Preset ascent

The [site test](../benchmarks/mission/sites.crs) selects each solid body and launches the preset. At 300 s, require zero throttle, intact mounts and a [parking orbit](../src/forecast/parking.crs) around the launch body. Sample the route and the live orbit one day later. Require the original reference and no surface entry. All 16 sites passed. The baseline passed 13 sites at 300 s.

| Site | Baseline at 300 s | New periapsis (km) | New apoapsis (km) |
| --- | --- | ---: | ---: |
| Echo | Left the 81 km inner region | 20.542 | 33.789 |
| Needle | Left the 25 km inner region | 6.492 | 17.960 |
| Hush | Periapsis below the 84 km air limit | 90.016 | 103.475 |

The [controller](../controllers/ascent.crs) reads the launch body, the upper limit of terrain or air and the inner gravity limit. It selects a lower climb speed for a narrow region. On Hush it raises the target above the air limit.

### Pad gravity and heading

The [bay](../src/ui/assembly.crs) and the [launch check](../src/sim/contact.crs) use the same pad position and effective gravity. On Anvil, the preset has 1.032 m/s² of downward acceleration. The reference gravity is 12 m/s². The [site regression](../tests/game/worlds.crs) compares the bay value with the acceleration on each pad.

The [course selector](../src/game/assembly.crs) has 24 positions at intervals of 15°. The test saves and loads all 24 positions. Course 180° gives heading 270° at the fixed equatorial pad. The extra Anvil launch reached a prograde orbit with apsides at 80.005 km and 93.310 km.

### Docked assemblies

In the baseline, two vehicles with two locked ports limited a third vehicle to one tick. The [coast test](../benchmarks/mission/coast.crs) now measures the settling interval before the third launch. The joints settled in eight ticks. All three flights then advanced 960,000 ticks in one batch.

The [station model](../src/sim/dock_coast.crs) uses the orbit of the centre of mass. It keeps a constant angular velocity for the small residual spin. Each member must have one body. The complete orbit must clear the local physics boundary and stay inside the inner gravity region. Include the offset of each member in the orbit and approach limits. A visitor can enter the 25 m range of a member before it reaches the station centre. The [tests](../tests/game/mission_warp.crs) compare a short coast with 60 physical ticks. They check port separation, steering, thrust, approach, atmospheric entry risk, reload and momentum at release.

### Fleet cost depends on the orbits

Each case starts with separate launches in circular orbits. The first set starts at a radius of 690 km with 1 km between radii. The second set has equal angular spacing on one circle of radius 690 km. No craft enters the 25 m approach range. Each call requests 960,000 ticks. Discard the first call and time the next 11. The table gives median times on a Threadripper PRO 7995WX under Linux. It excludes drawing, input and sound.

| Flights | Pairs | Separate radii (ms) | Same circle (ms) | Same circle, baseline (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 25 | 300 | 0.021 | 0.026 | 0.227 |
| 50 | 1,225 | 0.067 | 0.085 | 0.808 |
| 100 | 4,950 | 0.238 | 0.304 | 3.376 |
| 200 | 19,900 | 0.887 | 1.157 | 13.139 |

The [pair check](../src/sim/encounters.crs) first compares the radial intervals. For overlapping intervals, it bounds the possible change in separation during the batch. If the gap exceeds this bound, the pair cannot reach the approach distance. Otherwise, the scheduler searches the interval. Each batch still visits all pairs. The [traffic tests](../tests/game/traffic.crs) compare the guard and impact with a replay in physical ticks.

For a controlled comparison, run the same test on one processor with and without the separation bound. At 200 flights on one circle, two runs gave 15.242 and 15.077 ms without the bound. With the bound, the times were 1.164 and 1.178 ms. The encounter guard stayed at tick 182.

A separate test used 200 vehicles with fixed orbits. One check of twelve intervals took 1.092 ms on the shared circle. Twelve separate checks took 13.094 ms in total. Both methods gave the same clearance. Reuse across frames would require invalidation on a burn, a release or a change to the set of vehicles. The game checks the requested interval each time.

Two parked rovers on Pip took 0.003 ms per batch. With one powered vehicle among 200 flights on separate radii, the scheduler advanced one tick in 0.735 ms. The [map](../src/ui/route.crs) can use 8 ms per frame. A 60 Hz frame has 16.67 ms in total. Measure the complete frame with the map open before increasing the forecast budget. Repeat the [crossing debris test](aerodynamic-debris.md#breakup-with-a-second-flight) for a large breakup.

## Coverage by system

| Area | Evidence | Next acceptance check |
| --- | --- | --- |
| Vehicle assembly and parts | [Custom parts](parts.md), parametric sections, symmetry, stage editing, saved designs and six stock designs | Compare the fuel and delta-v shown in the bay with actual cutoff and separation on an asymmetric launcher. |
| Local flight and damage | [Pressure loads](aerodynamic-flight.md), elastic mounts, landing gear, wheels, terrain, structures, breakup and sleep | Land on uneven rotating terrain, wait through warp, drive or relaunch and strike a detached part. |
| Gravity and navigation | Six planets, twelve moons, prescribed paths, analytic parking, numerical transitions, target approaches, plane crossings and Lagrange points | Check the first encounter after a finite burn. Repeat after a correction and a long coast. |
| Mission operations | [Rendezvous and docking](player-guide.md#dock-two-vehicles), propellant transfer, multiple launches, event log and script state in one mission save | Save before a burn. Change focus, reload and repeat. Add named saves and a recovery point before a long trip. |
| Automation | [Crust controllers](flight-controllers.md), editor, parallel scripts, ordered callbacks, conflict detection and forecast queries | Check a background burn while another flight reaches a manual stop. Verify callback order and fuel use after a reload. |
| Presentation and delivery | SDL3, Vulkan, sound, map, port camera, Linux and Windows packages | Check legibility, frame time and audio on hardware during approach and breakup. Software Vulkan smoke tests verify the display path only. |

## Next complete flight

1. Build a lander with the stock parts. The [scale tests](system-scale.md) give the 2 m probe with legs a reserve of 4.08 km/s after ascent. Use this as a starting design.
2. Launch from Lyra. Use the actual cutoff state for the transfer. Record the times, propellant and predicted apsides before each burn. Use the live maneuver nodes. The F8 preview uses instantaneous impulses and discards edits on exit.
3. Capture at Loom, land, wait through warp, lift off and return to Lyra. Record the approach error, touchdown speed, failed parts, fuel reserve and entry time. Repeat critical intervals with one worker and with the default pool.
4. Save before capture. Load the mission and repeat the flight after a change of focus. Check event order, burn times and the outcome. Use the first difference to select the next correction.
5. Repeat with Keel for the binary encounter and Anvil for surface rotation. Use Flint for long burns. The [transfer estimates](system-scale.md#interplanetary-transfers) check stellar arcs. They exclude finite burns and landing control.

Keep new worlds, interstellar travel, entry heating, water dynamics and player construction separate from this flight.
