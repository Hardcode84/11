<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight simulation design

**Proposal for review.** The [requirements](flight-requirements.md) give the player goals. The [vehicle model](vehicle-physics.md) gives the equations for an assembly. This proposal connects that model to the clock, gravity, encounters and flight plan. The [demo](development.md#simulation) implements only part of the vehicle model.

Use one gravity field for all spacecraft. Give each vessel a trajectory that the map, the flight simulation and the event search can read. Keep two questions separate.

- **Where will the vessel be at a given time?** A parked vessel has a direct solution.
- **How far can the clock advance?** Another vessel can cross that orbit. The answer depends on every possible interaction and scheduled action.

For example, a station can show **Parked** and **Debris approach in 12 min** at the same time. If the debris hits the station, calculate new trajectories from the impact.

## 1. First experiment — two coasting vessels and one alarm

Design a standalone Crust simulation. Give it a command line client that loads a mission, requests a forecast and advances the clock. Print the actual stop time, cause, vessel identifiers and relative state. Use the same public operations in the test suite. Keep the game, graphics, operating system adapters and script runtime outside this experiment.

**Question.** Can the simulation predict and stop at the first approach when both vessels have permanent parking orbits and the complete encounter fits between two observations?

### Standalone experiment

The [command line client](forecast.md) implements the two-vessel preview, the [adaptive coast test](#adaptive-coast-test) and the [solar system experiment](#solar-system-experiment). The first two modes can stop at an alarm. The transfer mode includes a finite burn.

Use `preparePair` to prepare both elliptic arcs in independent Crust tasks. Use `forecast` to open a cursor and `nextBatch` to read it. The cursor supports one pending time alarm. Use `sampleTrack` to read a state at an absolute time within a path. Copying a cursor gives an independent forecast. All times refer to the original mission epoch.

The clock has 3,000,000,000 units per second. A 60 Hz period has exactly 50,000,000 units. The unsigned 64-bit clock covers about 195 years. The last value indicates an arc with no scheduled end. A crossing time is rounded up to a clock unit. The reported interval gives the clock resolution. Floating point errors in the orbit and the event calculation can exceed that interval. Compare each test with an independent reference before using the results for flight.

For two circular paths of equal radius, write the relative position as `p cos(nt) + q sin(nt)`. Here p is the initial relative position and q is the initial relative velocity divided by the common angular speed n. The squared separation varies with twice the angular speed. Calculate its minimum, maximum and phase to find both crossings directly. At a single tangent touch, deliver entry and exit together.

For other elliptic pairs, bound the rate of change of distance, relative displacement and the change of the derivative of squared separation. Start each search interval at the end of the last checked interval. Limit it to the earlier end of the two paths. Keep a checked interval or a crossing beyond the request time in the cursor. Skip a clear interval. On a monotone interval, isolate a crossing by bisection. Subdivide other intervals in time order. After 256 completed intervals, return partial progress if work remains. If the clock cannot resolve a possible crossing, return an error. This client resumes partial searches immediately.

The reference command reports entry at 1,570.791326795 s and exit at 1,570.801326795 s. Both endpoints of the one-second control interval are clear. The direct search uses no intermediate trajectory samples. The counters exclude the samples for display. After preparation the cursor and the interval search use fixed storage and allocate no heap memory.

### Incremental forecast

Make the forecast the main interface. Open a cursor for a maneuver preview or for full flight. Give it an immutable mission state and a command plan. The cursor owns a predicted state, pending work and the events it has processed. The client calls `next(deadline)` repeatedly. The deadline is an absolute simulation time. A later call can extend it without a restart.

| Result | Guarantee | Client action |
| --- | --- | --- |
| `Events(time, changes)` | The earliest batch is complete. Each change gives the cause, participants, time bounds and state at the event. Include the resulting state if motion continues. | Read the batch. Continue, stop, or submit new commands for subsequent motion. |
| `Reached(deadline)` | All required searches through the deadline or the end of each path are complete. | Sample within each path's valid interval or request a later deadline. |
| `Pending(through, work)` | The forecast has checked the interval through the indicated time. A worker still has work to do. | Wait for that work or use the checked interval. Resume the same cursor. |
| `NeedsInput(time, cause)` | A decision at this time prevents further prediction. The batch at this time is still open. | Supply the decision or stop before the unresolved batch. |

Use `Result!` to report failures such as allocation failure or exhausted numerical precision. Report the affected objects and interval. A pending result requires work that can make progress.

Include events at the deadline. Deliver them before `Reached`. Check the initial conditions for the selected forecast once. Thereafter search the interval open at the last completed time and closed at the deadline. If a time bound straddles the deadline, refine it before reporting clearance. A call that yields while waiting preserves the pending batch.

Use the same cursor interface for a preview and for flight. A preview owns its changes and has no external effects. For flight, the simulation can commit a completed prefix from the cursor if the mission revision and accepted commands still match. Apply the computed state and publish its effects once. Retain the remaining valid predictions. A convenience operation to advance the clock consumes this stream. It stops at a selected event or the deadline.

**What constitutes an event?** A segment supplies the state of specified quantities at any time in its interval with bounded work per sample. When this guarantee ends, schedule the calculation that must start there. A change of physical regime, a control action or a split can end a segment. An alarm can occur inside a segment and leave the motion valid.

A sample reads position and velocity in a specified frame within the valid interval. It leaves the cursor unchanged.

Give the caller a choice of which events to receive. Include segment ends in a detailed trace. A mission client can request regime changes, commands and alarms and omit routine step completions. Always process the omitted steps. Keep the start of the orbit when an alarm or a sample leaves the motion unchanged. Constant time applies to a sample of a known segment. Construction, segment lookup and event search have separate costs.

Use an epoch and a duration as separate types. Express the initial state of each vessel in meters and meters per second relative to the same body. Start with one prescribed center and two circular orbits. Give the alarm a stable identifier and trigger it once on entry.

### Maneuver preview and full flight

Select the calculations when the cursor opens. An event filter only controls delivery. Both forecasts use the same gravity, finite burns, time units and encounter thresholds.

| Condition | Maneuver preview | Full flight |
| --- | --- | --- |
| Two vessels pass within the specified distance | Emit `EncounterBegin` and `EncounterEnd` at the inward and outward crossings. Keep both paths unchanged. | Check swept part geometry when contact is possible. Resolve impacts, damage and capture. |
| A vessel enters the atmosphere | Emit `AtmosphereEntry` and end its path. | Start atmospheric flight. |
| A vessel can reach terrain | Emit `TerrainProximity` and end its path. | Check the actual surface and resolve contact if it occurs. |
| The player accepts a plan | Transfer the accepted commands to full flight. | Calculate the effects from the live state. Only this cursor can commit motion or authorize warp. |

For a preview, calculate independent vessel paths in parallel. Search for encounters over the common interval of each pair. The search reads the paths and applies no impulse. Omit part collision tests, docking and breakup from these encounters. An edit to one burn requires a new search for pairs that use the changed path. Keep independent paths.

For terrain, use a conservative upper bound on the surface height under the swept path. Include the vessel extent and position error. Stop at the first possible overlap. Label the marker as proximity. An impact requires a detailed test. If the initial state already meets a stop condition, report it at the initial time.

End only the affected path. Keep its final state and cause available. Mark later nodes that depend on that state as unevaluated. If a path ends during an encounter, mark the encounter as incomplete. Emit `EncounterEnd` only for an observed outward crossing. Extending the deadline cannot restore a path that ended at a physical boundary.

### Example of consumption

Open a maneuver preview for the reference mission below. Request encounters at 10 m with a deadline of 2,000 s. The cursor delivers entry, exit and then `Reached(2000 s)`. In full flight, set an alarm at entry and pause for the pilot. The centers would coincide if the original motion continued. The pilot can command an avoidance burn. Full flight must check for contact before it can predict an exit.

### Reference mission

Use the [reference mission](../src/forecast/mission.crs) for the initial states, gravity and radial limits. Use nonrotating axes. Start the vessels at opposite ends of a diameter. Give them the same velocity perpendicular to the diameter. Set an alarm at a centre separation of 10 m. End the first full flight trial at the alarm, before contact.

The vessels follow the same circular orbit in opposite directions. For an independent check, let R be the orbital radius, μ the gravitational parameter and D the alarm distance. Use the first two crossings of D.

```text
angular speed n = sqrt(μ / R³)
separation(t)   = 2 R |cos(n t)|
entry           = acos(D / (2 R)) / n
exit            = π / n − entry
```

At 1,570 s the separation is 1,592.65 m. At 1,571 s it is 407.35 m. A search that checks only these endpoints misses the entire 10 ms encounter. The forecast must find entry at approximately 1,570.791326795 s. Exit at approximately 1,570.801326795 s assumes uninterrupted motion.

### Tests required before a second experiment

| Test | Pass condition |
| --- | --- |
| First entry | Request 2,000 s from time zero. The reported time interval for the alarm contains the reference entry and is at most 1 µs wide. Advance stops within 1 µs of entry. The separation error is at most 2 mm. |
| No approach | Reverse B's velocity. Both vessels stay on opposite sides. Advance reaches 2,000 s without an alarm. |
| Observation order | Sample future and past times in different orders. Repeat the forecast. The committed state, clock and pending alarm stay unchanged. |
| Time warp | Compare one request, one-second requests and irregular requests. Include a request that ends just before entry. Require the same first alarm and the same state within the trial limits. |
| Event ownership | Resume the preview after entry. Require one exit and no second entry through 2,000 s. Add an earlier alarm on a separate full flight run. The earlier alarm must stop the clock first. |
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

Use a hierarchy of reference frames. Store the position and velocity relative to a named origin, with axes and epoch. Form differences at the nearest common frame. Keep the frame offset separate from the local position through the last subtraction. See the [local frame experiment](reference-frames.md). For docking, keep both ports in the same local frame. Subtract the camera origin before conversion to `f32`. Test orbit lines as well as meshes. Use the [precision requirements](precision.md) for time, distances and local calculations.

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

**Cost of this choice.** The study used the [planet and moon model](../src/forecast/ephemeris.crs). All eight tested departures qualified for parking. One Newtonian impact became a pass with 3,696 m of clearance. The change comes from the force law. Decide whether this difference is acceptable before selecting world data. Test inclined paths separately from the planar results.

### Adaptive coast test

Use the [Lagrange point commands](forecast.md#coast-near-a-lagrange-point). The [ephemeris](../src/forecast/ephemeris.crs) takes the planet properties from the [body definition](../src/forecast/core/bodies.crs). It also defines the study moon. The two bodies follow prescribed circles. Check contact against both moving surfaces. Measure the outer limit of the system from the centre of mass.

Use `prepareLagrange` to specify a displacement from an equilibrium or `prepareCoast` to supply a state relative to the center of mass. For a single moon, set both offsets to zero to follow the exact solution. The point must stay outside both gravity corrections and inside the system on the full orbit. On an ellipse, its position in the rotating frame changes with the separation of the two bodies. Use its radial velocity when you apply an impulse. Near L1, a small error in the starting state can grow until the vessel leaves the region. The test with a 10 µm displacement checks that the solver integrates small departures.

Open a cursor with `coastForecast`. Call `nextCoast` with an absolute deadline. It returns an event, the requested time or partial progress after 64 accepted steps. Use `sampleCoast` to read the retained step through the reported time. Each new step replaces the previous one. The client can resume after an alarm. A surface or exit event ends the path.

The test uses DOP853 for the complete numerical coast, including passages through the inner regions. Each step lasts at most 600 s. The error estimate and the distance to each gravity transition can reduce the step. The solver uses the same step sequence for different observation times. A polynomial of degree seven gives the position inside the step. Its derivative gives the velocity.

Search the complete curve before the next step. Bound the second derivative of squared distance to each center. Discard clear intervals. Isolate a crossing on a monotone interval. Subdivide the remaining intervals in time order. Report an error if the clock cannot resolve a possible grazing event. The clock interval describes the root on the computed curve. Integration error can move the physical crossing outside that interval.

For an isolated circular pair, let μ be the mass of the moon divided by the total mass of the pair. Show the instability warning at L1, L2 and L3. At L4 and L5, show the warning if 27μ(1 − μ) ≥ 1. See the [linear stability test](https://www-users.cse.umn.edu/~rmoeckel/notes/Math8520Notes.Latest.pdf#page=58). Use this mass test only for circular orbits.

Run the [Vesper checks](../tests/forecast/vesper.crs). Start at each point of the Flint and Lyra pairs. Verify that the exact coast requires no force evaluations. Then move the vehicle 1 m along the rotating x axis. Set the initial velocity in that frame to zero. Set a drift alarm at 1 km. During 4,000,000 s, the alarm must occur at all points except L4 and L5 of Lyra and Loom.

| Pair | Time to the 1 km alarm at L4 | Time to the 1 km alarm at L5 |
| --- | ---: | ---: |
| Flint and Pip | 1,629,024 s | 1,634,284 s |
| Lyra and Loom | No alarm. Final distance 1.28 m. | No alarm. Final distance 0.77 m. |

**Control flights.** Start 1,200 m along the positive x axis from each point with zero rotating velocity. Run for 86,400 s. Compare with the orbital study at revision `342fcfe`, using `experiments/mission/flight.py`, the fine coast calculation and a 60 s step limit. Check the final position within 1 cm and velocity within 0.01 mm/s. L1 required 1,026 accepted steps and 16,416 force evaluations. L4 required 144 accepted steps and 2,304 evaluations.

The [regression tests](../tests/forecast/coast.crs) also include a vertical departure from L4. Its control uses a separate three-dimensional Runge–Kutta calculation with a 50 s step limit. For a shallow pass, start 4 m above the planet with an inward speed of 10 m/s and an inertial tangential speed of 3,500 m/s relative to the planet. The two-body hyperbola crosses the surface at 0.676504 and 0.978644 s. Both ends of the first numerical step are clear. Require the first crossing and repeat 1 m higher to check a clear pass.

#### Systems with more than one moon

Use [prescribed Kepler orbits](forecast.md#add-moons-to-the-forecast) in Jacobi coordinates. Orbit i gives the position of moon i relative to the center of mass of the interior bodies. Use the total gravitational parameter through i to calculate the mean motion. Split the displacement between the moon and the interior group in inverse proportion to their masses. Apply the same split to velocity and acceleration. Start with the outer orbit. The work per system query is proportional to the number of moons at any date.

For a semimajor axis `a`, eccentricity `e` and gravitational parameter `μ`, use the mean motion `n = √(μ/a³)`. At time `t`, solve `E − e sin E = phase + nt` modulo one revolution. Use `x = a(cos E − e)` and `y = a√(1 − e²) sin E` in the orbit plane. Use `dE/dt = n/(1 − e cos E)` for the velocity. Tilt both vectors about the x axis. These equations also give the path of a planetary system about the star. The [ephemeris](../src/forecast/ephemeris.crs) can sample any epoch directly.

Use `a(1 − e)` for the minimum separation and `a(1 + e)` for the maximum separation. Include the complete outer correction radius of each body in the bounds on the group. Reject an orbit if its correction can intersect these bounds. In the correction for body B, use the sum of all other potentials for `U`. Use the prescribed acceleration of B. This keeps the relative motion in the inner region independent of the other moons.

Use nonrotating axes for integration. Evaluate the body paths at each stage time. Add the bound on the acceleration of each moving center to the bound on the acceleration of the vessel. Apply this rule to surface contact and to drift from the moving reference point. For a selected moon, calculate L1 through L5 for the isolated pair of that moon and its interior group. Scale each reference position with the instantaneous separation. Include the radial speed of the reference in drift measurements. Integrate the actual motion with all moons present.

The [moon tests](../tests/forecast/moons.crs) add a second moon outside the first orbit. Start at the nominal L1 of the first moon. Compare the times to the drift limit for three initial phases of the outer moon. Incline the outer orbit. Check a transfer to the second moon and a polar orbit about it. Compare the time of first contact with the reference value from independent RK45 and DOP853 integrations. Check the script impulse in the inclined rotating axes.

#### Drift from an equilibrium

The [drift controller experiment](forecast.md#receive-a-drift-event) uses the three-dimensional distance from the selected point in rotating axes. The forecast searches each accepted step through the first physical boundary. It retains a crossing beyond the current deadline. An earlier alarm can interrupt the coast. If the alarm and crossing have the same clock time, the client receives one batch with both causes.

Read the event before applying an impulse. Keep the position, event time and pending alarm. Discard the remainder of the predicted step and calculate a new path from the corrected velocity. If the controller gives no command, keep the step. Check the return to the smaller radius and the next departure even if both occur in one step.

For the [drift tests](../tests/forecast/drift.crs), start 1,200 m along the positive x axis with zero rotating velocity. Use a limit of 2,000 m. The fine coast calculation in the orbital study gives first crossings at 7,699.973299 s for L1, 9,965.965547 s for L2 and 15,729.003354 s for L3. Require agreement within 10 µs. A separate test starts at L1 with 10 m/s along the positive z axis. Reverse the velocity at 10 m. The vessel returns inside 5 m and reaches 10 m on the opposite side approximately 2 s later.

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

### Single-vessel forecast API

Use [a custom world and flight plan](forecast.md#define-a-world-and-a-flight-plan) or the transfer experiment below. Both use the same cursor. The world owns the region data and the body catalogs. The plan owns the initial state and the list of commands. Keep both inputs unchanged while you use the cursor. A copy of the cursor can advance independently.

1. Call `emptyMap` and `addStar`. For each planet, call `newSystem` with a `centralBody`. Call `addMoon` in order of increasing semimajor axis. Pass the system and a `PlanetOrbit` to `addPlanet`. The map takes a copy. Use the returned index as the frame number. The range from orbit radius minus region radius to orbit radius plus region radius must clear all other ranges and the star.
2. Call `prepareFlight` with the map, epoch, frame number, SI state and mass. For a stellar state, this operation also finds the initial planetary region. Call `flightPlan` with the result. Add commands with `addBurn` and `addImpulse`. The initial mass for each burn includes all previous propellant consumption.
3. Call `startFlight`. Call `nextSolar` with read access to the map and plan, write access to the cursor and an absolute deadline. Repeat on `batchPending`. Read `changes` on `batchEvents`. Request the same deadline again until the result is `reached` or the path ends. Use `Result!` to check for errors.
4. Read `asSI(c.absoluteState)` for the stellar position and velocity. Use `asSI(c.relative)` for the state in the reported frame. The field `planet` identifies this frame. At exit, the reported frame is the departing system and `zone` is already zero for the next stellar interval. At contact, the origin is the body center. The field `mass` gives the vehicle mass in kg.

Surface contact ends the path. At a region crossing, keep the same stellar position and velocity. A burn that crosses the boundary keeps its original start time, mass and force direction in stellar axes. At the same epoch, end the old burn, apply impulses in input order and start the next burn. Report the causes in one batch. Discard predictions after a command. An observation keeps the current step or stellar search interval.

| Condition | Propagation |
| --- | --- |
| A burn is active | Integrate the current gravity field and thrust with DOP853. Check the full step for surfaces and region boundaries. |
| A local orbit passes the parking test | Sample the relative Kepler ellipse from its original epoch. Add the prescribed position and velocity of the central body. |
| A stellar ellipse clears the star and the radial ranges of all planetary regions | Sample the stellar ellipse directly from its original epoch. |
| Other stellar coasts | Use the universal anomaly and search for the first crossing of any region or the star. |
| Temporary coast inside an inner sphere | Solve for the first surface contact or exit on a body-relative conic. |
| Other local coasts | Use DOP853 with the moving body paths. Check the first entry into an inner sphere. |

Test parking at the initial state and after each command or change of region. Use the supplied spherical surface for the hazard radius. Require a negative value of `P` with a margin of 10⁻¹² times the sum of the absolute terms. For stellar parking, check the star and the closest radial limit of each region. If the current radius lies in a planetary range, use the stellar crossing search. The margin is a numerical guard for this experiment. It gives no bound on phase error over many revolutions.

The [elliptical orbit tests](../tests/forecast/elliptical.crs) check the position at both apsides and at an eccentric anomaly of 90 degrees. They check entry near periapsis during thrust and during a coast. They also check the acceleration of an inclined moon and the velocity of its nominal L1 point.

For an independent check of `checkOffAxisEntry`, use the circular retrograde motion of the ship. Calculate the angular speed from its radius and the stellar gravitational parameter. Use bisection to solve Kepler's equation for the planet. Find the first time at which the distance between the two centers decreases to the region radius. The time is 16,193.9927137275 s. Require agreement within 1 μs.

The [flight plan tests](../tests/forecast/plans.crs) use five planets with zero through four moons. Check a polar orbit about the fourth moon at 3 billion seconds. Require zero numerical force evaluations. Check a two-burn sequence against a separate integration with a maximum step of 1 s. Check both directions of a region crossing during a four-second burn. At these crossings the vessel stays within 4 km of the outer limit. The radial weight there rounds to zero. Use a stellar integration with thrust for the reference. Repeat with an observation one clock unit before the crossing.

#### Body boundaries

Read the spatial domain before each call to `nextSolar`. A zero value of `zone` identifies stellar space. For other values, use the system number and `coast.host` together. Host 0 is the planet. Hosts 1 through `moonCount` are moons. The next number identifies the space between the inner spheres and the system boundary.

At `bodyEntry` or `bodyExit`, read `eventBody` for the sphere number. The new domain applies to the next interval. Keep the system frame at both crossings. A craft under thrust and a coasting craft can occupy the same domain. A command can change the calculation method within one domain. Keep a separate interval for each method. Join consecutive partial results up to the next event or deadline.

For a local coast, use the initial body distance as the unit of length. Use the circular speed at that distance as the unit of speed. Let β be the initial radial speed. Set α to 2 minus the square of the initial speed. Let s be the target radius. For universal anomaly x, use the following variable q.

| Condition | q |
| --- | --- |
| α > 0 | tan(√α x / 2) / √α |
| α = 0 | x / 2 |
| α < 0 | tanh(√(−α) x / 2) / √(−α) |

Solve `(2 − α(1 + s)) q² + 2β q + 1 − s = 0`. Use the inward root for surface contact. Use the outward root for exit. A tangent at the surface counts as contact. A tangent at the outer limit of a local conic keeps the same domain. Select the first positive anomaly. Convert the result to time and round up to a clock unit. Keep this limit across observation requests. An impulse or ignition ends the arc.

The [local tests](../tests/forecast/domains.crs) compare intermediate and final states with the numerical coast. They include radial motion, both sides of escape speed, zero binding energy, tangency and ignition at exit. The separate `--state` and `--lagrange` tests retain numerical integration through the inner spheres.

### Solar system experiment

**Can the pilot change the cutoff by one flight tick and see a surface crossing change to a flyby?** Use the standalone forecast. Start with one vessel, one star and three planet and moon pairs from `system.md` in the orbital study. Give the client the world, the initial state, the burn and a deadline. The input must permit a flight with no specified destination. Print the body, time, direction and relative state at each crossing. Continue after a flyby until the next event or the deadline.

Use prescribed circular paths for this test. Store the bodies, their parent frames, the paths and the radii in world data. Use one absolute time for all bodies. At a change of origin, subtract the new origin's position and velocity in common nonrotating axes. Include its acceleration in the relative equations. Check that the inertial state stays continuous.

**Trial gravity.** Use the field in `system-proof.md`, section 1. Each pair has a region about its center of mass. Require disjoint regions for this experiment. Reject a world if the bounds on the paths cannot guarantee separation.

| Distance from the center of a pair | Motion during coast |
| --- | --- |
| From the centre to the start of the stellar transition | Use a direct conic inside each inner sphere. Integrate other local motion, including flight near L1 through L5. |
| From the start of the transition to the region boundary | Integrate the gradient of the full transition potential. Include the derivative of the radial weight and the stellar tide correction. |
| Outside all regions | Follow a stellar conic. Search for entry into every region that the ship can reach. |

Use the same field for prediction, thrust and warp. For the nominal flight, the stellar conic covers 90.56% of the time from ignition to destination exit. This percentage measures flight time. Measure CPU time separately.

**Cost of the trial gravity.** Start from the same home exit state. With point gravity from all seven bodies, the closest distance to the destination center through day 41.256 is 147,482 km. With the trial gravity, the ship enters the destination region on day 27.271. The trial also removes the isolated stellar L4 and L5 points. Reject this law if the game requires Newtonian transfer windows or those stellar points. Compare with numerical integration of the same trial field to measure solver error.

#### Stellar L1 and L2

The game and the `--system` forecast use the [catalogue](../planets). For each planet, include all its moons in the mass and use the centre of mass of the group. Calculate the [two collinear roots](../src/forecast/stellar_pair.crs) with the mass fraction `f = μgroup / (μstar + μgroup)`. Subtract `1 − f` from each root to get the signed offset `k` from the group. Let `U` be the vector from the star to the group. The target position and velocity relative to the group are `k U` and `k U′`. Use the full velocity on an ellipse.

1. Find the minimum distance to L1 at periapsis and the maximum distance to L2 at apoapsis. Call these distances A and B. Let D be the outer limit of the local field.
2. Require `A > 1.5 D`. Keep the local field through D. End the inner transition at `0.8 A`. Start the outer transition at `1.1 B`. Use the larger of the configured radius and `1.35 B` for the region boundary.
3. Reserve half of each free radial gap for each neighbour. If one neighbour needs less space, let the other use the balance. Calculate all gaps before changing any region. Keep clearance from the stellar surface. If either check fails, keep the configured region and its single transition. Omit both stellar targets for that group.

In the interval between the transitions, let `g` be the stellar acceleration and `p` the vessel position relative to the group. Use the following relative acceleration.

```text
p″ = (1 − f) [g(U + p) − g(U) − μgroup p / |p|³]
```

The catalogue uses only the stellar mass for the orbit rate. The factor `1 − f` keeps the effective sum of the two gravitational parameters equal to `μstar`. Substitution of either root gives `p″ = k U″`. This relation also applies on inclined and eccentric orbits. Integrate the actual vessel state. A displacement can grow at either point.

Use a smooth radial weight w that decreases from 1 to 0 in each transition. Interpolate the radial monopole force directly. For the other terms, include the radial force from the derivative of w. Let T be the stellar potential after subtraction of its constant and linear terms at U. Let M be the local potential minus the group monopole potential. For `r = |p|` and `d = |U|`, use the following radial terms.

```text
Tmax  = μstar (r/d)² / (d − r)
inner = w′ [M + (1 − f) (Tmax − T)]
outer = −w′ f T
```

Tmax is the maximum of T at radius r. The radial correction from Tmax prevents an outward force peak on the line towards the star. Limit the step by the distance to both transitions. Outside the inner transition, a coast step can exceed 600 s if it stays clear of the inner transition. Limit this step to `0.02 / jerkRate` in simulation time units. Keep the 600 s limit during thrust.

Run the [stellar tests](../tests/forecast/stellar_pair.crs). Check both transitions at eight orbital phases. Integrate each vessel through one day or 0.4 orbital periods, whichever comes first. Require less than 1 mm of position error and less than 0.1 µm/s of velocity error. Repeat with a 1 m error. Require more than 10 m of drift after 0.4 orbital periods.

On Cinder one day exceeds a full orbit. Initial errors grow rapidly over this interval. In a separate one-day test, require less than 10 m of drift from a centred start and more than 1 km from a 1 mm radial displacement with the corresponding velocity change. The measured distances at L1 were 1.81 m and 28.27 km. At L2 they were 3.54 m and 25.24 km. Check the [chart and controller](../tests/game/lagrange.crs) against the same target.

L4 and L5 lie one orbital separation from the group. L3 is on the opposite side of the star. These locations are outside the group region. The stellar conic there has no restoring force towards a selected orbital longitude. A model for these points must also specify where a vessel leaves the stellar conic and how it returns to that conic.

#### Continuous flight from ignition

Use [the transfer command](forecast.md#fly-between-planets). The [study configuration](../tools/study.crs) defines the star, the planetary orbits and the orientation of each system. Each system uses the same moon catalogue. The outermost orbit sets the scale of the stellar transition.

Call `studyMap`, `studyStart` and `studyBurn` to set the example data. Use the single-vessel forecast API above. Start in a circular orbit about the first planet. Apply tangential thrust. End the last powered step at cutoff. At each region crossing, keep position and velocity continuous in stellar axes.

During stellar cruise, use a Kepler arc with a universal anomaly. Search for entry into each moving region and for contact with the star. During each interval, the vessel travels less than half its initial distance from the star. Keep each checked interval until the client reaches its end. An earlier deadline only changes the sample time. Return partial progress after 64 intervals. An entry starts local integration at the crossing time. An exit starts a new stellar arc. Surface contact ends the flight.

The [end-to-end tests](../tests/forecast/transfer.crs) use the five cutoffs below. Compare departure, entry and the last crossing with the orbital study. For the reference, use a 1 s maximum step and the fine tolerances during thrust. Use a step limit of 0.005 study time units during the destination encounter. Require agreement within 1 ms and a final relative position difference below 1 m. Repeat the request one clock unit before entry and at entry. Require identical event times and final positions.

Repeat the transfer with an inclined second moon. Compare the times of entry and surface contact with the independent numerical integration in the transfer test. Check the system and moon numbers.

#### First measurement in Crust

Run `make test-forecast`. The [five coast cases](../tests/forecast/solar.crs) start at home exit. The two paths are the vessel and the destination center about the star. The test stops at the inward crossing. The departure and arrival columns below come from `experiments/system/trip.py` at revision `342fcfe` of the orbital study. The coast column gives the measurements from the two-vessel preview. The continuous flight tests check the results in the last column.

| Cutoff relative to 84 s in 60 Hz ticks | Coast to entry (s) | Result at the second planet |
| ---: | ---: | --- |
| −2 | 2,267,115.850495 | Surface crossing |
| −1 | 2,263,047.161421 | Surface crossing |
| 0 | 2,259,146.096391 | 280.184 km clearance |
| +1 | 2,255,409.677327 | 2,152.285 km clearance |
| +2 | 2,251,835.748088 | 4,532.490 km clearance |

For each case, use the binary64 initial values as exact inputs. Solve Kepler’s equation for the change in eccentric anomaly on each path. Find the inward crossing of the destination region boundary and round the time up to a clock unit. Calculations with 45 and 85 decimal digits gave the same five reference times after rounding. Check the duration within 10 ns and the separation within 1 mm. In the initial experiment, a single request for 2,450,000 s used 114 to 118 trajectory samples per case.

**Stop condition for event order.** The duration check alone is insufficient. In the +2 case, set an alarm at clock unit 6,755,507,244,262,696 after home exit. The reference entry is at unit 6,755,507,244,262,693 after rounding. With the command line client at revision `bbe7bd1`, use the +2 states, `--stop` and `--alarm 2251835.748087565`. Request 2,450,000 s. The alarm comes first. Insert a request at 2251835.748087564 s. Entry comes first.

At this distance, roundoff in the two stellar positions can exceed the motion in one clock unit. At revision `a716123`, both request sequences gave entry at unit 6,755,507,244,262,690. This was three units early.

For an elliptic pair, refine the separation near a crossing with [two binary64 components per scalar](../src/forecast/precision.crs). Use the original positions, velocities, gravity parameter and integer clock time. Check the sign of the squared distance error on each side of the crossing. Report an error if the phase calculation fails to converge. The [five reference cases](../tests/forecast/solar.crs) now require the exact rounded clock unit. An alarm one unit before entry must be first. An alarm three units after entry must follow it.

Use the same [radial equation](../src/forecast/core/radial.crs) for the surfaces of the star, planets and moons and for the two radial limits in the pair test. For a normalized radius s, treat a discriminant with absolute value at most `8 × 10⁻¹⁵ (β² + |s − 1| (2 + |α| (1 + s)))` as a tangent. Contact with either limit ends a pair test track. A tangent at the outer edge of a local gravity domain keeps the current domain. At a stationary start on a system boundary, use the relative acceleration to select the side.

Keep the stellar conic epoch until a command or a change of domain. Use the speed in rotating axes to bound the change of distance for close co-orbits. The client gives the number of stellar search intervals separately from force evaluations. The [co-orbit test](../tests/forecast/regressions.crs) checks 90 days with 1 m clearance against the same flight around an isolated star.

#### Local coast cost

Use the five cutoff times above and the inclined flight. The control at revision `36f6a8f` integrates temporary local coasts. Count force evaluations through contact or the second system exit.

| Cutoff | Control | Direct local conic |
| --- | ---: | ---: |
| −2 ticks | 9,960 | 9,048 |
| −1 tick | 9,948 | 9,000 |
| 84 s | 17,972 | 16,584 |
| +1 tick | 13,400 | 12,968 |
| +2 ticks | 9,400 | 8,968 |
| 84.9 s with two moons | 15,392 | 14,468 |

With cutoff at 84 s, the vessel leaves the inner sphere at 776.874214 s. Both events give 72 force evaluations. The vessel enters the destination inner sphere at 2,421,347.189944 s. It leaves at 2,422,724.274779 s. Both events give 9,304 evaluations. The transition regions still require integration.

#### Fleet experiment

Run `make bench-forecast`. The [Crust experiment](../benchmarks/fleet/run.crs) uses the standalone forecast. It measures process CPU time. The tables in this section record the control at revision `cda9b38`. They give medians for seven runs on one logical CPU of a Threadripper PRO 7995WX. Discard one initial run. Use the same binary for each comparison. The measurements exclude fixture generation, rendering and game physics.

**Test condition.** Increase the number of craft at a fixed deadline. Compare the extra time for the encounter search with the time for independent flights. Check the same ratio when the deadline increases. If the ratio increases with fleet size, find which count increases faster than the number of flight intervals.

**Parked craft.** Give each craft one orbit through 600 s. Use a distance limit of 10 m. Distribute circular orbits across three planets and their moons. Give one pair per 256 craft opposite velocities on the same circle. For the dense case, use one planet. Vary the radius, eccentricity, phase and orbital plane. Include an inclined crossing at 305.123 s.

Sort by system, body and minimum radius. Stop each scan when the next minimum radius exceeds the current maximum plus the distance limit. For overlapping ranges, check the two directions of the line of intersection of the orbit planes. Keep pairs with nearly parallel planes. Use the two-vessel cursor for each remaining pair. Keep these cursors when the deadline increases to 6,000 s.

For the plane test, use unit normals. Let S be the length of their cross product. Let D be the distance limit. If two positions are within D, each position is within D of the other plane. For minimum orbital radius r, the sine of the angle to the nearest node is at most D/(r S). If either bound is at least 1/2, keep the pair. Otherwise both positions must be near the same node. The distance between each unit direction and that node is at most 2D/(r S). Use this allowance in the polar equation `radius × (1 + eccentricity_vector · direction) = semilatus_rectum`. Reject the pair only if both nodes fail the test. The experiment adds 1 µm for roundoff at these scales.

| Layout | Craft | Overlapping ranges | Pair searches | Events | Independent (µs) | Extra (µs) | Extension independent / extra (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Distributed | 512 | 2 | 2 | 4 | 978 | 184 | 386 / 184 |
| Distributed | 2,048 | 8 | 8 | 16 | 3,882 | 759 | 1,520 / 524 |
| Distributed | 8,192 | 32 | 32 | 64 | 15,515 | 3,182 | 6,047 / 1,734 |
| Dense | 128 | 7,527 | 3 | 2 | 206 | 273 | 106 / 97 |
| Dense | 256 | 30,087 | 19 | 2 | 412 | 969 | 206 / 256 |
| Dense | 512 | 121,363 | 112 | 2 | 826 | 3,766 | 415 / 1,242 |
| Dense | 1,024 | 485,807 | 435 | 2 | 1,649 | 14,642 | 825 / 4,580 |

At 512 craft, repeat the first 600 s for every pair in each domain. Check each pair with an event against both filters. Check the event count and the first and last times. Both controls agree. The distributed control took 23,824 µs for 21,592 pairs. The dense control took 117,712 µs for 130,816 pairs.

The distributed search adds 19 to 21 percent to the first forecast. The sort costs O(N log N) for N orbits. The scan also depends on the number of overlapping ranges. In the dense case, this count increases by a factor of four when N doubles. The plane test reduces the number of time searches. The test itself still runs once for each overlapping pair. Reject this index as a general solution for dense fleets.

**Mixed flight.** Use 464 parked craft, 32 pieces of debris on crossing orbits and 16 transfers. Change the initial inclination and cutoff for each transfer as specified in [the fixture](../benchmarks/fleet/mixed.crs). Use the actual events to delimit each stay in a domain. A pair must have a common time interval. A distance limit of 10 m permits an approach across a boundary. Include each temporary local interval in the surrounding region. Include each general planetary interval in the stellar search. The parked orbits in this test have more than 10 m of clearance from each boundary.

| Deadline (s) | Intervals | Permanent pairs | Other pairs in one domain | Pairs across boundaries | Flight and interval collection (µs) | Index only (µs) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 600 | 528 | 16 | 3,013 | 0 | 1,469 | 200 |
| 100,000 | 560 | 16 | 3,253 | 240 | 50,134 | 225 |
| 2,600,000 | 600 | 16 | 3,889 | 540 | 125,112 | 263 |

Count each pair of intervals once. Two craft can contribute several pairs. The two longer runs stop at candidate selection. They give no clearance guarantee.

For the first 600 s, retain each accepted thrust step and the subsequent local conic. Run the pair cursor for the debris. For each transfer pair, bound the distance from the relative path to its chord by `A h² / 8`. A bounds relative acceleration. The interval lasts h seconds. Divide an uncertain interval in half. Stop the test with an error if clearance remains uncertain at one clock unit. This test requires all transfers to clear the other craft. Each run must give 16 debris entries and 16 exits.

| Bounds | Interval pairs checked | State samples in pair searches | Extra CPU time (µs) |
| --- | ---: | ---: | ---: |
| Full domain and sum of acceleration limits | 6,197 | 35,102 | 11,620 |
| Radial range of each step and outbound arc | 1,845 | 17,598 | 8,253 |
| Radial range and relative gravity | 1,845 | 10,614 | 3,778 |

For two coasts about the same body, let r bound both radii from below. The difference in acceleration is at most `2 μ / r³` times separation. This follows by separating the radial and angular terms in the squared difference. Set `k = 2 μ h² / (8 r³)`. Let F be the larger endpoint separation. The maximum separation is at most F plus the chord error. For k below 1, the error is therefore at most `k F / (1 − k)`. Use the smaller of the two error bounds.

The best of these mixed searches still costs 2.6 times the independent flight calculation. To test a cheaper search, first measure how often several pairs request the same state on a retained step. For dense fleets, measure how many pairs a spatial index can reject before the plane test. Require the same controls before integration.

#### Fleet forecast API

Use `fleetForecast(count, start, meters)` to allocate a cursor for a fixed number of vessels. Transfer each plan to `joinFleet`. Use one map and one initial epoch. Keep the map unchanged. The returned vessel ID is the index in input order. See the [command line example](forecast.md#forecast-a-fleet).

Call `nextFleet` with the executor, map, cursor and absolute deadline. Repeat the call after each event or partial result. The deadline must be at or after the last published time. Discard the cursor after a search error.

| Result | Meaning |
| --- | --- |
| `batchEvents` | Read one record. Equal IDs identify a flight change. Different IDs identify an encounter. |
| `batchPending` | The search is complete through the reported time. Call again to continue. |
| `reached` | The cursor delivered all events through the deadline. A later request extends the forecast. |

Process records at a common time in order of first ID, second ID and event bits. Drain all records at that time before changing a plan. At the initial time, a pair on the threshold and moving apart gives entry and exit together. A surface contact ends only the affected path. An encounter has no effect on motion.

Each flight task keeps the conic or the accepted numerical step up to a change. The first search window covers at most 600 s. Double the window up to 76,800 s. Stop at the requested deadline if it is earlier. Store the intervals and pending events of one window per cursor.

Group the intervals by system and central body. Compare radial ranges and orbital planes for parked paths. Check the common time interval for each candidate. Include paths close to an edge in a separate search across domains. Use a common nonrotating frame for the relative state. Use the chord bound above for moving pairs. Divide uncertain intervals until the distance is monotone or the pair stays on one side of the threshold. Report an error if the clock cannot resolve a possible grazing encounter.

Pair tasks read the same intervals. Each task writes to a separate event list. Merge the lists in time order before publication. Sorting costs O(S log S) for S indexed intervals. The number of overlapping ranges can still grow as S² in a dense group. The cost of the time search also depends on the number of passes.

The [mixed fleet test](../benchmarks/fleet/stream.crs) checks one 90-day request against deadlines at 1,050 s and days 1, 7, 30 and 90. Compare the time, both IDs, event bits, frame and body of every record. The test also samples the two separate flights 1 ms before and after each transfer encounter boundary. The [boundary test](../tests/forecast/fleet.crs) uses four vessels, two gravity boundaries, a finite burn and an impulse. It checks each pair crossing with individual flight samples 1 µs before and after the event.

Run `make bench-forecast` and read the `complete` rows. The table gives one single-worker run with 512 vessels. The CPU time includes trajectory propagation, pair searches and delivery of all events. It excludes the separate checks of the results. An encounter usually gives two records.

| Days | Single-vessel records | Pair records | Pair records with transfer vessels | CPU time (ms) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 48 | 806 | 70 | 110 |
| 30 | 104 | 21,858 | 70 | 722 |
| 90 | 104 | 65,410 | 70 | 1,799 |

#### Maneuver planning over days and months

Run `make bench-planning`. Use one day of 86,400 s. Extend each forecast to days 1, 7, 30 and 90. Compare the time and type of each event with one request to day 90. Use the same CPU and measurement procedure as in the fleet experiment. The [planning experiment](../benchmarks/fleet/planning.crs) used one worker for the measurements below.

**One planned flight.** Use the 84 s burn. At 150,000 s, add 1 m/s along the stellar z axis. Check that the direct and extended forecasts give identical final positions, velocities and force evaluation counts at each deadline.

| Day | Events so far | Force evaluations added | From start (µs) | From preceding deadline (µs) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 3 | 4,904 | 2,908 | 2,882 |
| 7 | 5 | 288 | 3,086 | 204 |
| 30 | 9 | 9,152 | 8,765 | 5,631 |
| 90 | 9 | 0 | 8,705 | 18 |

The destination flyby ends before day 30. The remaining 60 days require stellar boundary checks. They require no numerical integration. These times apply to an unchanged plan. An edit invalidates the path after the changed command.

**One selected target.** Start two craft in circular orbits in the same plane and direction. Make the second radius 5 m larger than the first. Set the initial phase difference for conjunction on day 60. Require entry and exit at 10 m. The [test](../tests/forecast/horizon.crs) checks both times against circular motion within 1 ms. It also checks an alarm at entry.

The search at revision `cda9b38` used 354,268 state samples. The initial request interval changed the time of entry by 11 clock units. The revised search used 254 samples and 41 µs through day 90. It used two samples through day 30. Both request sequences gave the same entry and exit times.

Use a rotating frame to bound the rate of change of distance. For each orbit, let a be the semimajor axis, e the eccentricity and n the mean motion. Set the angular velocity vector to n times the unit normal. In this frame the residual speed is at most `2 a n e / (1 − e)`. To obtain this bound, write the position in the orbital plane as `a (cos E − e, √(1 − e²) sin E)`. Use `dE/dt = n / (1 − e cos E)`. The change in angular speed contributes at most `a n e / (1 − e)`. The offset and shape contribute at most `a n (e + 1 − √(1 − e²))`. The latter term is also at most `a n e / (1 − e)`.

Use a common frame for the pair. Add the two residual speed limits. Add the magnitude of the difference in angular velocity vectors times the smaller maximum radius. This permits a long step when the craft have almost the same motion. Keep the inertial acceleration bound and the monotonicity test for other encounters.

**Complete lists of encounters.** Use the same two fleets of 512 parked craft. Build the index once. Retain the pair cursors. The table gives cumulative CPU time for all four requests up to each deadline. The search columns include index construction. The comparison with a separate 90-day request runs outside the timing interval.

| Day | Distributed events | Flight / search (µs) | Dense events | Flight / search (µs) |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 254 | 1,011 / 2,714 | 96 | 985 / 11,326 |
| 7 | 1,760 | 1,404 / 17,937 | 668 | 1,413 / 50,366 |
| 30 | 7,538 | 1,805 / 76,345 | 2,858 | 1,849 / 196,300 |
| 90 | 22,610 | 2,200 / 228,920 | 8,574 | 2,269 / 576,668 |

**First encounter of the active craft.** Use the stored orbit data and start new pair searches for craft 0. The first encounter occurs near 305 s. Reduce the deadline of all remaining searches when a candidate gives an earlier time. In the dense fleet, three pairs pass the filters. Processing one pair to completion before the next takes 28,146 samples and 5,241 µs. Calling `nextBatch` once per pair in each round takes 1,078 samples and 225 µs. The distributed case has one candidate and uses 54 samples in both runs. These results depend on the time of the first encounter.

For a maneuver preview, calculate the active flight and the requested target encounters first. Keep a cursor for each candidate. Extend the list when the pilot requests later passes. A complete list of all fleet crossings can cost much more than the displayed path. Only a complete search for the required interactions can authorize warp.

#### Sequence of tests

1. Start at home exit. Check all moving regions, the star, alarms and commands. Exclude a region only if radial bounds or bounds on the swept path prove clearance. Check for a tangent and for two crossings between clear endpoints. Keep the home region eligible for reentry. Ignore the outward crossing already processed. Change the order of the body records and the number of workers. Require the same first event.
2. At entry, propagate a point mass through the encounter. Search the full interval of each accepted integration step. End the affected path at the first atmosphere or surface limit. For the study, use spherical surfaces without atmospheres. At outward exit, start a new stellar conic from the actual state. Test an unbound exit and a near-parabolic path. Use the single-vessel cursor for unbound motion. The two-ellipse preview requires bound states.
3. Use the [departure orbit and burn](../tools/study.crs) for the home planet. Repeat the five cutoffs. Require the five results above. Compare each final crossing with a finer numerical control for the same field. Use trial limits of 1 m and 1 ms. Repeat with an inclined trajectory and a correction during cruise. Check that changing the correction preserves the path before the command.
4. After the single flight passes, run independent vessel forecasts in Crust tasks. Search for close approaches over the common intervals of completed paths. Report entry and exit without applying impulses. Compare one worker with the default pool. Measure force evaluations, trajectory samples, CPU time and peak storage for 512 vessels. Use different orbit shapes. The shared shape in the study permits a special search.

### Flight between stars

Keep the choice of gravity between stars open. Test a boundary crossing in both directions, a short burn after arrival and a local rendezvous. A change of coordinate origin must preserve relative motion. Exclude relativity and communication delays for this trial.

## 4. Motion between events

Select the calculation for each quantity and each interacting group. A ship can use a direct orbit for translation, numerical steps for attitude and an exact time for fuel depletion. Use one epoch for every input to a coupled calculation. For a landed vessel at rest, keep its pose relative to its support. Include the surface velocity at release. For a free body spinning about a principal axis, test direct rotation. For general rotation, integrate angular momentum and attitude with an error limit.

| Method | Use when | Work to prepare the next segment |
| --- | --- | --- |
| Direct evaluation | An unforced conic, a prescribed body path or stable support has a direct solution. | Keep the reference state. Search for the first limit of validity, such as a moving hazard or a change of support. |
| Adaptive integration | Forces and controls are smooth over a bounded interval. Examples include a transfer and a steady low thrust burn. | Integrate the coupled quantities to an error target. Supply a polynomial of bounded degree for each accepted step. Check events over the entire step. |
| Full vehicle simulation | Air loads, fast control changes, structural motion or possible contact require detailed state. | Run physical ticks for the affected group. Split ticks at discontinuities. Use swept geometry and solve all contacts that can interact. |

### Continuous thrust

Start with a fixed thrust direction in inertial axes and constant mass flow. Integrate position, velocity and mass together in the active gravity field. Use the actual thrust and changing mass. Test adaptive Runge–Kutta integration with continuous output. Derive velocity from the continuous position curve. Check position, velocity, mass and pointing errors separately. Include attitude dynamics if the thrust direction depends on them.

Limit the step by the next possible change of command, tank depletion, engine limit, loss of pointing, atmosphere or encounter. Check for a crossing inside the step even when both endpoints are clear. A controller that reads state each tick must run each tick. A held command with a known end time allows longer steps.

A small thrust alone gives no accuracy guarantee. Start by increasing the step while retaining the same equations. Omit a physical effect only if its contribution stays within the assigned error budget and cannot change the first event. For example, an unbalanced engine can rotate the vehicle during a long burn. If the pointing error cannot be bounded, solve the rotation. A rough preview that lacks these bounds must stay separate from the results that can advance the clock.

### Enter and leave detailed motion in full flight

Use conservative bounds on relative motion and the extent of rotating parts to find the earliest possible interaction. Start the detailed search from a time that is still clear. Evaluate both states at that time in one local frame. Test the actual swept parts. Two passing craft can need detailed geometry while their centers continue on the original conics. Apply an impulse only at contact.

For atmospheric flight, start the force calculation at entry. For sustained contact, keep the full support and friction calculation until the bodies separate or qualify for stable support. Use 60 Hz as a trial rate. Subdivide for force changes and time of impact. Advance coupled bodies together. Process consecutive ticks in one task where dependencies permit. Expose a regime change at entry and exit. A client that requests each tick can also read the intermediate boundaries.

At a change of method, transfer the state at the boundary, including attitude, spin, resources and structural motion. If an error bound fails, discard the uncommitted interval and retry from its last valid state with finer steps or more complete equations. Return to a cheaper method only when its assumptions hold over the proposed interval. Include the accumulated error from earlier segments. If the required accuracy is unavailable, stop and report the interval.

Choose steps from physical state, tolerances and command times. Preserve a segment when a forecast deadline falls inside it. Sample the segment at the deadline. A real command at that time cuts the segment. Save the original segment or enough data to reproduce it. Display rate, worker availability and requested warp cannot select the physical equations. Reduce actual warp if detailed motion takes too long.

## 5. Produce events in time order

Give each trajectory, scheduled action and possible interaction a source of events. Include the search for new candidate pairs. Include command times, callbacks, resource limits and warning times. Each source supplies its earliest candidate with a time bound or a time through which it has excluded events. A task in progress retains its previous bound. An empty queue of completed results gives no assurance of clearance.

1. Prepare segments for independent vessels in parallel. Search each pair over the common interval of its two segments. In full flight include all retained debris, regardless of focus. Exclude disjoint orbit shells and disjoint swept bounds after allowing for the search distance.
2. Select the earliest candidate. Before releasing a batch at time t, require every relevant source to exclude an earlier event and account for any event at t. Refine overlapping time bounds. An overlap alone cannot establish simultaneity.
3. Resolve the batch in the order below. Process disjoint groups in parallel. Include new consequences at the same time until the batch is complete. Detect repeated processing without a state change and report the cause.
4. Publish one ordered batch. Preserve predictions for unaffected objects. When a path changes, invalidate its unused segments, searches involving that path and dependent results. Search for new pairs on the changed path. Reject late worker results that used superseded inputs.
5. Continue up to the deadline. If no event is ready, the earliest limit of checked coverage across all required sources bounds progress. Prioritize the work that limits progress. Bound the amount of speculative work and storage per forecast.

For example, a probe has a cutoff at 40 s. A pair search has cleared only the first 12 s. Keep the cutoff pending. If the search finds an impact at 15 s, resolve the impact first. Work for the probe can continue independently if the impact cannot affect it. If the probe was hit, recheck its engine and pending cutoff before use.

The cursor orders publication. Workers can prepare later segments and resolve independent events while a client reads an earlier batch. They can use speculative state only within the forecast. Preserve immutable inputs until all readers finish. Limit lookahead when the client is slow. Release consumed segments once no reader needs them. Keep pending events until delivery.

### Check the whole interval

For each remaining pair, bound relative motion over time. Subdivide uncertain intervals in time order. Test interior minima as well as endpoints. A tangent surface touch counts as contact. Record the time, position and relative velocity at entry. Find the closest distance separately when the path through closest approach is available. If the search cannot decide, stop at the last clear time and identify the objects.

For a polynomial path and a sphere, bound squared distance minus radius squared on the whole interval. Use outward rounding for exclusion. Include the error of the motion bounds. Check clearance against the segment the game will actually follow. Compare the segment with an independent finer integration in development. A small integration error estimate alone cannot exclude a contact.

For repeated approaches on two fixed ellipses, test a faster search only if pair checks limit warp. Bound the relative phases that permit close approach in one revolution. Skip cycles only if their phase intervals exclude every such window. Recompute the windows when either orbit changes. The study found a first 1 m approach after 572,850 periods for one inclined pair.

### Events at one time

Use this order for full flight. Complete fuel use and resolve incoming impacts on the assembly that reached the event. Apply damage and failures. Deliver the resulting events at the next scheduled script boundary. Evaluate commands against surviving parts. Apply accepted releases together, then steering and throttle. Check the new contacts at the same time before further motion.

Keep the [controller order and conflict rules](flight-controllers.md#timing-and-pilot-control). A split inside a tick adds no callback. A pending action that loses its target must report the cause. Track which contacts, alarms and commands have already fired. Keep stable identifiers and the event order through a save.

## 6. Vehicle and surface interaction

Keep one rigid body per connected set of fixed parts. Use the actual part shapes from the [catalog](parts.md) with their assembled dimensions. Attach a stable part identifier to every collision shape. Use the [load and impulse equations](vehicle-physics.md#5-contacts-separation-and-docking) for every assembly, including debris.

- **Terrain.** Keep collision surfaces in body coordinates. Use fixed physical geometry for slopes, overhangs, runway seams and structures. Share surface queries with the altimeter and landing prediction. A change of display detail cannot change a contact.
- **Support.** Solve simultaneous contact normals and friction for each connected group. Use the velocity of each point relative to its support. Include suspension travel, damping and stops. Give each wheel a spin rate, steering angle and brake torque. Test rolling, slip and loss of support. A first touch can lead to a bounce.
- **Release.** Preserve point velocities and apply the separation impulses. Update collision pairs immediately. A separating contact produces no impact impulse. Test a booster that turns back and strikes the core in the same tick.
- **Damage.** Sum the impulses and moments of all shapes on the struck part. Check impulse limits at impact and force limits under sustained load. Rebuild the graph after a failure. Continue each fragment from its own pose and velocity. Apply the same rules to a structure if destruction is enabled.
- **Air and water.** Use the velocity of each exposed surface relative to the local medium. Update exposure after deployment and breakup. Test entry, drag and chute loads. If water is enabled, include displacement, flooding and contact with the bottom.

The [elastic model](vehicle-physics.md#elastic-response-in-flight) uses static deflection and two bending modes per flexible body. The steering replay measures the response at the engine and the pod. Release tests check the transfer of motion to the separated parts.

## 7. Plans, persistence and work distribution

Build a proposed plan from a read-only mission state. Give each burn a start time, direction frame, steering rule, throttle profile and end condition. Check turning time, staging, mass flow and fuel. Identify the first infeasible burn. Mark dependent maneuvers as uncertain. Keep a proposed command separate from an accepted command.

Use the same finite burn and gravity calculations for prediction and execution. Mark the end of the computed path on the map. Show the next pass first. A preview can request a longer interval for a subset of the fleet. Only a forecast that covers every required interaction and uses the accepted commands can authorize warp. Reject a stale plan before acceptance. On a change, keep the unaffected prefix and calculate the rest from the actual state. Preserve manual edits. Show the cost of a correction before applying it.

Keep three distinct outputs for the player.

| Display | Meaning |
| --- | --- |
| Parked around the moon | The unforced orbit passes the permanent clearance test. |
| Clear until 14:32 | All required searches have checked the indicated interval for this flight. |
| Warp limited by probe B | Show the pending event, callback or incomplete calculation on that probe. |

Save the world version, clock, initial orbit data, physical state, topology, scripts, alarms, pending commands and plan revisions together. A controller needs its private data and callback schedule. Check definitions and version compatibility before replacing the live state. Discard derived predictions on load and check coverage again. Test a save just after an alarm and during a burn.

Use independent Crust tasks for forecasts, pair searches, separate contact groups and separate scripts. Give each task a read-only input and its own output. Keep inputs alive until completion. Commit complete batches in time order. Use identifiers to order independent records within a batch. A contact group owns all interacting bodies during the solve. Avoid a copy of the complete world for each body. Batch small queries and measure the cost of each wait with the [scheduling tests](task-scheduling.md).

## 8. Test the simulation before integration

Use these trial limits to compare designs. The maximum warp, prediction horizon, final tolerances and mix of active vessels remain open.

1. **Time and events.** Run the reference mission in section 1. Add exact boundary times, a tangent approach and a search that cannot establish clearance. Check that the clock stops before an unresolved interval.
2. **Parking and time.** Query 1, 100,000 and 100 million periods plus 0.37 period from one cutoff. Compare with a higher precision solution from identical inputs. Try 1 m as the phase position error limit. Count operations and measure time per query. Repeat after a save, a focus change and intermediate queries. Test equality and adjacent states at both radial limits. Reject any false parking verdict.
3. **Powered flight.** Apply a pure torque in vacuum. Require identical center motion and a change of attitude. Compare a finite burn in zero gravity with the rocket equation. Split the burn at fuel depletion between command times. Verify continuity at cutoff and start a new coast from the measured state.
4. **Lunar flight.** Edit the departure burn and preview a pass or terrain proximity. Use full flight to check for impact. On a clear path, brake into orbit and meet a station. Repeat with an inclined approach. Compare against finer integration. Try 1 m and 1 ms at entry and closest approach. Require the same first event for each forecast and its reference. Test one tick early and late. Include a tangent pass and two crossings inside a single step.
5. **Contact and breakup.** Run the release, impact and docking tests in the vehicle model. Check momentum, mount loads, the identity of the struck part and the first motion of every fragment. Test a rolling wheel, sustained support and loss of support on a rotating surface.
6. **Shared clock.** Set an alarm on the station and put a second probe on an impact course. Repeat with a crossing debris track and an enabled script. Require the same event order at normal speed and warp, including after reload. Repeat the booster and landing flights in the requirements. Reject a missed contact or a repeated callback.
7. **Cost.** Measure a fleet of 512 parked craft, then replace 16 with transfers and 32 with debris on crossing paths. Also run a dense encounter. Record the part count, candidate pairs, completed searches, worker waits, memory, time to the first displayed path after an edit and actual warp. Compare one and two prepared events per vessel. Report the slowest group and the cause of each interruption.

Use the standalone client to compare errors and cost on the same missions. Record initial states, timed commands, expected events and tolerances before each experiment. A good result for a single position query cannot establish the cost of a fleet.

### Forecast tests

Use the public cursor for all tests. Compare the sequence of completed events and the state at each event. Worker timing can change the number of pending results.

| Test | Required observation |
| --- | --- |
| Deadline and resume | Place an alarm exactly at the deadline. Deliver it once before completion. Repeat the deadline and then extend it. Compare with one long request. Check a deadline inside a numerical segment. |
| Parallel order | Complete the 40 s cutoff calculation before the 15 s impact search. Repeat with the probe involved and with a separate pair. Only a valid cutoff can appear. Repeat with one worker and several workers. |
| Same time | Combine fuel depletion, an impact and a release command at one epoch. Change task completion order. Require one batch with the same surviving parts and resource totals. |
| Event selection | Compare a detailed trace with a cursor that requests only alarms. Require equal state and equal alarm times. Check that the detailed trace includes every required tick. |
| Preview isolation | Verify that only full flight offers a commit operation. Abandon a preview after an alarm. The live mission stays unchanged. Edit a burn while a worker still uses the old plan. Discard its stale results. |
| Crossing paths | Give each reference vessel a solid sphere of radius 1 m. The preview reports both 10 m crossings and performs zero part contact tests. Full flight detects contact at 2 m, approximately 1,570.795326795 s after the start. |
| End of one path | End one path at atmospheric entry after encounter entry and before the expected exit. Set the first deadline at atmospheric entry. Repeat with an airless moon and a terrain bound. Require one terminal event, no false exit, no later samples on that path and a later burn on an independent vessel. Extend the deadline and check again. |
| Mixed motion | Run an atmospheric entry, a distant low thrust burn and a parked station together. Compare with separate runs until interaction. Count physical ticks per vessel. The station must retain its orbit epoch. |
| Close pass | Use two cases with overlapping swept bounds. The parts miss in one case and touch in the other. Check the original orbits after the miss and the first impulse after the hit. |

### Reference burn for adaptive integration

Start at rest in zero gravity. Use a mass of 1,000 kg, a fixed thrust of 10 N and an exhaust speed of 2,000 m/s. Consume 50 kg at 0.005 kg/s. At depletion after 10,000 s, use the following independent values along the thrust axis.

```text
v = 2000 ln(1000 / 950)                         ≈ 102.586589 m/s
x = 2000 (10000 − 950 / 0.005 ln(1000 / 950)) ≈ 508548.133 m
```

Compare adaptive integration with the analytic result and with full ticks. Use trial tolerances of 1 m and 1 mm/s. Require the same depletion event. Repeat with a steering command between ticks and a burn in gravity near a grazing encounter. Check the latter against finer integration. Reject the reduced calculation if it changes the first event. Measure force evaluations and elapsed time at equal accuracy before retaining the extra method.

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

### Active vehicle on the map

The live map uses the velocity at the current flight tick. During thrust it assumes immediate cutoff. Use metres, seconds and nonrotating axes. The drawing tasks read the same forecast until the end of the frame.

For a local coast, the [map adapter](../src/game/trajectory.crs) takes the gravity parameter and the two boundary radii from the catalogue. It uses the [conic solution](../src/forecast/core/conic.crs) and the [radial crossing test](../src/forecast/core/radial.crs) from the forecast. Draw one revolution for a closed orbit. Use 720 equal intervals of universal anomaly. Calculate the crossing independently of the line samples. Include a tangent contact with the atmosphere. Round the event time up to a forecast clock unit. Put **AIR** at the contact point. For a released stage, draw a dashed line and an amber dot at entry. Keep the stage marker in air until ground contact.

If the current coast or a planned burn takes the vehicle outside this region, start a [system route](../src/game/route.crs) at the flight snapshot. The route and each script query own their [forecast cursor and flight plan](../src/forecast/host/route.crs). They share the catalogue with the flight. Use [`nextSolar`](../src/forecast/transfer.crs) through each change of gravity region. End the calculation at the atmosphere or terrain limit. Omit collision checks with other vehicles.

Give the system trajectory [8 ms per map frame](map-forecast-timing.md). Start the timer before the map update. Check the clock after each group of eight forecast steps. If the time is up, keep the cursor and all available samples. Resume from that cursor on the next frame if the route is still valid. Use the mission clock for flight events.

Use absolute forecast times for the samples. At system exit, the crossing event keeps the position and velocity relative to the departure system. Use `zoneMotion` to get the state in the new gravity region. For each section, subtract the position and velocity of its reference body at each sample time. Draw that section at the current position of the body. At a change of reference, mark the crossing in both frames at the same time. Leave a break between the two marks.

Start the path in cyan on the live map and the solar chart. Use the next colour when the reference body changes. Keep the colour if only the gravity model changes. On the live map, also use the next colour after each maneuver. Keep the burn yellow. Use the colour of the selected section for the insertion ring.

Set the sample interval from the distance, relative speed and gravitational acceleration at the vehicle. In a region with several gravity sources, use the shortest interval for all the bodies in that region. Use the positions and velocities at the ends of each interval to make a [cubic Hermite curve](../src/ui/map_curve.crs). Limit the difference between the curve and each straight segment to 0.1 logical pixels. Measure each dash along the projected path.

For a [selected target](../src/game/body_pass.crs), compare positions and velocities at the same mission time. Use the ephemeris for a body or a Lagrange point. For another vehicle, use its coast for up to two hours or until it enters local flight. Include planned burns of the active vehicle. Limit the sample interval for the motion of the target and its companions.

Search each continuous interval for a change from negative to positive radial velocity. Find zero radial velocity on the three-dimensional Hermite curve. Select the smallest distance and use the velocity at the same time. Report SOI entry separately. If the forecast ends at the atmosphere or terrain limit of the target, show the entry state. Identify a forecast endpoint separately from a complete pass.

Measure relative inclination at the last available sample in the parent frame before the encounter. Compare the vehicle plane with the orbital plane of the other vehicle or the plane of the selected pair. Show the angle only when both planes have a common reference. For a local ship encounter, use the two local orbits.

Mark the [plane crossings](../src/game/plane_nodes.crs) on each visible coast. For a local conic, find the two directions along the intersection of the planes. Use only directions that the vehicle reaches before the end of the coast. For a system path, calculate the signed distance and normal velocity relative to the target plane at each sample. When the sign changes, find the zero of the cubic Hermite curve for the distance. Omit crossings during thrust, across a break in the path or between coincident planes.

Use **AN** for an increase in signed distance and **DN** for a decrease. Use the crossing time to position the [marker](../src/ui/plane_nodes.crs) on the displayed curve. Use the same time for a maneuver when the player selects the marker or its label.

In the target frame, subtract the target state at each sample. In the rotating frame, use the pair axes at each sample and subtract the velocity from rotation of the axes. Use these velocities for the tangents of the displayed path. Keep the physical relative speed for the approach reading. Use the same frame for the path, node handles, pointer tests and time adjustments.

Use the same projected segments for drawing and for node selection. Draw a repeating orbit once per coast. Continue to search for encounters on subsequent revolutions. In a stable parking orbit, skip repeated complete revolutions before a distant node. Leave a break between samples across the skipped time. Apply the automatic time limit only to the coast after the last node. End this coast after one revolution around the same planet or moon, or after 730 days, whichever occurs first.

During a [node time drag](../src/input/node_drag.crs), keep the incoming coast available while the map calculates the new forecast. For a later time, continue the coast from the state before the selected burn. Search adjacent segments from the last position of the node. Stop when the distance to the pointer starts to increase or the path has a break. Keep the offset between the pointer and the node centre. On a closed local orbit, keep the revolution count when the node passes the start of the plotted orbit.

Use the [fuel calculation](../src/game/burn_prediction.crs) to find ignition and cutoff on the flight clock. Sample the coast at the node time on a copy of the cursor. Resolve the requested velocity change relative to the body at that time. Schedule each interval of constant engine output from ignition. A change in the set of supplied engines starts another interval.

The flight step uses the initial mass for the velocity change and the new velocity for displacement. The continuous burn uses mass throughout the interval. Use half a tick of mass flow to correct the effective exhaust speed at the mean mass. Keep the fuel flow unchanged. Add half a tick of acceleration to the velocity at the start of the interval. Subtract the same amount at its end. These two changes correct displacement to first order. Check the approximation against the [scripted flight](../tests/game/burn.crs).

Run the [map transfer checks](../tests/game/route.crs). Compare the time of entry into a planetary system, the result of a burn in stellar space and the time of the next cutoff. Check the selected node against the script query. Compare a moon approach with live flight. For each visible segment in the coast tests, compare its midpoint with a separate flight forecast at the middle of the time interval. Require a difference of less than half a pixel on the map.

Run the [target checks](../tests/game/body_pass.crs). Compare a planetary flyby with a separate flight forecast at closest approach. Require less than 1 m of distance error and less than 0.01 m/s of speed error. Check that the radial speed is less than 0.01 m/s. Check the map marker after a burn change and a target change.

Run `make test` to repeat the [stock flight](../tests/game/trajectory.crs) with the default pool.

| Check | Pass condition |
| --- | --- |
| Coast with time acceleration | After 1,800 s, the position error is less than 0.1 mm and the velocity error is less than 1 µm/s. |
| Attitude hold for 216,000 single steps | The centre position and velocity match the control at each step. The spin falls below 1% of the control value. |
| Forecast from the start of attitude hold | After 3,600 s, the same position and velocity limits apply. |
| Retrograde burn | The path changes during thrust. The last line segment ends at the entry marker in both camera positions. Flight crosses the air boundary on the predicted step. |
| Retry | The script starts on the pad with the clock at zero. The old path is absent. |

To compare the map with the command line client, use the first position and velocity in [`checkLyraBoundaries`](../tests/game/trajectory.crs). In the [standalone forecast](forecast.md#define-a-world-and-a-flight-plan), use `--star` with the gravitational parameter of the planet and the radius at the top of the atmosphere. Use `--ship` in frame 0 at time zero. Set the deadline after the expected entry. Compare the time of surface contact with the map entry time to within 1 ns.

### Live flight in Vesper

The solar chart stores up to 257 positions. Use shorter time intervals near a body. Keep the two end points and each change of domain. When the line is full, remove the other point nearest to the straight line between its neighbours. If all points are necessary, the chart requests a shorter interval. For a parking orbit, show the last revolution in the local view. In the system view, sample the full interval. Stop the forecast at contact. Limit each update to 64 forecast calls. Check the count of force evaluations after each call. At 2,048 evaluations, continue in the next update.

Use the mission clock for all body positions. Add the launch tick to the vehicle tick to get the mission tick. Use nonrotating axes. Use the centre of the first launch body as the mission origin. Keep this origin for all vehicles, including vehicles from other launch sites. When the fleet is empty, the next launch sets a new origin. Use the [active reference body](../src/forecast/live.crs) for the solar chart and the flight display.

Use the local conic for a coast that stays inside the inner region of the first launch body until it reaches the atmosphere or the terrain limit. For other coasts, start a [solar forecast](../src/sim/solar.crs) at cutoff. Keep one cursor for each vehicle or released stage. Stop at a change of gravity region or the requested time. Round the change up to a flight tick. Use the shortest approved interval for all flights. Sample each path again if another flight requires an earlier stop.

During thrust outside local flight, calculate the acceleration of the vehicle relative to the mission origin. Include the motion of each system centre and the motion of the first launch body about its system centre. Start a new coast after cutoff. For a close pass on a solar path, use the current relative speed and an upper limit on acceleration to bound the time to possible contact. Check again at the end of that interval. Use single steps during the approach.

At the outer limit of the atmosphere or terrain, change to a frame with its origin at the centre of the body. Subtract the position and velocity of the body at the crossing time. Use local gravity, density and terrain for the remaining part of the step. Keep the local coordinates of a vehicle at rest. Calculate its mission coordinates at the new time after each advance. On departure, add the current position and velocity of the body. Each detached stage can change frames independently.

For a [rotating surface](../src/sim/surface_frame.crs), use the mission clock to calculate the angle about the local positive Z axis. Subtract the surface velocity Ω × r and the frame angular velocity at entry. In the rotating frame add the accelerations −2Ω × v and −Ω × (Ω × r). At exit, restore the inertial position, velocity, attitude and angular velocity. A vehicle at rest keeps its surface coordinates through time warp. Calculate its inertial state at the end of the interval.

Run the [surface flight tests](../tests/game/worlds.crs). Check launch and retry at each site. Check the change to physical time steps at Reed, drag in dense air, loss of control at Veld and landings on Pip and Anvil. Save the landed vehicle, load the mission, advance the clock and launch again.

Run the [live transfer tests](../tests/game/live_solar.crs). Compare the position at Loom with a script forecast. Compare the position, velocity and gravity region at each stop with a control flight at normal speed. Save the flight during the transfer and repeat the approach after a load. Check the change to local flight before terrain contact. Check the motion of fragments after impact. Fly through the Reed system and check the map, the engine acceleration and the return to stellar space.

### Persistent coasts and the flight clock

For each body, keep the position, velocity, flight tick and mission time at the first unpowered step above the atmosphere. The [coast solver](../src/sim/coast.crs) uses this state for each sample. For a bound orbit, remove complete revolutions from the mean phase. Keep the original epoch through a change in display rate, an observation or a pure torque. End the coast of that body at thrust, separation or passage into air. After separation, use the new centers of mass and the velocities after the impulses. Keep the orbits of the other bodies. The drawing limit has no effect on flight.

Calculate the first inward crossing of the air boundary for each body. Advance in whole steps up to the last step before the earliest crossing. Divide the next step only for the body that crosses the boundary. Use the orbit up to that instant. Apply drag for the remaining time. Fuel depletion and ground contact also divide only the step of the affected body. A tangent contact ends the displayed line. The vehicle stays in vacuum if its path only touches the boundary.

Keep a separate epoch for free rotation. For rotation about a principal axis, the angular velocity is constant. For a vehicle with equal transverse moments, calculate the rotation about the fixed angular momentum and the rotation about the vehicle axis. Use individual steps for general rotation, control torque or structural loads. The center can stay on the same orbit during these steps.

Small errors in the spin after engine cutoff or separation can prevent a coast. For a vehicle with three different principal moments, keep residual spin constant up to 10⁻⁸ rad/s. At this rate, the vehicle turns less than 0.05 degrees per day. At higher rates, allow a small error only near a stable principal axis. The sine of the angle between angular velocity and angular momentum must be at most 10⁻⁸. Also check the distance from the other principal moments. Use the following test for angular velocity ω and inertia tensor I.

1. Calculate the moment m = (ω · Iω) / |ω|². Subtract m from each diagonal entry of I.
2. Let P be the sum of the three principal minors of order two of this new matrix. On a principal axis, P is the product of the differences between the other two moments and m. A negative product identifies the unstable intermediate axis.
3. Require P > 0 and |ω × Iω| / |ω|² ≤ 10⁻⁷ P / trace(I). This reduces the tolerance when two moments are close. Use individual steps if either test fails.

Zero spin and exact principal rotation need no tolerance. The structural load checks still apply.

The [controller scheduler](../src/game/controller.crs) checks the periods of all active scripts. A callback for step K limits the current coast to step K − 1. Collect and apply commands before step K. Pending fuel events require delivery on the next step. After each callback, check the new conditions before continuing.

The [interactive clock](../src/game/time.crs) uses the time between frame starts and the selected multiplier. At 2×, request 120 ticks per second. Keep the fraction of a tick in millionths. If any body needs detailed physics, advance one tick at a time. Keep the tick duration at 1/60 s. A body on a free coast keeps its orbit during these ticks.

Give the [flight update](../src/app/flight.crs) one display interval. Check the host clock after each complete batch, including the exhaust update. A single tick can take more than this interval. At 1,000× and above, also end the update when a free coast changes to detailed flight. If the update ends early, discard the unprocessed whole ticks. Keep the fraction of a tick and the selected multiplier. Show the rate achieved in red. Use the selected rate again on the next frame.

For [automatic warp](../src/game/warp.crs), convert the selected flight time to a mission tick. Round down to a whole tick. Select the lowest warp rate that can reach the tick in six seconds. Use the maximum rate for longer intervals. Limit each frame request to the remaining ticks. Keep the usual limits for scripts, contacts and manual burn warnings. For a selected burn, replace only its warning with the selected time before ignition.

Run the [destination tests](../tests/game/warp_to.crs). Check the first tick after arrival. Verify the stop at a change of reference body after a flight of several weeks. Check that a script can delete the selected burn during an update. Check that a warning on a second flight interrupts the warp even if both nodes have the same number.

Run the [physical warp tests](../tests/game/physical_warp.crs). Alternate 7 ms and 18 ms frames for one second at 2×. Compare the motion and fuel with 120 individual ticks. Use a deadline at the start of the next update. Check that the first tick completes and that the multiplier is red. Give the next update sufficient time. Check the normal color and the tick count.

Run the [clock tests](../tests/game/clock.crs) after the preset vehicle reaches a stable orbit. Advance 466,560,000 ticks in one request. Repeat with 486 updates of 16 ms at 1,000,000×. Require equal position, velocity, attitude, spin and time after 90 days. Compare with the Kepler solution before phase reduction. Require position agreement within 0.1 mm. Test a long escape, tangent contact and one day of free precession.

In the control build at `d8e356f`, the 90-day request took 1,027,395 batches. Requests of up to 599 ticks took 1,027,905 batches. The final positions differed by 1.016 mm. With the retained orbit, the first case took one batch. The second took 778,899 batches and gave the same final position.

Run the [stage tests](../tests/game/stage_clock.crs) with the axial stack of the preset vehicle. After lift-off, use the slightly eccentric orbit in `checkStageCoast`. Use the stage command to separate the two sections at periapsis. After the two sections move apart, compare one 90-day request with 16 ms updates at maximum speed. Stop both runs on the same tick. Require equal position, velocity, attitude and spin for both sections. Check that the two sections collide at the same time in both runs. Repeat with a short burn of the upper stage. The burn prevents the collision. Compare the lower stage with its original orbit.

For the entry test, set the periapsis at the top of the atmosphere before separation. The impulse puts the lower stage on a path into air. Check the last dashed line segment and the amber dot against the predicted point. Require the update to end on the predicted step. Keep the selected rate. At 2×, compare the next 50 ms with six individual steps for both bodies. Repeat that step with the upper engine on. Change only the lower stage to a circular orbit. Require equal upper stage motion in both cases.

For a scheduled burn, request callbacks at steps 200,000, 400,000 and 600,000. Apply thrust on the third call and cut the engine on step 600,001. Check the fuel, the selected rate and the new orbit epoch. Require the next frame to reach the selected rate after cutoff. In the retrograde flight, compare normal and accelerated entry on the same tick.

### Close passes in local orbits

The [flight forecast](../src/sim/encounters.crs) uses the retained orbits of the active vehicle and all released stages. Include a body under pure torque. Exclude a body during thrust or flight in air. These conditions already require individual physics steps. Start a new search after separation or a change to the set of orbits.

Use a sphere about the center of mass of each body. Include the most distant point of each part for all attitudes. For each pair, add the two radii and 1 m. Use 25 m if this sum is smaller. Reject the pair if the gap between the two orbital radius intervals exceeds this distance. The [three circular orbits](../tests/game/encounters.crs) in `checkStagePairs` stay outside this distance for the full 90 days. Advance them in one step.

For the map, search the next two hours or to the first entry into air, whichever comes first. For two different launches, check the full interval that the scheduler can advance before the next event. Use a common time origin for the search. Keep the original orbit times in each flight. The [interval search](../src/forecast/core/sweep.crs) is common to the fleet forecast and the flight clock. Use bounds on relative acceleration and the change in distance to exclude intervals. Divide the other intervals until the distance changes in one direction. Find each crossing to one forecast clock unit. Stop the search for that pair at the first exit. Report an error if the clock cannot resolve a grazing contact.

Use the same bounds to find the minimum distance in the interval. Use a distance tolerance of 1 µm. If the pair stays in range at the end of the search, show the minimum for the available interval. Show one pair on the map. Select the earliest entry. For equal times, select the lowest pair of body numbers in order.

Keep times relative to the flight tick at the start of the search. Stop orbital warp at the last tick before entry. Use individual steps through the tick that contains the exit. Keep each orbit and the selected multiplier. If a pair has no predicted exit, check it again after one hour. Repeat the search at the earliest applicable time for all pairs. The clock checks the entire interval even if both crossings occur in one tick. The forecast uses the paths before contact. The flight step checks the parts for contact.

Run the [encounter tests](../tests/game/encounters.crs). Point the axial stack normal to the orbital plane and separate the stages. Use the circular orbit in `checkStageReturn`. Check that the map shows the pass. Compare the predicted time and distance with the reference values in the test. At 1,000,000×, stop on the last tick before entry. Use individual steps until the parts touch. Check the impact time and impulse against the same flight at 1×. Check the same forecast times with alternate 7 ms and 18 ms frames at 2×. Apply thrust and check that the old warning clears.

For two released stages on opposite circular paths of radius R, the distance at time t is 2R times the absolute cosine of the orbital angle from the initial positions. Start at opposite ends of a diameter. Compare the entry, minimum and exit times with this solution. Then set the relative speed to 6 km/s. Check both crossings between two consecutive ticks.

### Collisions between bodies

During flight, check parts on different bodies. Include a released part immediately. Skip pairs that are at rest on the ground and pairs that the support solver already includes. Apply the [work limits](#contact-work-per-tick) to all launches.

Limit the [search interval](../src/sim/sweep.crs) to the next change of motion. Reject pairs whose bounding spheres stay apart. Check the distance between [cylinders and cones](../src/sim/hulls.crs) along the line between their centers and along the two cap normals. For a unit direction `n` and radius vectors `u` and `v`, the maximum projection of the circular rim from its center is `sqrt((u · n)² + (v · n)²)`. For a cone, use the actual tip position.

If these tests cannot separate the parts, use the 16-sided hull inside each circular section. Test the face normals and the cross products of the edges. To find the maximum rim projection, use symmetry to put the direction between 0 and 45 degrees. Check the vertices at 0, 22.5 and 45 degrees. Use the same rim for the contact points and the sweep.

If a plane keeps the shapes apart for the full interval, skip that interval. Also test a plane that turns with the first body. If necessary, divide the interval and check the first half first. Use a contact tolerance of 1 µm and a minimum closing speed of 1 µm/s.

Search pairs in parallel. Select the earliest hit across all launches. At equal times, give priority to contacts within one launch. Then use launch ID and part order. Each launch has its own part indices.

Exclude a pair from the impact search if the [support calculation](#ground-contact-and-relaunch) includes that pair. Identify each part by its launch and its part index. Continue to check all other pairs.

For other parts from different launches that already touch, check the closing speed. If it is at most 0.3 m/s, compare the maximum relative travel with the smaller of the two part radii and half lengths. If the travel is smaller, check the contact again at the end of the interval. Use the full search for larger movements and new contacts.

Advance the two bodies to contact. Advance the members of each support group that includes more than one launch to the same time. If an impact occurs at the start of the tick, calculate the support loads again for all members of these groups. Keep each independent body on its own step until its next event. Apply [opposite impulses](../src/sim/impact.crs) at the same point along the contact normal. Set the target separation speed to 0.2 times the initial closing speed. If the parts overlap, use a minimum speed that removes 15 percent of the overlap in one tick. Use zero friction between the two parts.

If either body has rigid ground support, solve the impact and the ground reactions together. Include ground friction and rolling resistance. Use the same target separation speed for all passes. Stop when the impulses stabilize or after 512 passes. Report one collision with the total impulse between the two parts. Calculate suspension forces only during steps that advance time.

Sum the contact impulses and their moments on each body. Calculate the [mount reactions](../src/sim/loads.crs) once for each body from the changes in linear and angular momentum and the impulses on each part. Open all mounts that exceed their [impact limits](parts.md#mount-limits) in the same event. Keep the position and velocity of each part at release. Check the remainder of the step again. Replace the affected orbits and the close approach prediction.

For the 6 km/s crossing, require both booster mounts to break within one tick. Repeat with a lateral offset of 15 m. Require both mounts to stay intact. Repeat both runs with the main engine on. Require equal position, velocity, attitude and spin of the main vehicle in the two runs.

### Contact work per tick

Each [motion plan](../src/sim/step.crs) starts a new count at the start of a physics tick. Use the same rules for the active flight and each other launch. The count depends on the physical state. Worker speed and frame time have no effect on the count.

- Set `contactBudget` to 96 units per launch. Charge one unit per body for each attempt to prepare the forces. Include attempts at the same time. Charge `meshCost` (64 units) for each body that needs a terrain or structure sweep during refinement.
- At the limit, stop the extra steps for changes in tilt and repeated impacts. Each body can take one more impact with another body. Check further contacts on the next tick. Keep the support forces, mount failures, fuel limits and entry into the atmosphere.
- Continue to sweep for ground and structure contacts. If a sweep limits the motion, allow up to 0.5 mm of additional travel at the estimated maximum surface speed. Scale the motion in the pair search and in the final advance by the same fraction. Apply force and torque for the full interval. Consume fuel and advance time for the full interval.
- Set `sweepProbes` to 24. Allow this many interval divisions per part pair across both halves of the search. Check the end of each unresolved interval at the limit. A brief contact between two samples can escape detection. For a terrain triangle, allow 24 advances and keep the last safe time at the limit.
- Limit the terrain search to the space that the sphere around the part can reach. Include the displacement of the center and the effect of acceleration.

Decrease `contactBudget` to reduce the number of repeated checks. This can delay a second impact, increase temporary overlap or reduce the distance a body moves during a tick. The limits apply to refinement. The number of bodies, part pairs and terrain triangles still affects the cost of a tick.

Run the [contact tests](../tests/game/contact_budget.crs) with the full rocket at 80 m/s. Check the number of advances, ground overlap and motion of all fragments. Repeat with a second launch in orbit. Check the rim projections against all vertices and the energy of a tank that spins at high speed.

To measure the cost of a return to the pad, use the standard rocket. Switch off guidance before launch. Start the first stage. Cut the throttle after 300 ticks. Keep the boosters attached. Repeat with a cut after 900 ticks. Measure the time for each call to `flightBatch` with a request for one tick. Continue for 65 seconds of flight time after impact. Compare the longest tick and the number of ticks above 4 ms with the same worker count.

### Ground contact and relaunch

Check each part against the [terrain of the local body](terrain.md#vehicle-contact) and the [launch site structures](terrain.md#launch-site). Use a plane for the level pad and a local tangent plane for open water. Divide the flight step at the first strike. Identify the part and calculate the speed of the contact point along the normal. At a closing speed of 11 m/s or more along the normal, disable control of the main vehicle if it takes the strike. Stop its guidance, steering and throttle commands. Complete the rest of the tick for each body. Continue to check contacts between launches and between parts from the same launch.

If a strike at 11 m/s or more breaks mounts, use up to 4% of the kinetic energy lost to the surface for separation. Let `E` be the positive energy loss, `M` the mass of the body before separation and `R` its hull radius. For each fragment, let `d` be the vector from the old center of mass to the center of mass of the fragment. Add `d * sqrt(2 * 0.04 * E / M) / R` to its velocity. The mass-weighted offsets sum to zero. The change in velocity is parallel to each offset. Thus separation preserves linear and angular momentum. The distance to each fragment center is at most `R`, which limits the energy increase.

For a [hard strike](../src/sim/contact.crs) on natural terrain, calculate the mount loads before you limit the rebound. Use the same rule for all vehicles and fragments. Add the speed of the centre of mass, the speed from spin at the hull radius and the separation speed at that radius. If the sum exceeds 8 m/s, multiply all three rates by 8 m/s divided by the sum. This represents energy loss when the hull digs into the ground. Apply the limit only at impact. Keep the full contact response on the pad, on structures and on water.

Use four directions in the local horizontal plane to select the outer [support points](../src/sim/support.crs) of each rigid part. Include the deepest contact if all four points have a larger gap. Use the normal at each point. Solve the normal reaction and the two components of friction in the tangent plane. Apply the impulse at each point to the part that touches the surface. Sum the impulses before the check of the mount limits. For a sustained load, divide the support impulse by the active physics interval. Include the force and its moment in the continuous load calculation.

| Parameter | Value |
| --- | ---: |
| Maximum gap for rigid support | 0.5 mm |
| Maximum overlap for sleep | 2 mm |
| Temporary overlap limit | 10 mm or 10% of the smaller of part height and diameter, whichever is less |
| Overlap correction per flight tick | 30% |
| Coefficient of static friction | 0.75 |
| Coefficient of sliding friction | 0.55 |
| Rolling resistance moment arm on damaged hulls on terrain | 25% of the part radius or 20 mm, whichever is greater |
| Rolling resistance moment arm for other contacts | 20 mm |
| Coefficient of restitution above 1 m/s | 0.12 |

If both bodies have ground support, estimate the relative travel of their surfaces in one tick. Include the rotation of both bodies. If the travel and the gap are each at most 0.5 mm, include the pair in the support calculation. For a gap greater than 1 µm, allow the surfaces to close the gap during the step. Apply a reaction only when the predicted motion would cause overlap.

For parts that stay in contact near the ground, [calculate the normal reactions](../src/sim/resting.crs) together with the ground reactions. Follow the contacts from each supported body to the bodies that rest on it. Include parts from other launches in the same local frame. Exclude the contact between the main bodies of a docked assembly.

For each [connected group](../src/native/supports.crs), use the shortest step of its members. Apply equal and opposite forces at the contact point. Include the force and moment on each part in the load check for its mounts. If a mount breaks, find the groups again before the next advance. Keep the flight identity of each part.

For ground contact, apply rolling resistance in the tangent plane of each contact. Multiply the normal force by the applicable moment arm to get the moment limit. A damaged hull digs into rough ground. Use the standard arm on the pad, on structures and on water.

If the rotation across the ground moves the hull by at most 0.5 mm per tick, also resist spin about the contact normal. Multiply the static friction limit by the same moment arm to get the spin limit. This lets a fragment that turns about one contact come to rest.

For a turn of more than 0.12 rad in one interval, calculate the support impulse in the initial body frame. For a body with ground support, apply the angular impulse before the free rotation. This prevents a large linear estimate of gyroscopic acceleration from adding energy to a fast fragment.

Keep up to five [contact points](../src/sim/manifold.crs) for each rigid part. For a single supported body, use the previous impulses if the speed at the rim is at most 0.3 m/s. Match each point once. The distance between points must be less than 2 mm. The scalar product of the two unit normals must exceed 0.9999. Decrease each impulse in proportion to a shorter step. Keep the same impulse for a longer step.

Allow up to 32 passes after a match. Allow up to 64 passes for new support, connected bodies and suspension without rigid contact. Allow up to 128 passes if a member has a flexible structure. Stop earlier when the reactions balance. Clear the stored points when the body loses support, wakes or takes an impact. Solve the springs from their current travel and compression.

When a body first gets rigid support, solve the initial velocity change as an impulse. Check this impulse against the shock limits of the mounts. Then calculate the loads for the support interval. A shorter interval must not convert the initial velocity change into a larger sustained load.

For two bodies in slow contact, limit the change in their relative normal speed. If the solver uses a fraction of a tick, apply the same fraction of the correction from the initial speed to the target speed. Include rotation and vibration at both contact points. Use the impact solver for fast contact.

For slow support, remove 30% of the overlap in one tick. For part of a tick, multiply the depth by `0.7^(60 Δt)`, with `Δt` in seconds. Remove any depth above the temporary limit immediately. Move the body along the contact normal. Keep velocity and spin unchanged during this correction. Use the physical impulses and support forces to check the mount loads. For a new impact, remove the full overlap and use the incoming velocity.

Use the swept search for new strikes. For angular travel above 0.12 rad, use the exact rotation of a symmetric body if the torque is zero. For other bodies, divide the rotation into steps of approximately 0.12 rad or less, up to 64 steps. During refinement, subdivide the ground step for a rapid change in the direction of the vehicle axis. On the terrain mesh and near launch site structures, include rotation about this axis in the limit. On the pad and open water, limit the change in tilt. If the engines are off, check the clearance of the sphere that contains the full body. Allow for the speed toward the plane, the full acceleration and 0.5 mm of clearance. If the sphere stays clear, omit the rim calculation. Limit the position error from constant acceleration to 0.5 mm per step. Keep the rotation limits for structures and the search for contact between vehicles.

Near the vertical position, use the change in tilt to limit the motion of the end cap. Use this rule when the sine of the tilt is at most 0.05. Limit the displacement from tilt at the bounding radius to 0.5 mm. If only one point on the cap touches the plane, use the midpoint correction below for low slip.

For other orientations, limit the travel from precession at the bounding radius to 20 mm per step during refinement. Allow 80 mm if the lowest point is on a cylindrical rim and all these conditions apply.

- The absolute cosine of the angle between the vehicle axis and the ground normal is less than 0.99.
- The gap is at most 0.5 mm. The speed at the contact point is at most 0.3 m/s.
- The speed of the centre of mass is at most the angular speed multiplied by the 20 mm rolling resistance moment arm.

For a rim in contact with the plane at low slip, estimate the change in the contact point during the step. In body coordinates, let `n` be the ground normal and `s` its unit projection onto the plane of the rim. The tangent `a` is perpendicular to `s` in this plane. For radius `R`, angular velocity `ω` and initial arm `r`, the velocity of the contact location relative to the centre is

```text
u = ω × r − R a (a · (n × ω)) / (n · s)
```

Use the midpoint correction for the rims above. Also use it if the estimated shift `u Δt / 2` exceeds the 20 mm rolling resistance arm, even if the centre of mass moves faster. When the solver reaches its work limit, the last step can be long. A reaction at the initial point can then keep a tilted separator in motion.

Limit the length of the shift `d` to one rim radius. Apply the reaction at `r + d` and calculate the effective mass there. Include `ω × d` in the normal and friction constraints. For an instantaneous impact, use the initial arm.

For an impact, allow 48 passes to balance the impulses. If rotation moves the rim by at most 0.5 mm per tick, allow up to 512 passes. Check that a vertical impact on the pad keeps the spin of each fragment below 0.00005 rad/s.

In the two-booster recovery, compare each step from the same initial state. At tick 73,354 the airborne engine took 2 advances instead of 467. At tick 87,416 the separator took 7 advances instead of 446. These counts apply to the selected fragment. A complete flight with different step sizes can reach other contact positions at these times.

Run the [rolling tank test](../tests/game/rolling.crs) from the pose at tick 86,000 of the two-booster flight. Over ten seconds, check that mechanical energy decreases at each tick. Keep the rim within 0.5 mm of the surface. Compare the energy loss, angular speed and tilt with a reference run that limits rim travel to 2.5 mm. Check that the recovered parts in the complete flight go to sleep.

Replay the [separator motion](../tests/game/rolling.crs) from 20 s after a pad impact. Check that the energy decreases each second and that the separator comes to rest within 15 s of the start of the replay. Allow up to three steps per tick in this test. For the [complete crash](../tests/game/wreck.crs), drop the stock rocket from 1 m above the pad at 40 m/s. Check that the flight can use analytical time warp within 60 s.

Launch the stock rocket from Anvil with its flight scripts. At 650 s, check that the main vehicle is in flight and that the [discarded parts](../tests/game/rolling.crs) are at rest on the surface. Advance the next 36,000 ticks in one batch.

Start the rest timer when the overlap is at most 2 mm. Put a body to sleep after 0.4 s of continuous support with no thrust or steering input. An upward reaction from another part can support a body above the ground. Use the shortest rest time of all members of a connected group. Put the members to sleep together. If a member moves, wake the bodies that are still in contact with it. The maximum speed is 0.002 m/s. The maximum angular speed is 0.00005 rad/s for the main vehicle and 0.002 rad/s for a released stage. Attitude hold can stay on if the magnitude of the correction command is at most 0.00015. This limit equals the damping command at the angular speed limit of the main vehicle.

Run the [stack tests](../tests/game/traffic.crs) with two launches. Put one tank on the pad and the other on the first tank. Check the load on each tank and the distance between their centers. Check that the stack stays at rest during a 600-tick advance. Save the mission and load it again. Hit the lower tank from the side. Check that both tanks wake. Repeat the support test with a 2 m drop onto the lower tank. Check that both tanks come to rest after the impact.

Set velocity and spin to zero. Keep the pose, spring compression and support loads. Report the landing of the main vehicle once. Skip force, support and motion calculations for each body at rest. The clock can advance directly while the other bodies coast or stay at rest. Keep the scheduled times for script callbacks.

Check moving bodies against bodies at rest. Skip pairs of bodies that are both at rest. Resume motion on thrust, steering input, separation or impact. Keep the impact time within the tick when a moving stage hits a stationary body.

Run the [recovery flight](../tests/game/flight.crs) and the [landing tests](../tests/game/landing.crs). Check that the engine supports the full weight. Its mount carries the weight of the parts above the engine. Advance ten minutes in one request. Check that the pose stays fixed. Apply low thrust and check the decrease in support. Then apply full thrust and check the increase in altitude.

### Wheels

Use the [wheel model](../src/sim/wheels.crs) with the landing gear suspension. Use one contact point per tire for ground support. Sweep the tire cylinder against the sides and undersides of launch site structures. Use the suspension for the upper surfaces. The diameter increases as the gear extends.

Use the forward direction of the vehicle for straight travel. For a turn, set each wheel tangent to its path around the same turn centre. Project this direction onto the support plane. Use the perpendicular direction in this plane for lateral slip.

At radius `r`, use an effective mass of `I/r²` for wheel inertia `I`. Apply motor torque to the wheel. Decrease torque to zero at the specified speed. A brake command cuts motor torque. Apply a rolling resistance force of up to 0.018 times the normal load. Limit the brake and resistance impulses to prevent a reversal.

Solve for the impulse that gives the tire and ground the same speed at the contact point. Limit the combined forward and lateral force with the static and sliding friction coefficients. Apply equal and opposite impulses to the vehicle and the wheel rim. Advance the wheel angle and speed only for the time that the vehicle advances.

Run the [wheel tests](../tests/game/wheels.crs). Check assembly, deployment, steering, braking, reverse travel, a sideways skid and a rollover. Land a rocket at 3 m/s forward speed and 1 m/s downward speed. Check that the wheels turn and that the gear stays down under load. Apply the parking brake. Check the engine clearance. Drive from the pad onto the road. Hit a barrier with one tire. Park on a slope and release the brake. Check that the vehicle stays at rest during a ten-minute time advance on level ground.

### Landing legs

The [leg control](../src/sim/legs.crs) changes all serviceable legs on the main vehicle in one command. Full extension or retraction takes 90 flight ticks (1.5 s). Reverse direction at the current position. Keep the mass at the housing. The leg keeps its position and direction of travel when the stage separates.

Advance the leg once per flight tick before the contact calculation. During an orbital coast, advance by the number of ticks in the batch. Stop at the end of travel. Use the same position for the visible foot, the collision hull and the ground contact. Keep the body awake during travel.

Let t be the fraction of travel from the stowed position to the extended position. Set s = t²(3 − 2t). Move the foot down from the bottom of the housing by fraction s of the full distance. Move it out by fraction s(2 − s) of the radial reach. Use fraction s of the full suspension stroke. Include the motion of the foot in the damping and friction calculations.

Use one additional contact point at the center of each extended foot. Check the path of the foot against the terrain triangles. On the pad and open water, estimate the time to first contact from the normal speed of the foot. Include the rotation of the vehicle. Measure compression along the vehicle axis while the axis points above the local horizon. Use the same friction limits as for rigid supports.

Solve the spring and damper together with the other supports. Use the compression and the rate of compression at the end of the interval. Limit the normal force to zero during release if the damper would pull the foot toward the ground. If the force exceeds the leg limit, remove that support and calculate the loads again before application. Collapse the leg if the travel exceeds its limit or if compression cannot move the foot out of the ground. A collapsed leg stays in that state for the rest of the flight. The housing can still hit the ground.

Run the [deployment tests](../tests/game/leg_motion.crs). Check the position of each foot at half travel. Check pause, reversal, orbital time warp and touchdown during extension.

Run the [leg tests](../tests/game/legs.crs). Compare the same 3 m/s landing with and without damping. Check the first foot on a tilted vehicle with excess load. Repeat with a short stroke at lower speed. In the parachute test, check the weight on each foot, the engine clearance and the compression after the vehicle comes to rest.

### Control flight before integration

Use the preset ascent at game revision `063809e` with Crust `8fb5a3c`. Follow `checkReplay` through three calls to `simulate`. Request 3,600 ticks, then 3,900 ticks, then 108,000 ticks. Copy the world at tick 115,500. Press **T** in one run to enable attitude hold. Keep the engines off. Call `advanceBatch` with one tick per call in both runs. Compare the positions of the upper stage at the same tick.

| Time after the command | Distance between the two centers |
| ---: | ---: |
| 1 s | 0.045636 m |
| 300 s | 19.488576 m |
| 1,200 s | 7.369871 m |
| 3,600 s | 20.867860 m |

The default pool and one worker gave the same displayed distances. At this revision, `underControl` made `freeArc` reject attitude hold. The solver then used semi-implicit Euler for the center. The control flight used the Kepler solution. The [flight step](../src/sim/step.crs) now checks the force on the center separately from the need for attitude control. The solver calculates the torque and the mount loads during attitude hold. It uses the same Kepler solution for both centers during a safe coast.

In a separate run, keep attitude hold off. Request one tick per call in one copy and 600 in the other. The latter took 11,431 batches to advance 86,400 s. The centers differed by 0.050 mm. Each batch starts a new calculation from the previous result. The small error in this test gives no bound on a long mission.
