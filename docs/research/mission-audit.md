<!-- SPDX-License-Identifier: Apache-2.0 -->

# Mission audit after the addition of Veil

[Research record](README.md) · Results apply to the test conditions in this report.

See the [flight readiness review](flight-audit.md) for the effect of
electrical power on the Loom flight and the fleet test.

The baseline is `c13a92d`. Use the [flight requirements](../flight-requirements.md) to check the results. The [Loom round trip](#loom-round-trip) starts on Lyra and ends after the return landing. This report compares the original failures with the results after correction.

## Repeat the audit

Run `make audit-mission` on a source build. This command uses the game simulation. The command checks the burn stop, contact, coast and launch results. It prints timing measurements. The timing values have no pass limit.

Run `make test` for the regression checks. Run `make test-audio` for the mixer and `make smoke` for the window and graphics. The [build workflow](../../.github/workflows/build.yaml) checks the source layers, archives and a short flight on Linux and Windows. Add the forecast checks and a short mission replay to CI. Keep timing measurements separate from pass conditions on shared runners.

## Flight requirements

The checks below use the stock system unless the test specifies another system. The Linux run used software Vulkan and the dummy audio driver. The return flight uses the simulation without a window. The measurements apply to Linux.

| Requirement | Evidence | Test still necessary |
| --- | --- | --- |
| F1–F3. Surface and atmosphere | [Local flight](../../tests/game/worlds.crs) checks landing, rest through 1.25 turns of Anvil and lift-off. [Rolling](../../tests/game/rolling.crs) checks energy loss. [Pressure](../../tests/game/pressure.crs) checks drag after a reload. | Land on a slope with an asymmetric vehicle. Compare wheel clearance and contact loads before and after a reload. |
| F4–F6. Contact, damage and continuity | [Debris tests](../../tests/game/ground_strike.crs) check simultaneous contact with the ground and a motor. A single vehicle retains its attitude and spin across the rotating boundary. The [boundary tests](../../tests/game/mission_warp.crs) check contact in both launch orders. | Check a rotating vehicle with several parts at the boundary. |
| F7. Parking | [Live flight](../../tests/game/clock.crs) checks phase after 90 days. A [forecast](../../tests/forecast/plans.crs) covers 95 years of parking without force integration. | Check phase after a sequence of focus changes, saves and reloads near the edge of the parking region. |
| F8–F9. Burns and encounters | At 45 s after the node, the [long burn](../../tests/game/burn.crs) had a position error of 0.143 m and a velocity error of 0.000118 m/s. A [rendezvous](../../tests/game/auto_meet.crs) gave 49.966 m of separation against a plan of 49.962 m. | Repeat the [Loom encounter](#loom-round-trip) with a correction during the transfer. |
| F10. Lagrange points | The [chart](../player-guide.md#target-a-lagrange-point) distinguishes exact and nominal points. The [target checks](../../tests/game/lagrange.crs) include a custom system. | Fly a correction near L1 and measure the drift near L4 in the rotating view. |
| F11. Time warp | Warp stops at the first manual burn cue. A settled station can coast. | Repeat the [capture replay](#loom-round-trip) with a second active burn. |
| F12–F13. Scale and celestial motion | Vesper has seven planets and twelve moons. The [ephemeris](../../src/forecast/ephemeris.crs) evaluates the prescribed orbits at the requested time. Work depends on the system size and is independent of the number of revolutions. | Verify a distant arrival and a short correction at Veil. A flight to another star requires a second stellar system. |

## Results that affect flight

### Manual burns

The [manual flight](../../benchmarks/mission/coast.crs) starts in a circular orbit at 90 km. A 12 m/s maneuver at 120 s requires ignition at 119.8 s. In the baseline, one 16 ms update at 1,000,000× advanced flight time to 16,000 s. The player had no opportunity to start the engine.

The [flight loop](../../src/app/flight.crs) now checks the [first manual burn](../../src/game/burn_stop.crs) across all flights. The same update ended at 59.800 s. The pause screen shows the flight and node numbers. Resume at 1×. A slow frame keeps the selected rate.

The [tests](../../tests/game/mission_warp.crs) change the focus, edit and delete nodes, check equal deadlines and reload the mission. The [burn test](../../tests/game/burn.crs) switches the controller off and on. A flight with an active controller uses script deadlines.

### Contact across a rotating boundary

The [contact test](../../benchmarks/mission/contact.crs) puts one capsule on each side of the local physics boundary. The centres are 3 m apart. The gap is 1 m and the closing speed is 100 m/s. Expect an impact after approximately 10 ms. Neither centre crosses the boundary during the first 16.67 ms tick.

| Body | Baseline | Hits after correction | Time (ms) | Impact speed (m/s) | Final clearance (m) |
| --- | --- | ---: | ---: | ---: | ---: |
| Reed | One hit at 10.003 ms | 1 | 10.003 | 100 | 0.133 |
| Anvil | No hit and 0.654 m of overlap | 1 | 10.002 | 100 | 0.133 |

The [flight bounds](../../src/sim/traffic.crs), [part bounds](../../src/native/encounters.crs) and [contact calculation](../../src/sim/sweep.crs) use common axes. For two different frames, include the rotation of the position, velocity and part axes. Compare the rim penetration and the face penetration along the same axis. The tests check the time, speed and impulse after a reload. They include a pass without contact.

### Preset ascent

The [site test](../../benchmarks/mission/sites.crs) selects each solid body and launches the preset. At 300 s, require zero throttle, intact mounts and a [parking orbit](../../src/forecast/parking.crs) around the launch body. Sample the route and the live orbit one day later. Require the original reference and no surface entry. All 17 sites passed. On Cinder the preset reached a periapsis of 53.857 km and an apoapsis of 67.374 km. The baseline passed 13 sites at 300 s.

| Site | Baseline at 300 s | New periapsis (km) | New apoapsis (km) |
| --- | --- | ---: | ---: |
| Echo | Left the 81 km inner region | 20.542 | 33.789 |
| Needle | Left the 25 km inner region | 6.492 | 17.960 |
| Hush | Periapsis below the 84 km air limit | 90.016 | 103.475 |

The [controller](../../controllers/ascent.crs) reads the launch body, the upper limit of terrain or air and the inner gravity limit. It selects a lower climb speed for a narrow region. On Hush it raises the target above the air limit.

### Pad gravity and heading

The [bay](../../src/ui/assembly.crs) and the [launch check](../../src/sim/contact.crs) use the same pad position and effective gravity. On Anvil, the preset has 1.032 m/s² of downward acceleration. The reference gravity is 12 m/s². The [site regression](../../tests/game/worlds.crs) compares the bay value with the acceleration on each pad.

The [course selector](../../src/game/assembly.crs) has 24 positions at intervals of 15°. The test saves and loads all 24 positions. Course 180° gives heading 270° at the fixed equatorial pad. The extra Anvil launch reached a prograde orbit with apsides at 80.005 km and 93.310 km.

### Docked assemblies

In the baseline, two vehicles with two locked ports limited a third vehicle to one tick. The [coast test](../../benchmarks/mission/coast.crs) now measures the settling interval before the third launch. The joints settled in eight ticks. All three flights then advanced 12 times by 96,000 ticks. The next request for 960,000 ticks stopped after 143,990 ticks. Both station members lost power at 21,600 s. The third vehicle lost power ten ticks later. All three then advanced 960,000 ticks in one batch.

The [station model](../../src/sim/dock_coast.crs) uses the orbit of the centre of mass. It keeps a constant angular velocity for the small residual spin. Each member must have one body. The complete orbit must clear the local physics boundary and stay inside the inner gravity region. Include the offset of each member in the orbit and approach limits. A visitor can enter the 25 m range of a member before it reaches the station centre. The [tests](../../tests/game/mission_warp.crs) compare a short coast with 60 physical ticks. They check port separation, steering, thrust, approach, atmospheric entry risk, reload and momentum at release.

### Fleet cost depends on the orbits

Each case starts with separate launches in circular orbits. The first set starts at a radius of 690 km with 1 km between radii. The second set has equal angular spacing on one circle of radius 690 km. No craft enters the 25 m approach range. Each call now requests 96,000 ticks. Discard the first call and time the next 11. This keeps all samples within the six hours of stored power. At 200 flights, apply full thrust to one vehicle and check that each batch advances one tick.

The table gives earlier median times for 960,000 ticks per call on a Threadripper PRO 7995WX under Linux. It excludes drawing, input and sound.

| Flights | Pairs | Separate radii (ms) | Same circle (ms) | Same circle, baseline (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 25 | 300 | 0.021 | 0.026 | 0.227 |
| 50 | 1,225 | 0.067 | 0.085 | 0.808 |
| 100 | 4,950 | 0.238 | 0.304 | 3.376 |
| 200 | 19,900 | 0.887 | 1.157 | 13.139 |

The [pair check](../../src/sim/encounters.crs) first compares the radial intervals. For overlapping intervals, it bounds the possible change in separation during the batch. If the gap exceeds this bound, the pair cannot reach the approach distance. Otherwise, the scheduler searches the interval. Each batch still visits all pairs. The [traffic tests](../../tests/game/traffic.crs) compare the guard and impact with a replay in physical ticks.

For a controlled comparison, run the same test on one processor with and without the separation bound. At 200 flights on one circle, two runs gave 15.242 and 15.077 ms without the bound. With the bound, the times were 1.164 and 1.178 ms. The encounter guard stayed at tick 182.

A separate test used 200 vehicles with fixed orbits. One check of twelve intervals took 1.092 ms on the shared circle. Twelve separate checks took 13.094 ms in total. Both methods gave the same clearance. Reuse across frames would require invalidation on a burn, a release or a change to the set of vehicles. The game checks the requested interval each time.

Two parked rovers on Pip took 0.003 ms per batch. With one powered vehicle among 200 flights on separate radii, the scheduler advanced one tick in 0.735 ms. The [map](../../src/ui/route.crs) can use 8 ms per frame. A 60 Hz frame has 16.67 ms in total. Measure the complete frame with the map open before increasing the forecast budget. Repeat the [crossing debris test](aerodynamic-debris.md#breakup-with-a-second-flight) for a large breakup.

### Parking orbits around other bodies

The [live forecast](../../src/forecast/live.crs) gives the minimum and maximum
radius of a [parking orbit](../../src/forecast/parking.crs). Use these limits
only if the orbit starts at or before the time of the request. An orbit
that starts after a change of reference body cannot give clearance for
the approach to that body.

For two free vehicles around one body, the gap between the radial intervals
is a lower bound on separation. For different bodies, add the distances
from each apoapsis to the outer boundary of its gravity region.
The [moon check](../../src/forecast/ephemeris.crs) keeps these regions apart
at all orbital phases. The [planet check](../../src/forecast/world.crs) keeps
each system inside a separate radial interval. A stellar parking orbit
stays outside all planetary systems. Use zero for its contribution to
the gap.

The [traffic check](../../src/sim/solar.crs) requires a gap greater than
25 m and greater than the sum of the hull radii plus 1 m. Add a numerical
margin of 0.000001 m or one trillionth of the sum of the apoapsis radii,
whichever is larger. Use 64-bit radii. At 90 billion metres, adjacent
32-bit values differ by 8,192 m.

If two radial intervals around one body overlap or come too close,
use the [separation rate](../../src/forecast/core/sweep.crs). A common
rotation preserves distance. Subtract this rotation and bound the
remaining speed with the difference in angular velocity and the
eccentricity of each orbit. Allow for position error in the mission
frame. Divide the remaining gap by this speed to get a safe duration.
Use the longer of this duration and the clearance from the acceleration
bound. For a transfer, use only the acceleration bound.

The [parking tests](../../tests/game/parking_traffic.crs) check radial gaps
of 24 m and 26 m around a moon and around the star. They also check
separate systems, a burn after reload and a detached stage that leaves
its gravity region. For two circular orbits with 20 m between radii,
the first batch must stop before conjunction with 25 to 35 m between
the vehicles. In the collision test, both the
single-tick and maximum-warp runs must detect impact on tick 20.
Compare the [100-flight results](power-trials.md#mission-scheduler).

## Coverage by system

| Area | Evidence | Next acceptance check |
| --- | --- | --- |
| Vehicle assembly and parts | [Custom parts](../parts.md), parametric sections, symmetry, stage editing, saved designs and seven stock designs | Compare the fuel and delta-v shown in the bay with actual cutoff and separation on an asymmetric launcher. |
| Local flight and damage | [Pressure loads](../aerodynamic-flight.md), elastic mounts, landing gear, wheels, terrain, structures, breakup and sleep | Land on uneven rotating terrain, wait through warp, drive or relaunch and strike a detached part. |
| Gravity and navigation | Seven planets, twelve moons, prescribed paths, analytic parking, numerical transitions, target approaches, plane crossings and Lagrange points | Check the first encounter after a finite burn. Repeat after a correction and a long coast. |
| Mission operations | [Rendezvous and docking](../player-guide.md#dock-two-vehicles), propellant transfer, multiple launches, event log and script state in one mission save | Add named saves and a recovery point before a long trip. |
| Automation | [Crust controllers](../flight-controllers.md), editor, parallel scripts, ordered callbacks, conflict detection and forecast queries | Check a background burn while another flight reaches a manual stop. Verify callback order and fuel use after a reload. |
| Presentation and delivery | SDL3, Vulkan, sound, map, port camera, Linux and Windows packages | Check legibility, frame time and audio on hardware during approach and breakup. Software Vulkan smoke tests verify the display path only. |

## Loom round trip

Run `make audit-loom` for the [flight test](../../benchmarks/loom/run.crs). To fly the same vehicle, follow the [player procedure](../player-guide.md#fly-to-loom-and-back). Use the stock design, the first launch on Lyra and the saved heading. The departure time applies to this launch window. The [Loom program](../../controllers/loom.crs) checks the parking orbit and the selected moon before it adds the first node. The [maneuver program](../../controllers/maneuver.crs) controls the four burns. The Loom program controls the final descent and the launch from the moon.

The test uses the flight scheduler and the [map forecast](../../benchmarks/loom/burns.crs). Each result below uses the flight clock at 60 ticks per second. The orbit columns give the predicted heights at cutoff. The signed errors give the measured height minus the prediction. The negative periapsis for descent puts the path through the surface.

| Burn | Ignition (s) | Cutoff (s) | Predicted fuel (kg) | Fuel left (kg) | Periapsis (m) | Error (m) | Apoapsis (m) | Error (m) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Leave Lyra orbit | 82,663.667 | 82,715.833 | 904.020 | 1,510.10 | 82,703.2 | 0.0 | 8,532,516.8 | −24 |
| Capture at Loom | 105,381.817 | 105,399.050 | 298.709 | 1,211.39 | 16,969.5 | +0.2 | 17,064.9 | −0.2 |
| Start descent | 106,844.183 | 106,855.817 | 201.469 | 1,009.92 | −145,440.2 | 0.0 | 17,011.4 | 0.0 |
| Adjust Lyra entry | 128,088.967 | 128,091.033 | 7.111 | 338.68 | 20,000.4 | 0.0 | 9,629,431.2 | 0.0 |

The 60 Wh probe supplies its 10 W load for six hours in darkness. Four fixed panels on the lander tank add 48 kg. They can supply power after separation. The replay checks for at least one hour of stored power at the end of each scheduled batch on the active lander. The map marks the departure as dependent on sunlight. The probe had 57.68 Wh after landing on Loom and 60.00 Wh after landing on Lyra.

The revised vehicle reached a parking orbit of 80.005 × 87.382 km with 2,414.12 kg of propellant. The program commands 762.6453 m/s at 82,689.75 s. A descent burn of 222 m/s fits the remaining propellant in the transfer stage. The previous 240 m/s burn exceeded that supply.

All four burns started and ended on the predicted ticks. Each fuel error was below 0.001 kg. The forecast uses the local acceleration at each end of the burn for the half-tick velocity correction. On a control flight with a 762.6772 m/s departure, use of ignition gravity at both ends gave an approach error of 1,032 m. With the correction, the error was 23 m. On the stock flight, the predicted incoming periapsis was 16,974.6 m. At 105,000 s the measured value was 16,998.3 m.

At 105,100 s the test saves the mission. It flies the capture, loads the save, launches a rover on Lyra and keeps the rover in focus through capture. At 106,000 s it selects the lander again. Both passes gave a 16,969.8 m periapsis and a 17,064.6 m apoapsis. The position difference was below 0.1 mm. The test compares event types, subjects and times, and the remaining fuel.

| Landing | First load on a foot (s) | Speed before contact (m/s) | Mass (kg) | Fuel left (kg) | Damaged parts on the lander |
| --- | ---: | ---: | ---: | ---: | ---: |
| Loom | 107,077.683 | 0.648 | 1,483.39 | 705.39 | 0 of 12 |
| Lyra | 129,318.633 | 3.180 | 830.96 | 52.96 | 0 of 12 |

The lander retracts its legs at 128,500 s before atmospheric entry. Below 70 km, it fires the engine against the direction of travel until the speed decreases to 1,600 m/s. It extends the legs at 8 km. The highest part temperature during the [return](../flight-heat.md) was 794.5 K. The radar height was 4.67 m at first contact on Lyra.

Three results changed the flight controls and simulation.

- With speed feedback alone the lander hit Loom at 9.869 m/s. The descent program now includes the 2 m/s² deceleration of the target speed curve. It uses height above terrain for the last part of the descent.
- In the earlier flight, two pieces of the released stage still moved at 79 and 105 m/s at 107,200 s. Physical ticks continued until the debris came to rest. With the panels, at 107,200 s the mission advanced 60,000 ticks in one batch. The [two-rover test](../../tests/game/worlds.crs) isolates a second cause of slow warp. With both vehicles at rest on different worlds, the approach check reduced 60,000 ticks to 15,958. A pair of fixed sites now permits the complete batch. The lander lifted off at 109,000 s.
- The return path had a periapsis of 20,010.8 m at 128,500 s. The lander entered the atmosphere at approximately 128,870 s. In the first recovery test, full parachute drag at deployment put 139 kN on a joint with a limit of 125 kN. The canopy now opens over three seconds. The [recovery test](../../tests/game/recovery.crs) saves after one second and checks the remaining travel after a load.

## Next flight checks

The [departure experiment](transfer-experiment.md) tests four parking states and compares fixed and revised capture nodes at Loom.

The [Keel experiment](keel-experiment.md) checks escape, course correction and capture in the binary system. Use Anvil for surface rotation and Flint for long burns. The [transfer estimates](system-scale.md#interplanetary-transfers) check stellar arcs. They exclude finite burns and landing control.

Keep new worlds, interstellar travel, water dynamics and player construction separate from these checks.
