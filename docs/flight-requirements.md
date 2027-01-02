<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight and mission requirements

These requirements specify the results that a player can observe. See the [simulation summary](development.md#simulation) for implemented behaviour and the [vehicle design](vehicle-physics.md) for the equations.

Section 1 records the flight requirements. Sections 2 and 3 give proposals for extensions and tests. Section 4 gives checks for a change to the design.

## 1. Requested capabilities

| ID | Capability | Expected result |
| --- | --- | --- |
| F1 | Terrain and structures | A vessel can contact slopes, ridges, cliffs, craters, runways and buildings on any solid body. A change in camera distance or terrain detail cannot move the contact surface. Include structures that the player builds if construction is enabled. |
| F2 | Landing and rolling | Legs support a parked craft. Wheels can roll, steer, brake, skid and lose contact. Suspension can compress and reach its travel limit. A craft can bounce, slide, tip over, stop and take off again. |
| F3 | Atmosphere | Calculate drag from motion relative to the local air. Account for attitude, exposed parts and changes in shape after staging or deployment. Show the effect on the flight path and structural loads. |
| F4 | Vessel collisions | Detect contact between vessels, detached parts, debris and surface structures. Include the first instant after release. Detect fast crossings even if both objects are clear at the start and end of a step. |
| F5 | Damage and breakup | Use the contact location, direction, relative motion and part strength to determine damage. A local failure can break a mount, disable a part or split a vessel. Each surviving assembly continues to move and can cause another impact. |
| F6 | Flight continuity | Change between thrust, gravitational coast, atmospheric flight and surface contact without a jump in position, velocity, attitude, spin or time. Retain the effects of earlier burns, damage and fuel use. |
| F7 | Stable parking orbits | A vessel in a parking orbit must remain stable indefinitely without corrective burns. Preserve its expected orbit shape and phase through time warp, changes of focus, saves and reloads. |
| F8 | Maneuver planning | Add, edit, reorder and remove future burns. Show the burn time, direction, duration, required velocity change, fuel use and resulting path. Identify the first infeasible burn and its effect on later maneuvers. |
| F9 | Encounters | Predict the time, location, closest distance and relative velocity of encounters with moving bodies and vessels. Show flybys, impacts, atmospheric entry and escape. Distinguish a close pass from a rendezvous. |
| F10 | Lagrange points | For a selected pair of bodies, show L1 through L5 and the trajectory in the rotating frame. Let the player plan a transfer, observe drift and make corrections near a point. |
| F11 | Time warp | Support long coasts and controlled acceleration during active flight. Show the actual rate. Stop or reduce warp before an event that needs player input. Resolve events in time order even when several occur during one display frame. |
| F12 | Distance and time scales | Fly from a surface to another planet or star system and back to close operations. Preserve local distances, low relative velocities and the timing of short burns after long travel. |
| F13 | Celestial motion | Stars, planets and moons follow prescribed trajectories. The simulation must calculate the position of a given body at a specified future time in constant time. The work per query must be independent of the time interval and the number of revolutions. |

### Prediction and simulation scope

For a maneuver node preview, assume that vessels can pass through each other in space. Report the start and end of each close encounter. Stop the predicted path of each vessel at atmospheric entry or when terrain can first affect it. Show the time, location and cause. Continue predictions for independent vessels.

Full flight retains the collision and damage requirements in F4 and F5. Only full flight can establish clearance for time warp. A maneuver preview can end before the outcome of an encounter is known.

F13 applies to a single position query. A search for the first encounter can require many queries. The form and complexity of the prescribed trajectories remain open. The gravity model for vessels also remains open.

For now, exclude relativistic effects and communication delays from all missions, including interstellar flights.

### Preferences and capacity

| Topic | Priority | Target |
| --- | --- | --- |
| Parking orbit prediction | Desirable | Calculate a parked vessel's future position in constant time. The stability guarantee in F7 applies regardless of query cost. |
| Structural flexibility | Highly desirable | Simulate structural flex under load. The level of detail remains open. |
| Player-built structures | Highly desirable if construction is enabled | Allow damage and destruction. The level of detail remains open. |
| Concurrent objects | Minimum scale | Support at least hundreds of simultaneous vessels, parts and debris objects. Exact counts and the mix of active and inactive objects remain open. |

### Optional water

Specify entry loads, buoyancy, drag, flotation, flooding and sinking. A craft can strike the seabed or shore. Test a slow splashdown, a fast impact and a floating craft that loses a sealed part. Decide separately whether waves affect motion.

## 2. Proposed additions

### A persistent world

- **One mission clock.** Give every vehicle, celestial body, command and forecast a time on the same clock. A change of focus, map view, display rate or worker count must preserve event order.
- **Independent missions.** Let the player launch a second vehicle while the first remains in flight. A crash disables control of the affected vehicle. Continue to simulate the wreck. Keep other vehicles, moving debris, landed craft and structures available for later encounters.
- **Background activity.** A distant craft can run a program, burn fuel, enter an atmosphere or hit another craft. Before a time jump, check all affected missions. If the game cannot process an event at the requested rate, slow down and identify the cause.
- **Save and resume.** Preserve identifiers, clock, part connections, damage, resource quantities, controller state, pending events, targets and plans. Resume a burn or a landing without repeating an action. Report missing part or script definitions before changing the saved mission.
- **Debris policy.** Specify which objects the game retains and how the player can remove them. A change of camera distance cannot remove a hazard.

### Relative motion and contact

- **Moving surfaces.** Give bodies rotation axes and rotation rates. A parked vehicle follows its surface. Measure wheel speed relative to the runway, airspeed relative to the air and docking speed relative to the target port.
- **Surface reference.** Show altitude above the reference surface, clearance above local terrain and speed toward the surface separately. Use the same physical surface for contact, landing predictions and controller measurements.
- **Stable support.** Support several legs or wheels at the same time. A parked craft must stay at rest until a force or a change of support moves it. Include a moving deck, a collapsing leg and the removal of a supporting structure.
- **Safe separation.** Preserve the velocity of each part at release. Apply the specified separation impulses. Parts that start in contact and move apart must separate cleanly. If a booster rotates back into the core immediately, resolve that impact. A fixed period of immunity would miss it.
- **Rendezvous and docking.** Track ports, closing speed and alignment. Distinguish capture from a collision. Support docking, resource transfer and undocking. Preserve mass and momentum. Define who controls the joined vehicle and each vehicle after release.
- **Failure consequences.** Track lost thrust, fuel leaks, broken feed paths, disabled controls and structural overload. Show the first failed part, cause, time and subsequent failures. A surviving stage can remain controllable.

### Atmospheric flight and propulsion

- **Aerodynamics.** Include lift, stability, shielding, control surfaces and parachute loads. Account for air density and speed changes during entry. Decide whether to model wind, compressibility and stall.
- **Heat.** Model [airflow, propulsion and stellar heat, passive cooling, shielding and damage](flight-heat.md). Include shadows from planets and moons. Show the difference between a safe aerobrake, an escape and a destructive entry.
- **Real burn limits.** Include vehicle turning time, available torque, engine start and shutdown, throttle range, propellant supply and changes in mass. Support long periods of low thrust. A forecast must identify any assumption of an instantaneous burn.
- **Resources over time.** Decide whether power, eclipses, fuel boil-off and consumables can interrupt a mission. If enabled, predict depletion and restoration during warp.

### Navigation, forecasts and automation

- **Reference frames.** Identify the origin, axes, units and time of each measurement and command. Support inertial, surface, orbital, rotating pair and target-relative views. Changing the view must preserve the physical trajectory.
- **Maneuver controls.** Let the player set a burn along the velocity vector, along the orbit normal or in the radial direction. Show the frame and the direction at ignition. Specify whether the thrust direction stays fixed in space or follows the moving frame during the burn.
- **Shared predictions.** Give the map, alarms and [flight controllers](flight-controllers.md) consistent event times and definitions. Distinguish the current trajectory from a proposed plan. Show the forecast horizon and any uncertain interval. Invalidate affected predictions after a burn, failure, target change or plan edit.
- **First event.** Find the first relevant encounter, including an entry and exit inside one warp interval. A small burn change can move an encounter to another revolution. Show that difference or indicate uncertainty before the player commits.
- **Automation.** Specify the owner of each script, command and alarm after staging, damage or docking. Keep independent scripts isolated. Preserve callback order and conflict rules. Account for every scheduled callback during warp or limit the rate before the next callback.
- **Player intervention.** Allow the player to set an alarm, warp to a lead time, cancel a burn and take control. Identify the vessel and event that interrupted warp. Define the order of simultaneous actions, including a fuel cutoff, stage command and impact.

## 3. Proposed acceptance flights

Record the initial world, timed commands and observed events. Compare normal speed with the highest permitted warp over the same interval. For long missions, use an independent reference trajectory and repeat the critical intervals at normal speed. Repeat with a save and reload, a change of focus and a different worker count. Compare event order, affected objects, outcomes and numerical errors.

| Flight | Pass condition |
| --- | --- |
| Land on a rotating moon | Three legs settle on uneven ground. The lander stays at the same surface coordinates through a long warp. It can lift off again. |
| Roll across a runway seam | A wheel crosses the seam without a false impact. Braking on a slope can cause a skid. A fast strike on a narrow obstacle damages the correct gear. |
| Separate paired boosters | One clears the core. The other turns back and strikes it. A fragment then hits a second vessel. No contact is lost or applied twice. |
| Leave a satellite in a parking orbit | Check shape and phase after increasing numbers of revolutions. Repeat with a nearby moon under conditions that qualify for F7. The satellite must stay in orbit without corrections. Compare direct prediction with repeated advances, warp and reloads. |
| Predict a moving target | Query the same celestial body at dates in a different order each run. Include dates many revolutions apart. Check the positions against the prescribed path. Verify that the bound on work per query stays independent of the prediction interval. Measure the same cost separately for a parked vessel. |
| Return through the atmosphere | The maneuver preview ends at entry. Full flight reaches entry within the declared uncertainty for the same commands and no intervening collision. A shallow pass exits the atmosphere. A deeper pass lands or breaks up. |
| Dock after a long coast | Two craft approach with a large shared orbital velocity. The measured closing speed stays continuous through a frame change. Dock, transfer fuel and separate. Check the mass and momentum balances. |
| Plan a multi-burn flyby | Edit the first burn. The later encounter and alarm change together. Execute the finite burn and compare the closest approach and encounter time with the prediction. |
| Operate near Lagrange points | Test a correction near L1 and motion around L4 or L5. Compare drift and return times with reference trajectories for the selected gravity model. |
| Warp with two missions | A distant probe reaches its burn before the selected craft arrives. Process the burn or stop for the player. A later impact on the probe does not stop the selected craft. |
| Arrive at another star | After the longest supported trip, perform a short correction and approach a local target. Compare separation and relative speed with an equivalent test started near the target at the arrival time. |

## 4. Design review

For each change, record the operating limits and compare them with the acceptance flights. References such as F7 identify requirements in section 1.

| Decision | Question to resolve |
| --- | --- |
| Parking orbits | Which orbits qualify for F7? How does the player identify them? Which events end the guarantee? How does the vessel enter and leave a parking orbit without a discontinuity? |
| Gravity and celestial paths | How complex should the prescribed trajectories be? Which bodies affect a vessel in each region? How should perturbations, flybys and motion near Lagrange points coexist with F7? Which pairs support L1 through L5? |
| Structural response | What degree of flex, vibration and damping affects flight? How much detail should damage, collapse and debris from player-built structures have? |
| World scale | What are the largest system separation, smallest contact feature, maximum flight and closing speeds, longest unattended coast and longest mission? |
| Accuracy | Set separate tolerances for surface drift, contact penetration, docking speed, orbital phase, encounter distance and event time. Specify the reference case and duration for each tolerance. |
| Warp and forecasts | Specify the maximum warp factor and prediction horizon for the test. Which events interrupt warp automatically? How much warning does the player need? |
| Control and persistence | Can unattended scripts execute burns? Which actions require confirmation? What happens to a script if its control part is destroyed? Can structures move or change the terrain? Which debris remains hazardous? |
| Capacity and cost | Specify the vessel count, parts per vessel, debris count, active contacts and simultaneous forecasts for each test. Set limits for frame time, prediction latency, memory and save size on named hardware. |

Use the acceptance flights to compare candidate methods. Measure errors and cost on the same missions. Record any change in the first event, landing outcome or required maneuver even if the average position error is small.
