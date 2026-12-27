<!-- SPDX-License-Identifier: Apache-2.0 -->

# Mission audit after the addition of Veil

The baseline is `c13a92d`. Use the [flight requirements](flight-requirements.md) to check the results. The next acceptance flight should start on Lyra, land on Loom and return. First correct the problems with time warp, rotating surfaces and launch guidance.

## Repeat the audit

Run `make audit-mission` on a source build. This command uses one worker and the game simulation. It prints measurements. A zero exit status means that the measurements are complete. Check the values below to identify failures.

Run `make test` for the regression checks. Run `make test-audio` for the mixer and `make smoke` for the window and graphics. The [build workflow](../.github/workflows/build.yaml) checks the source layers, archives and a short flight on Linux and Windows. Add the forecast checks and a short mission replay to CI. Keep timing measurements separate from pass conditions on shared runners.

## Flight requirements

The checks below use the stock system unless the test specifies another system. The Linux run used software Vulkan and the dummy audio driver. It did not include a Windows run or a complete return flight.

| Requirement | Evidence | Test still necessary |
| --- | --- | --- |
| F1–F3. Surface and atmosphere | [Local flight](../tests/game/worlds.crs) checks landing, rest through 1.25 turns of Anvil and lift-off. [Rolling](../tests/game/rolling.crs) checks energy loss. [Pressure](../tests/game/pressure.crs) checks drag after a reload. | Land on a slope with an asymmetric vehicle. Compare wheel clearance and contact loads before and after a reload. |
| F4–F6. Contact, damage and continuity | [Debris tests](../tests/game/ground_strike.crs) check simultaneous contact with the ground and a motor. A single vehicle retains its attitude and spin across the rotating boundary. Two vehicles can miss a collision there. | Use the Anvil case below to check contact between flights in different frames. |
| F7. Parking | [Live flight](../tests/game/clock.crs) checks phase after 90 days. A [forecast](../tests/forecast/plans.crs) covers 95 years of parking without force integration. | Check phase after a sequence of focus changes, saves and reloads near the edge of the parking region. |
| F8–F9. Burns and encounters | At 45 s after the node, the [long burn](../tests/game/burn.crs) had a position error of 0.306 m and a velocity error of 0.00561 m/s. A [rendezvous](../tests/game/auto_meet.crs) gave 49.966 m of separation against a plan of 49.936 m. | Compare the first encounter and the fuel reserve after several finite burns. |
| F10. Lagrange points | The [chart](player-guide.md#target-a-lagrange-point) distinguishes exact and nominal points. The [target checks](../tests/game/lagrange.crs) include a custom system. | Fly a correction near L1 and measure the drift near L4 in the rotating view. |
| F11. Time warp | A manual burn can pass during one update. An idle docked pair limits the whole mission to single ticks. | Check the first required stop across all launches. |
| F12–F13. Scale and celestial motion | Vesper has six planets and twelve moons. The [ephemeris](../src/forecast/ephemeris.crs) evaluates the prescribed orbits at the requested time. Work depends on the system size and is independent of the number of revolutions. | Verify a distant arrival and a short correction at Veil. A flight to another star requires a second stellar system. |

## Results that affect flight

### Time warp can pass a manual burn

The [manual flight](../benchmarks/mission/coast.crs) starts in a circular orbit at 90 km. A 12 m/s maneuver at 120 s requires ignition at 119.8 s. One 16 ms update at 1,000,000× advanced flight time to 16,000 s. The player had no opportunity to start the engine.

[Burn tracking](../src/game/burn_tracking.crs) reads the batch length to prepare the meter. It cannot shorten the batch. The [mission scheduler](../src/game/scheduler.crs) checks controller times, physics and traffic. A manual node supplies no deadline.

Give the player a stop before ignition. Use the earliest stop for all flights. End the [current update](../src/app/flight.crs) at that stop and identify the flight and node. Preserve the selected multiplier until the player resumes. Check node edits, deletion, two simultaneous burns, script control, a change of focus and a reload. A slow frame must leave the selected rate unchanged.

### A collision can go undetected at Anvil

The [contact test](../benchmarks/mission/contact.crs) puts one capsule on each side of the local physics boundary. The centres are 3 m apart. The gap is 1 m and the closing speed is 100 m/s. Expect an impact after approximately 10 ms. Neither centre crosses the boundary during the first 16.67 ms tick.

| Body | Hits in that tick | Time (ms) | Hulls at the end of the tick |
| --- | ---: | ---: | --- |
| Reed | 1 | 10.003 | 0.133 m apart |
| Anvil | 0 | — | 0.654 m of overlap |

The exact [contact calculation](../src/sim/sweep.crs) rotates the local body into the mission frame. Three earlier checks can reject the pair. They add the motion of the origin to quantities in rotating axes. See `nearFlights` in [traffic.crs](../src/sim/traffic.crs), `contactShapes` in [encounters.crs](../src/native/encounters.crs) and `closeParts` in [sweep.crs](../src/sim/sweep.crs).

Use a common frame for the position, velocity, part orientation and swept bounds at each sample time. Include the velocity from rotation and the rotation of the projected shape. Keep the local checks for pairs in the same frame. Repeat at several spin phases, in both launch orders and after a reload. Check the first hit time, speed and impulse. Include a near miss.

### The preset ascent reaches a local parking orbit at 13 of 16 sites

The [site test](../benchmarks/mission/sites.crs) starts a new game at each solid body. It selects the site and launches the preset with its assigned controller. At 300 s, require zero throttle, no mount failure and a [parking orbit](../src/forecast/parking.crs) around the launch body. The [launch site regression](../tests/game/worlds.crs) checks one second of flight and a retry at each site.

| Site | Result at 300 s | Constraint |
| --- | --- | --- |
| Echo | The reference changed to Wisp. | The inner gravity region ends 81 km above the surface. |
| Needle | The reference changed to Veil. | The inner gravity region ends 25 km above the surface. |
| Hush | Periapsis was 80.018 km. | The atmosphere extends to 84 km. |

The [preset script](../controllers/ascent.crs) uses 80 km for the periapsis target and 86 km for the altitude target. Supply the launch body, the upper limit of air or terrain and the upper limit for a local parking orbit to the script. Select the ascent profile and cutoff from this interval. Stop with a reason if the vehicle cannot reach the requested orbit. Check both apsides and the original reference after a long coast.

The [bay](../src/ui/assembly.crs) calculates lift TWR from gravity at the reference radius. The [launch check](../src/sim/contact.crs) uses local acceleration. On Anvil these values are 12 and 1.032 m/s². Use the same pad state in both places. The [course selector](../src/game/assembly.crs) covers −90° to +90°. At the initial pad position, the zero-degree [course](../src/sim/guidance.crs) points along +X. Anvil rotates the pad towards −X. Permit the opposite course at the same fixed pad. Show the angle to the target orbit and the delta-v available after each separation.

### A docked pair limits every flight to individual ticks

With three independent vehicles, the [coast test](../benchmarks/mission/coast.crs) advanced 960,000 ticks in one batch. With two vehicles connected through two ports, the independent vehicle advanced one tick. [Orbit preparation](../src/sim/coast.crs) selects local motion for the joined bodies. The scheduler uses the shortest interval for all flights.

Test a single passive assembly on a retained orbit. Keep the relative port poses and the separate flight identities. Stop before a command, load change, encounter or entry. Check momentum, joint loads and separation velocity after a long coast and a reload. Compare against individual ticks over short intervals before enabling this mode.

### Fleet cost depends on the orbits

Each case starts with separate launches in circular orbits. The first set starts at a radius of 690 km with 1 km between radii. The second set has equal angular spacing on one circle of radius 690 km. No craft enters the 25 m approach range. Each call requests 960,000 ticks. Discard the first call and time the next 11. The table gives median times on a Threadripper PRO 7995WX under Linux. It excludes drawing, input and sound.

| Flights | Separate radii (ms) | Same circle (ms) |
| ---: | ---: | ---: |
| 25 | 0.020 | 0.227 |
| 50 | 0.051 | 0.808 |
| 100 | 0.195 | 3.376 |
| 200 | 0.637 | 13.139 |

At 200 flights, `trafficSpan` visits 19,900 pairs per batch. The [pair check](../src/sim/encounters.crs) can reject separate radii immediately. On one circle it repeats the search for each pair. The slowest of the 11 samples took 15.665 ms. The [map](../src/ui/route.crs) can also use 8 ms per frame. A 60 Hz frame has 16.67 ms in total.

First test reuse of a proven interval of separation for unchanged orbits. Compare every first encounter, guard tick and impact with an exhaustive replay. Include a burn, a release and a change of focus. Measure the complete frame with the map open. Also repeat the [crossing debris test](aerodynamic-debris.md#breakup-with-a-second-flight). A previous 1,000-part run took 21.78 ms for one tick.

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

Keep new worlds, interstellar travel, entry heating, water dynamics and player construction separate from this flight. The first three failures above already occur with the stock system.
