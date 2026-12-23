# Flight and mission requirements

**Status — Draft for review.** The [simulation summary](../README.md#simulation) describes the current game. The [vehicle physics design](vehicle-physics.md) gives possible methods. This document specifies the results that a player can observe.

The first section records the requested capabilities. The other sections propose additions, tests and decisions. Water and player construction are options.

## 1. Requested capabilities

| ID | Capability | Expected result |
| --- | --- | --- |
| F1 | Terrain and structures | A vessel can contact slopes, ridges, cliffs, craters, runways and buildings on any solid body. A change in camera distance or terrain detail cannot move the contact surface. Include structures that the player builds if construction is enabled. |
| F2 | Landing and rolling | Legs support a parked craft. Wheels can roll, steer, brake, skid and lose contact. Suspension can compress and reach its travel limit. A craft can bounce, slide, tip over, stop and take off again. |
| F3 | Atmosphere | Calculate drag from motion relative to the local air. Account for attitude, exposed parts and changes in shape after staging or deployment. Show the effect on the flight path and structural loads. |
| F4 | Vessel collisions | Detect contact between vessels, detached parts, debris and surface structures. Include the first instant after release. Detect fast crossings even if both objects are clear at the start and end of a step. |
| F5 | Damage and breakup | Use the contact location, direction, relative motion and part strength to determine damage. A local failure can break a mount, disable a part or split a vessel. Each surviving assembly continues to move and can cause another impact. |
| F6 | Flight continuity | Change between thrust, gravitational coast, atmospheric flight and surface contact without a jump in position, velocity, attitude, spin or time. Retain the effects of earlier burns, damage and fuel use. |
| F7 | Persistent orbits | A satellite in a stable orbit stays on its expected path when the player leaves it, accelerates time, saves and reloads. Preserve its position along the orbit as well as the orbit shape. Specify the duration and accuracy in section 4. |
| F8 | Maneuver planning | Add, edit, reorder and remove future burns. Show the burn time, direction, duration, required velocity change, fuel use and resulting path. Identify the first infeasible burn and its effect on later maneuvers. |
| F9 | Encounters | Predict the time, location, closest distance and relative velocity of encounters with moving bodies and vessels. Show flybys, impacts, atmospheric entry and escape. Distinguish a close pass from a rendezvous. |
| F10 | Lagrange points | For a selected pair of bodies, show L1 through L5 and the trajectory in the rotating frame. Let the player plan a transfer, observe drift and make corrections near a point. |
| F11 | Time warp | Support long coasts and controlled acceleration during active flight. Show the actual rate. Stop or reduce warp before an event that needs player input. Resolve events in time order even when several occur during one display frame. |
| F12 | Distance and time scales | Fly from a surface to another planet or star system and back to close operations. Preserve local distances, low relative velocities and the timing of short burns after long travel. |

### Optional water

Specify entry loads, buoyancy, drag, flotation, flooding and sinking. A craft can strike the seabed or shore. Test a slow splashdown, a fast impact and a floating craft that loses a sealed part. Decide separately whether waves affect motion.

## 2. Proposed additions

### A persistent world

- **One mission clock.** Give every vehicle, celestial body, command and forecast a time on the same clock. A change of focus, map view, display rate or worker count must preserve event order.
- **Independent missions.** Let the player launch a second vehicle while the first remains in flight. A crash ends only the affected mission. Keep other vehicles, moving debris, landed craft and structures available for later encounters.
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
- **Heat.** Specify heating, cooling, shielding and damage during entry and close stellar passes. Show the difference between a safe aerobrake, an escape and a destructive entry.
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
| Leave a satellite in orbit | First use an isolated planet. Check the orbital period, shape and phase against the two-body solution. Repeat with a nearby moon. Compare the drift with a reference trajectory that includes the moon. Warp, focus changes and reloads must keep the additional error within the same tolerance. |
| Return through the atmosphere | A shallow pass exits the atmosphere. A deeper pass lands or breaks up. The forecast and flight agree on the first event within the declared uncertainty. |
| Dock after a long coast | Two craft approach with a large shared orbital velocity. The measured closing speed stays continuous through a frame change. Dock, transfer fuel and separate. Check the mass and momentum balances. |
| Plan a multi-burn flyby | Edit the first burn. The later encounter and alarm change together. Execute the finite burn and compare the closest approach and encounter time with the prediction. |
| Operate near Lagrange points | Test a correction near L1 and motion around L4 or L5. Compare drift and return times with reference trajectories for the selected gravity model. |
| Warp with two missions | A distant probe reaches its burn before the selected craft arrives. Process the burn or stop for the player. A later impact on the probe does not stop the selected craft. |
| Arrive at another star | After the longest supported trip, perform a short correction and approach a local target. Compare separation and relative speed with an equivalent test started near the target at the arrival time. |

## 4. Decisions before solver selection

| Decision | Question to resolve |
| --- | --- |
| Orbit stability | Where must a parked orbit repeat? Where should other bodies perturb it? What drift requires a correction by the player? |
| Gravity and time | Which bodies influence each other? How do stars and planets move? For which pairs do Lagrange points have a defined meaning? What are the maximum speed and mission duration? Do communication delay or relativistic effects affect play? |
| World scale | What are the largest system separation, smallest contact feature, maximum closing speed and longest unattended coast? |
| Accuracy | Set separate tolerances for surface drift, contact penetration, docking speed, orbital phase, encounter distance and event time. Specify the reference case and duration for each tolerance. |
| Warp and control | Which events interrupt warp automatically? How much warning does the player need? Can unattended scripts execute burns? Which actions require confirmation? |
| Persistence | Can a structure move, break or change the terrain? Which debris remains hazardous? What happens to a script if its control part is destroyed? |
| Capacity and cost | Set target counts for parts, active contacts, persistent vessels, debris and simultaneous forecasts. Set limits for frame time, prediction latency, memory and save size on named hardware. |

Use the acceptance flights to compare candidate methods. Measure errors and cost on the same missions. Record any change in the first event, landing outcome or required maneuver even if the average position error is small.
