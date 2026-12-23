# Flight simulation design

**Proposal for review.** The [requirements](flight-requirements.md) give the player goals. The [vehicle model](vehicle-physics.md) gives the equations for an assembly. This proposal connects that model to the clock, gravity, encounters and flight plan. The [demo](../README.md#simulation) implements only part of the vehicle model.

Use one gravity field for all spacecraft. Give each vessel a trajectory that the map, the flight simulation and the event search can read. Keep two questions separate.

- **Where will the vessel be at a given time?** A parked vessel has a direct solution.
- **How far can the clock advance?** Another vessel can cross that orbit. The answer depends on every possible interaction and scheduled action.

For example, a station can show **Parked** and **Debris approach in 12 min** at the same time. If the debris hits the station, calculate new trajectories from the impact.

## 1. First experiment — two coasting vessels and one alarm

Design a standalone Crust simulation. Give it a command line client that loads a mission, requests a forecast and advances the clock. Print the actual stop time, cause, vessel identifiers and relative state. Use the same public operations in the test suite. Keep the game, graphics, operating system adapters and script runtime outside this experiment.

**Question.** Can the simulation predict and stop at the first approach when both vessels have permanent parking orbits and the complete encounter fits between two observations?

### Public operations

The simulation owns the committed state and clock. The client supplies an initial mission and absolute times. A request to advance by one hour can finish early.

| Operation | Result | Effect on the mission |
| --- | --- | --- |
| Sample a trajectory at a time | Position and velocity in a specified frame, within the validity of the trajectory | None |
| Forecast to a time | First event with a time interval, or clearance to the requested time. If the search is incomplete, report the last clear time and cause. | None |
| Advance to a time | Time reached, states at that time and the reason for stopping | Commit only the checked interval. Deliver each event once. |

Use an epoch and a duration as separate types. Express the initial state of each vessel in meters and meters per second relative to the same body. Start with one prescribed center and two circular orbits. Keep the original orbit epochs when the client samples a path or advances the clock. Give the alarm a stable identifier and trigger it once on entry.

### Reference mission

Set the gravitational parameter to 10¹² m³/s². Set the hazard radius to 500,000 m and the outer limit of exact motion to 2,000,000 m. Use nonrotating axes. Both vessels have an orbital radius of 1,000,000 m. Set an alarm at a center separation of 10 m. End the trial at the alarm, before contact.

| Vessel | Initial position (m) | Initial velocity (m/s) |
| --- | --- | --- |
| A | (1,000,000, 0, 0) | (0, 1,000, 0) |
| B | (−1,000,000, 0, 0) | (0, 1,000, 0) |

The two vessels move in opposite directions around the body. The angular speed is 0.001 rad/s. Use this independent solution in the tests only.

```text
separation(t) = 2,000,000 |cos(0.001 t)| m
entry         = 1,000 acos(10 / 2,000,000) s
exit          = 1,000 π s − entry
```

At 1,570 s the separation is 1,592.65 m. At 1,571 s it is 407.35 m. A search that checks only these endpoints misses the entire 10 ms encounter. The forecast must find entry at approximately 1,570.791326795 s. Exit at approximately 1,570.801326795 s assumes uninterrupted motion.

### Tests required before a second experiment

| Test | Pass condition |
| --- | --- |
| First entry | Request 2,000 s from time zero. The forecast interval contains the reference entry and is at most 1 µs wide. Advance stops within 1 µs of entry. The separation error is at most 2 mm. |
| No approach | Reverse B's velocity. Both vessels stay on opposite sides. Advance reaches 2,000 s without an alarm. |
| Observation order | Sample future and past times in different orders. Repeat the forecast. The committed state, clock and pending alarm stay unchanged. |
| Time warp | Compare one request, one-second requests and irregular requests. Include a request that ends just before entry. Require the same first alarm and the same state within the trial limits. |
| Event ownership | Continue after the alarm to 2,000 s. No second delivery occurs. Add an earlier alarm on a separate run. The earlier alarm must stop the clock first. |
| Reference frame | Translate the system by a large constant offset and give the center a constant velocity. Use the same relative initial data. Require the same separation, relative velocity and alarm time. |

Record the number of trajectory evaluations, intervals examined and bytes allocated. Compare the search with the two endpoint checks above. Reject any design that needs display updates to detect the encounter. These limits apply to this experiment only.

## 2. State and ownership

| Owner | Data | Operations |
| --- | --- | --- |
| World definition | Body paths, rotation, gravity constants, surface data and model version | Give the state of a body at a specified time. Give bounds over an interval for event searches. |
| Mission clock | Committed time, pending commands, alarms and event order | Select the next time that all missions can reach. Commit events once. |
| Vessel | Stable identifiers, attachment graph, bodies, resources, damage, scripts and accepted commands | Change state at a physical event or an accepted command. Keep each fragment after a split. |
| Trajectory | Reference frame, starting state and time, valid interval, position and velocity as functions of time | Supply motion to flight, the map and event searches. Keep attitude and internal motion on the same clock. |
| Forecast | State and plan revisions, assumed commands, path segments, event intervals and last checked time | Calculate a proposed flight without changing the mission. Discard results if an input changes. |

Keep these responsibilities in Crust. Put equations and interval queries in the simulation layer. The simulation owns the clock, the order of events and the application of accepted commands. The client supplies command requests and reads completed results. Keep task scheduling separate from the equations.

### Time and coordinates

Use integer time units. Choose units that can represent the 60 Hz script schedule exactly. The script period places no limit on the duration of a coast or the size of an integration step. Specify the fractional resolution with the event tolerances. Represent a planned cutoff between ticks directly. Keep each vessel's launch time and script tick origin separate from world time.

Use a hierarchy of reference frames. Store the position and velocity relative to a named origin, with axes and epoch. Form differences at the nearest common frame before conversion to local `f64` coordinates. For docking, keep both ports in the same local frame. Subtract the camera origin before conversion to `f32`. Test orbit lines as well as meshes.

Require bounded work for a celestial position query at any supported date. Bound the depth and work of the path evaluation when the world loads. A query cannot step through earlier dates. The choice of path is open. The proposed gravity calculation also uses the prescribed velocity and acceleration. An interval search can require many queries.

## 3. Gravity and parking

### Trial with a planet and a moon

For the first transfer test, use two prescribed circular paths about a common center. Use the mass ratio and separation of the orbital study in section 9 for comparison. Keep the demo planet as a separate regression case. Select the final system dimensions after the flight tests.

Use the positive potential convention. Acceleration is the gradient of the potential. Outside two disjoint regions, add the two ordinary point mass potentials. Inside the region of body B, let `d = x − B(t)`. Let `U` be the potential from the companion. Subtract this correction in the inner region.

```text
C(d,t) = U(B+d,t) − U(B,t) − B''(t) · d
x''    = B''(t) − μ d / |d|³ + applied acceleration
```

This cancels the external tide. The center of a coasting vessel follows an exact conic relative to B in nonrotating axes. Use the prescribed acceleration of B even if the external gravity at B differs. Apply gravity at the center of mass. Distribute it by mass for structural loads. The trial omits gravity gradient torque.

In the transition, use the inverse radius profile in sections 1 and 2 of `potential-proof.md` in the orbital study. Evaluate the correction at the modified radius and multiply it by the radial weight. Differentiate the complete product. Include both radial derivatives. Limit numerical steps at both ends of the transition. A crossing changes which calculations are valid. The force stays continuous during thrust, coast and warp.

Keep the five equilibrium points of the trial pair outside the corrections. Show the effective potential, the points and the ship's motion in the rotating frame. Test departure near L1 and both oscillations near L4 and L5. A station near L1 can require fuel to hold position. Offer Lagrange points only for pairs whose actual field supports those solutions.

**Cost of this choice.** The study used a separation of 12,000 km and a planet to moon mass ratio of 50 to 1. The inner and outer radii from the centers were 1,560 and 3,480 km for the planet and 630 and 1,620 km for the moon. All eight tested departures qualified for parking. One Newtonian impact became a pass with 3,696 m of clearance. The change comes from the force law. Decide whether this difference is acceptable before selecting world data. Test inclined paths separately from the planar results.

### Admission to a parking orbit

Use the actual relative position and velocity at cutoff. Let R include the maximum terrain height, structures, atmosphere and clearance for the vessel in every orientation. Let A be the inner limit of the transition. Guarantee that these bounds apply at all phases of the body paths. Set `r = |d|` and let v be the relative velocity in nonrotating axes.

```text
E    = |v|² / 2 − μ / r
H²   = |d × v|²
P(s) = 2 E s² + 2 μ s − H²
```

Require zero additional acceleration, fixed mass distribution, `E < 0`, `R < r < A`, `P(R) < 0` and `P(A) < 0`. Use bounds that include roundoff. At an accessible radius, the energy equation gives `P(s) = s² (ds/dt)²`. Thus the orbit cannot reach either limit. If a sign is uncertain or a limit is tangent, calculate the next event and show **Clear until** only for the checked interval.

Keep the original epoch, relative state and full phase data through warp, saves and changes of focus. Calculate the phase from elapsed time without a loop over revolutions. Solve Kepler’s equation with a bounded number of iterations. Test for constant query cost as the date increases. Select arithmetic precision for the supported date range. Compare phase with a higher precision reference. Permanent radial clearance gives no limit on accumulated phase error from a rounded period.

Recheck the orbit after a burn, impulse, split, mass transfer or change in the hazard bounds. Do not fit the ship to a nearby ellipse. A new structure can invalidate clearance without changing the orbit. A pure torque can change contact geometry without changing the center trajectory.

### Other systems

Test a second scale only after the pair works. One candidate gives a planet and its moons a finite range of influence. Outside all such regions the star gives an exact conic. Search the entire path for entry into each moving region. This choice changes transfer windows and removes the usual stellar L4 and L5 dynamics. Reject it for a star and planet that must support those points unless a separate test recovers them.

Keep the choice of gravity between stars open. Test a boundary crossing in both directions, a short burn after arrival and a local rendezvous. A change of coordinate origin must preserve relative motion. Exclude relativity and communication delays for this trial.

## 4. Motion between events

Select the calculation for each quantity independently. All calculations must describe the same state at the same time.

| Condition | Calculation | End of validity |
| --- | --- | --- |
| Gravity alone in an exact region | Evaluate a conic from its initial state. For a partial arc, locate the first radial boundary. | Boundary, additional force or change of mass distribution |
| Gravity in a transfer region | Test adaptive Runge–Kutta integration with a continuous polynomial for each step. Derive velocity from the position curve. | End of the checked segment or change of inputs |
| Thrust, aerodynamic loads or contact | Advance the assembly at 60 Hz. Split at ignition, cutoff, depletion, contact and failure. | Next change of force, support or topology |
| Stable support | Store the pose relative to the supporting surface. Include the surface velocity on release. | Change of support, force or incoming contact |

Integrate attitude and internal motion through each interval that needs them. Use a constant orientation only for a body at rest in the relevant axes. Test direct rotation for a free body spinning about a principal axis. For general rotation, advance angular momentum and attitude with an error limit. Reduce warp when a required calculation falls behind. Apply the same rule to a long burn until a larger step passes the finite burn tests.

Choose integration steps from physical state, tolerances and command times. The end of a display frame can fall inside a step. Keep the segment and sample it there. A real command at that time cuts the segment. Save the original segment or enough data to reproduce it. This prevents a different frame rate or reload from changing all later steps.

## 5. Find the first event

1. Set a proposed end time. Include the next callback, command, resource limit and alarm. For a requested warning, use the warning time.
2. Bound the motion of each object through the interval. Include the full extent of rotating and deployed parts. Reject disjoint orbit shells and disjoint swept bounds. Include all retained debris, regardless of focus.
3. For each remaining pair, bound relative motion over time. Subdivide uncertain intervals in time order. Test interior minima as well as endpoints. A tangent surface touch counts as contact. For an encounter, record the time, closest distance, position and relative velocity.
4. Before a possible close approach, put the bodies in one local frame. Test the swept part shapes against each other and the physical surface. A bounding sphere can request a closer check. Only contact with the actual shape can apply an impulse.
5. Keep the last clear time for each search. If two event intervals overlap, refine them before selecting the first event. Resolve simultaneous contacts together. If the search cannot decide, stop at the last clear time and identify the objects. Report a numerical failure if refinement cannot make progress.
6. Advance all missions only to the earliest required action or end of checked coverage. Process that boundary once. Invalidate affected paths and pair searches. Continue up to the requested time if the remaining interval is clear.

For a polynomial path and a sphere, bound squared distance minus radius squared on the whole interval. Use outward rounding for exclusion. Include the error of the motion bounds. Check clearance against the segment the game will actually follow. Compare the segment with an independent finer integration in development. A small integration error estimate alone cannot exclude a contact.

For repeated approaches on two fixed ellipses, test a faster search only if pair checks limit warp. Bound the relative phases that permit close approach in one revolution. Skip cycles only if their phase intervals exclude every such window. Recompute the windows when either orbit changes. The study found a first 1 m approach after 572,850 periods for one inclined pair.

### Events at one time

Use this order for the trial. Complete fuel use and resolve incoming impacts on the assembly that reached the event. Apply damage and failures. Deliver the resulting events at the next scheduled script boundary. Evaluate commands against surviving parts. Apply accepted releases together, then steering and throttle. Check the new contacts at the same time before further motion.

Keep the [controller order and conflict rules](flight-controllers.md#timing-and-pilot-control). A split inside a tick adds no callback. A pending action that loses its target must report the cause. Track which contacts, alarms and commands have already fired. Keep stable identifiers and the event order through a save.

## 6. Vehicle and surface interaction

Keep one rigid body per connected set of fixed parts. Use the actual part shapes from the [catalog](parts.md) with their assembled dimensions. Attach a stable part identifier to every collision shape. Use the [load and impulse equations](vehicle-physics.md#5-contacts-separation-and-docking) for every assembly, including debris.

- **Terrain.** Keep collision surfaces in body coordinates. Use fixed physical geometry for slopes, overhangs, runway seams and structures. Share surface queries with the altimeter and landing prediction. A change of display detail cannot change a contact.
- **Support.** Solve simultaneous contact normals and friction for each connected group. Use the velocity of each point relative to its support. Include suspension travel, damping and stops. Give each wheel a spin rate, steering angle and brake torque. Test rolling, slip and loss of support. A first touch can lead to a bounce.
- **Release.** Preserve point velocities and apply the separation impulses. Update collision pairs immediately. A separating contact produces no impact impulse. Test a booster that turns back and strikes the core in the same tick.
- **Damage.** Sum the impulses and moments of all shapes on the struck part. Check impulse limits at impact and force limits under sustained load. Rebuild the graph after a failure. Continue each fragment from its own pose and velocity. Apply the same rules to a structure if destruction is enabled.
- **Air and water.** Use the velocity of each exposed surface relative to the local medium. Update exposure after deployment and breakup. Test entry, drag and chute loads. If water is enabled, include displacement, flooding and contact with the bottom.

For flexibility, measure deflection at engines, mounts and sensors first. Test the static stiffness model and then the vibration modes in section 7 of the vehicle design. Include deformation in forces, contact geometry and release velocities. Select the level of detail from measured changes to control, damage and cost.

## 7. Plans, persistence and work distribution

Build a proposed plan from a read-only mission state. Give each burn a start time, direction frame, steering rule, throttle profile and end condition. Check turning time, staging, mass flow and fuel. Identify the first infeasible burn. Mark dependent maneuvers as uncertain. Keep a proposed command separate from an accepted command.

Use the same finite burn and gravity calculations for prediction and execution. Mark the end of the computed path on the map. Show the next pass first. A preview can extend beyond the time checked for all other vessels. A preview cannot authorize warp. Reject a stale plan before acceptance. On a change, keep the unaffected prefix and calculate the rest from the actual state. Preserve manual edits. Show the cost of a correction before applying it.

Keep three distinct outputs for the player.

| Display | Meaning |
| --- | --- |
| Parked around the moon | The unforced orbit passes the permanent clearance test. |
| Clear until 14:32 | All required searches have checked the indicated interval for this flight. |
| Warp limited by probe B | Show the pending event, callback or incomplete calculation on that probe. |

Save the world version, clock, initial orbit data, physical state, topology, scripts, alarms, pending commands and plan revisions together. A controller needs its private data and callback schedule. Check definitions and version compatibility before replacing the live state. Discard derived predictions on load and check coverage again. Test a save just after an alarm and during a burn.

Use independent Crust tasks for forecasts, pair searches, separate contact groups and separate scripts. Give each task a read-only input and its own output. Keep inputs alive until completion. Commit results in time and identifier order. A contact group owns all interacting bodies during the solve. Avoid a copy of the complete world for each body. Batch small queries and measure the cost of each wait with the [scheduling tests](task-scheduling.md).

## 8. Test the simulation before integration

Use these trial limits to compare designs. The maximum warp, prediction horizon, final tolerances and mix of active vessels remain open.

1. **Time and events.** Run the reference mission in section 1. Add exact boundary times, a tangent approach and a search that cannot establish clearance. Check that the clock stops before an unresolved interval.
2. **Parking and time.** Query 1, 100,000 and 100 million periods plus 0.37 period from one cutoff. Compare with a higher precision solution from identical inputs. Try 1 m as the phase position error limit. Count operations and measure time per query. Repeat after a save, a focus change and intermediate queries. Test equality and adjacent states at both radial limits. Reject any false parking verdict.
3. **Powered flight.** Apply a pure torque in vacuum. Require identical center motion and a change of attitude. Compare a finite burn in zero gravity with the rocket equation. Split the burn at fuel depletion between command times. Verify continuity at cutoff and start a new coast from the measured state.
4. **Lunar flight.** Edit the departure burn, preview a pass or impact, brake into orbit and meet a station. Repeat with an inclined approach. Compare against finer integration. Try 1 m and 1 ms at entry and closest approach. Require the same first event. Test one tick early and late. Include a tangent pass and two crossings inside a single step.
5. **Contact and breakup.** Run the release, impact and docking tests in the vehicle model. Check momentum, mount loads, the identity of the struck part and the first motion of every fragment. Test a rolling wheel, sustained support and loss of support on a rotating surface.
6. **Shared clock.** Set an alarm on the station and put a second probe on an impact course. Repeat with a crossing debris track and an enabled script. Require the same event order at normal speed and warp, including after reload. Repeat the booster and landing flights in the requirements. Reject a missed contact or a repeated callback.
7. **Cost.** Measure a fleet of 512 parked craft, then replace 16 with transfers and 32 with debris on crossing paths. Also run a dense encounter. Record the part count, candidate pairs, completed searches, worker waits, memory, time to the first displayed path after an edit and actual warp. Compare one and two prepared events per vessel. Report the slowest group and the cause of each interruption.

Use the standalone client to compare errors and cost on the same missions. Record initial states, timed commands, expected events and tolerances before each experiment. A good result for a single position query cannot establish the cost of a fleet.

## 9. Evidence for the proposal

### Orbital study

These results come from the separate `orbital-analysis` repository at `342fcfe`. Use the test cases with their original force laws. The reported times and errors apply to those cases.

| Study files | Result and use |
| --- | --- |
| `potential.md`, `potential-proof.md`, `ephemeris.md` | Section 3 uses the two body corrections. The larger lunar region changes acceleration by at most 1.652% of lunar gravity in the reference pair. The moving center tests explain the acceleration term. |
| `mission.md`, `results/mission/report.txt` | A lunar braking cutoff one tick late gave a 10.89 km miss. Rounding to the nearest tick gave a 2.06 km miss. Use the actual cutoff to plan a correction. |
| `editor.md`, `results/editor/report.txt` | The editor and control agreed on 842 impacts and 8,629 exits. An extra 74 s burn with a delay of 10.791547932 s exposed a missed crossing. The path entered and left the moon between clear samples at about 18,644.669 and 18,646.890 s after cutoff. |
| `two-phase.md`, `system.md` | The pair search needs bounds on phase. The fleet test used 512 passive ships with a common orbit shape. It checked entry into planetary regions and omitted mutual collisions. |
| `steering.md` | Two force laws agreed on 29 coarse L4 commands. They selected different commands for 36.5% of the tested L5 target revolutions. The test used instantaneous impulses at one state. Check the actual finite burns separately. |

### Kitten Space Agency

The following developer reports describe particular builds. Use them to select tests. They give no bound on the cost or accuracy of this design.

- [Celestial coordinate frames](https://ahwoo.com/news/2448151/kitten-space-agency/celestial-coordinate-frames) separates surface, orbit and common axes. [Interstellar flight](https://ahwoo.com/news/9295747/kitten-space-agency/interstellar) describes camera errors at large distances and patched conics inside a system. The trial here needs both attractions near the five equilibrium points.
- The [physics and collision report](https://ahwoo.com/news/7350020/kitten-space-agency/kitten-space-agency-teaser-revealed) describes a local origin for terrain contact and docking. Test contact speeds during changes of origin.
- The [interstellar addendum](https://ahwoo.com/news/5910536/kitten-space-agency/ksa-goes-interstellar-addendum) describes larger integration steps and control updates triggered by pointing error. In Apsides, a scheduled script call always limits the next step.
- The [life support report](https://ahwoo.com/news/7617813/kitten-space-agency/life-support) describes direct calculation of linear consumption up to a warning or depletion. The 121-vessel measurement covers that subsystem.
- The [mission planner report](https://ahwoo.com/news/7212363/kitten-space-agency/the-mission-planner) describes finite burns, rejection of stale plans and new predictions after actual burns. It also distinguishes player edits from commands that the planner can replace.


## 10. Integration after the standalone tests

Connect the game to the public simulation operations after the standalone trials. Replay the same missions through the game. Compare event records and states with the command line results. Check the displayed trajectory, stop reason and active controls. Vary display rate, focus and worker count. Require the first playable flight to pass before replacing other game systems.

**Stock flight.** Repeat the control flight below. Require the same center position and velocity at equal times in both runs on the same build. Check that the attitude changes correctly. Compare the map with the actual position after one hour. Vary batch size and worker count. Execute the retrograde burn from `checkReplay`. Require the orbit to change at thrust and the entry to appear on the map. Stop here if the map or the vehicle uses a different path.

### Control flight from the demo

Use the preset ascent at game revision `063809e` with Crust `8fb5a3c`. Follow `checkReplay` through three calls to `simulate`. Request 3,600 ticks, then 3,900 ticks, then 108,000 ticks. Copy the world at tick 115,500. Press **T** in one run to enable attitude hold. Keep the engines off. Call `advanceBatch` with one tick per call in both runs. Compare the positions of the upper stage at the same tick.

| Time after the command | Distance between the two centers |
| ---: | ---: |
| 1 s | 0.045636 m |
| 300 s | 19.488576 m |
| 1,200 s | 7.369871 m |
| 3,600 s | 20.867860 m |

The default pool and one worker gave the same displayed distances. In `src/sim/step.crs`, `underControl` makes `freeArc` reject attitude hold. The center then advances by semi-implicit Euler. The control flight uses the Kepler solution in `src/sim/orbit.crs`. A pure torque changes the choice of translation solver. The map draws an ellipse from the current state in either case.

In a separate run, keep attitude hold off. Request one tick per call in one copy and 600 in the other. The latter took 11,431 batches to advance 86,400 s. The centers differed by 0.050 mm. Each batch starts a new calculation from the previous result. The small error in this test gives no bound on a long mission.
