<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight readiness before thermal damage

[Research record](README.md) · Results apply to the test conditions in this report.

This review records the failures at `69fbfd8`. The [mission audit](mission-audit.md#loom-round-trip)
gives the new results for the powered lander and the fleet. See the
[flight heat tests](../flight-heat.md) for the results after integration.
Pause optimization of solar projection until a flight test shows that
the calculation prevents the game from meeting its frame time target.

## Status against the flight requirements

The [requirements](../flight-requirements.md) specify results for the player.
The [mission audit](mission-audit.md) gives the flight results after correction.

| Requirements | Available in the game | Test that matters for the next release |
| --- | --- | --- |
| F1–F5. Surface, flight in air and damage | Terrain contact, wheels, legs, pressure loads, elastic mounts, collision and breakup | Return with an exposed engine and landing gear. Check which parts survive and whether the vehicle can still land. |
| F6–F7. Continuity and parking | The [90-day test](../../tests/game/clock.crs) keeps the orbit through power loss. | Check control and stored resources after a coast, separation, change of focus and reload. An intact orbit alone cannot establish mission success. |
| F8–F10. Navigation | Finite burns, encounter markers, target approaches and a rotating view for Lagrange points | Compare the first infeasible burn with flight. Keep the end of the maneuver preview at atmospheric entry. |
| F11. Time warp | One scheduler checks flights for commands, approaches and electrical events. | Check the first warning on a background flight while the selected flight approaches ignition. Give the player time to act. |
| F12–F13. Scale and celestial motion | One system with prescribed paths, seven planets and twelve moons | Check a powered arrival at a distant body. Travel to a second star requires another system. |

## Failures at the review revision

At the review revision, `make test` passed on Linux. The single-worker runs of
`build/loom-bench --workers 1 --test` and
`build/mission-bench --workers 1 --test` both failed.

The [Loom flight](../player-guide.md#fly-to-loom-and-back) exercises assembly,
launch, a planned departure, capture during another flight, a save and
reload, two landings and a return through air. It is the best available
check of these systems together. The first successful flight preceded the addition of electrical power.

| Priority | Finding | Check for a correction |
| --- | --- | --- |
| 1 | The stock Loom probe has 60 Wh, a 10 W load and no generator. It loses control after six hours. The first burn starts almost 23 hours after launch. | Supply power through the last landing with a reserve. Include staging and eclipses. Check mass, drag and the departure window again. Complete both runs of `make audit-loom`. |
| 1 | The [burn forecast](../../src/game/burn_prediction.crs) reports `BURN_READY` for that departure. It checks thrust and propellant. It omits the loss of electrical power before ignition. This affects the first infeasible burn in F8. | Show the first burn that cannot start. Give the same cause to the player and the controller. Check a temporary outage with recovery before ignition. Identify any interval with unknown power status. |
| 1 | In `make audit-mission`, the [fleet test](../../benchmarks/mission/coast.crs) expects every call to advance 960,000 ticks. The second call stops after 335,990 ticks. The docked flight reaches 21,600 s and loses power. The scheduler correctly ends the batch. The assertion prevents the subsequent contact and launch tests from running. | Check power loss and the next batch separately. Measure uninterrupted coasts in a period with sufficient charge. Keep the thrust check after the timed runs. |
| 2 | The [panel path](../../src/game/panel.crs) uses the local gravity parameter. [Conic limits](../../src/sim/encounters.crs) use the home value for periapsis and angular rate. A circular orbit of radius 450 km around Flint gives 81 km before the surface clamp and 310 km after it. | Use the gravity parameter of the conic. Check circular and eccentric orbits around bodies with lower and higher gravity parameters than Lyra. Check the light sampling interval and the encounter bounds. |

To reproduce the first two failures at `69fbfd8`, use the [Loom replay](../../benchmarks/loom/run.crs)
with one worker. At 620 s, read the circuit and the first planned burn.
The probe had 58.278 Wh left. The scheduler reported zero charge at
about 21,600 s. Ignition was due at 82,668 s. At 82,722 s the vehicle
still had its full parking orbit supply of 2,440.31 kg of propellant.
No departure occurred. The [power cut](../../src/game/electric.crs) clears
throttle and steering. The orbit continues.

At a constant 10 W, the previous touchdown time of 129,308 s requires
359.19 Wh. One [300 Wh battery](../../parts/stock/electric.crs) and the
probe give 360 Wh if both stay connected. That leaves less than five
minutes of reserve before accounting for the extra 80 kg. The revised
lander carries four fixed panels with a total mass of 48 kg.

The [regular flight tests](../../tests/game/electric.crs) now check the stock
power supply and the first burn that needs more charge than is available.
Use `make audit-loom` for the complete return. Repeat the
[transfer](transfer-experiment.md) and [Keel](keel-experiment.md) tests
after each change to the stock vehicle. All six transfer cases and three
Keel captures passed with the revised lander.

## What heat must change for the player

At the time of this review, the flight simulation calculated drag, mount
loads, breakup and recovery without heat. The [thermal experiment](thermal-experiment.md)
adds heat to the same pressure pass and uses a test shield. A temperature
crossing in that program records a time. The vehicle stays intact.

| Player decision | Evidence from the experiment | Missing flight result |
| --- | --- | --- |
| Can I return without a shield? | With three skin zones and 10 s of lateral heat transfer, the bare pod reached 1,061 K at 2.08 km/s and 1,660 K at 2.95 km/s. The trial limit was 1,100 K. | Fly a low orbit return to parachute deployment and touchdown. Repeat the fast return and identify the first failed part. |
| Which end should face the air? | At 2.95 km/s, the shielded pod reached 290 K base first and 1,270 K nose first. A single skin temperature hid the nose failure. | Let the player steer. Show the exposed part and a warning in time to correct the attitude. Compare with a tumble. |
| Is the extra shield mass useful? | A dry plate survived the aligned 2.95 km/s pass. At 4.20 km/s, 20 kg of coating was insufficient and 140 kg protected the plate. | Decide which trips need a consumable. Compare the mass cost with a shallower approach. Avoid a fill control if it never changes the decision. |
| Should I make another pass? | Two shallow passes left the atmosphere. The test kept the heat between passes and used zero sunlight during the coast. | Distinguish a bound exit from escape. Check the next pass after cooling, a focus change and a reload. |

The [entry test](../../experiments/thermal/entry.crs) uses one crew pod and
at most one shield. Most runs hold a fixed angle and stop at 290 m/s,
the reference surface or atmospheric exit. The zone boundaries fit the
2 m pod. The [implicit solver](../../experiments/thermal/solve.crs) permits
only one surface with coating per tree. The Loom return uses a 1 m
probe with a tank, engine, legs and parachute. A pod test cannot
predict which of those parts fails.

## Original priorities before integration

1. **Test a complete return.** Keep the maneuver preview boundary at
   atmospheric entry. Use the existing pressure pass and the actual
   attitude in flight. Compare the same approach with and without
   protection. Require a warning, the cause and part in the flight log,
   and either recovery or continued motion after damage. Check the stock
   ascent and the Loom mission as controls.
2. **Check continuity.** The [flight step](../../src/sim/step.crs) can
   repeat a force calculation and shorten an interval for contact.
   Apply heat and coating loss once for the time actually advanced.
   Keep each part's state across separation, docking, vehicle selection
   and reload. Repeat at 1× and physical warp. Compare the first affected
   part, event order and outcome. Check the result with a different
   worker count. Measure complete frame times during entry and breakup.
3. **Choose a stellar hazard.** Decide which equipment needs protection
   near the star and what action prevents loss. Use average heating
   where the upper bound on temperature excludes a warning. Include
   the initial heat in each part. Keep panel electricity separate.
   Resolve the light and attitude in detail only
   where a warning or damage is possible. Check the warning against
   other flights, power events and planned burns at maximum warp.

The stellar threshold changes the amount of work. For the cold
three-part test vehicle, the [upper bound](thermal-experiment.md#change-to-detailed-heating)
at Lyra is 297 K. At 9.057 times that flux near Flint, the same bound
is about 515 K. The experiment used 355 K to produce an event.
With a limit of 1,100 K on every skin, sunlight alone could not cause
that event there. These values apply to the trial geometry and initial
temperatures. They are not material ratings.

The [coast test](../../experiments/thermal/deferred.crs) requires one body
per flight, independent elliptic orbits about one host and no docking.
Its timing excludes the complete game frame. The [power test](../solar-power.md#flight-tests)
measured 14.97 ms at the 95th percentile for the scheduler with eight
workers, 100 spinning vehicles with fixed panels and one million ticks
per request.
At 60 frames per second the entire frame has 16.67 ms. Measure the same
mission with and without heat before assigning a separate time budget
to rotation. Preserve the selected warp rate if the game must slow down.
