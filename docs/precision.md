<!-- SPDX-License-Identifier: Apache-2.0 -->

# Simulation precision

Use `f32` for a new quantity. Before you select `f64`, identify the required difference at the largest applicable magnitude. Give a numerical example or a test that fails with `f32`. Apply this rule to intermediate results and to stored values.

For a positive normal value in the interval from 2^e to 2^(e+1), the spacing of `f32` is 2^(e−23). A change of less than half this distance can disappear. Conversion to `f64` after rounding cannot restore the change.

First select the reference frame. The spacing of an absolute coordinate gives a bound for that representation only. The [local frame experiment](reference-frames.md) shows how the choice of origin changes the result. The requirements below apply to the current solver.

## Data boundaries

- Store dry mass, tank capacity, engine ratings, servo speed, spring rates, load limits, leg data and wheel data in `f32`. Use the exceptions in [Add a part](parts.md) for dimensions, gimbal limits and beam damping.
- Store pilot input and throttle in `f32`. Use `Vec32` for three components. Convert the pilot input before you apply the fine control factor.
- Subtract the origin and rotate into the vehicle frame before you convert the air velocity to `Vec32`. Use `f32` for air speed, spin in the air model, density at the mesh, geometry, pressure and load reduction. Convert the result for each part before you add it to the other forces.
- Store atmospheric depth, scale height and terrain relief scale in `f32`. Use `f32` for the terrain atlas, drainage, surface colors and height for shading. Calculate the position of a surface vertex before you round its height for shading.
- Use integer ticks for the simulation clock. Keep each event time in the same units and precision as its source. Use `f32` for instrument readings after you calculate the difference from the reference value.

## Where the calculation needs more precision

### Tapered tanks

Keep the local mass offset and the moments of a tapered section in
`f64`. A 6 m shell with upper and lower diameters of 2 and 3 m has
a mass center 0.2 m below its midpoint. Rounding this offset to
`f32` gives an error of 2.98 × 10⁻⁹ m. A 10000 kg mass at that
offset gives an error of 2.98 × 10⁻⁵ kg·m in the first moment.
[The tank test](../tests/game/sizing.crs) compares the incremental
mass calculation after a burn with a full calculation on reload.
The limits are 10⁻¹⁰ m for the mass center and 10⁻⁶ kg·m² for the
inertia components.

For a flush section, keep the translation of each socket and the
lateral mass offset in `f64`. For the same shell, the lateral offset
from the midpoint is 0.2 × 0.5 / 6 m. Rounding this value to `f32`
gives an error of 8.69 × 10⁻¹⁰ m. This exceeds the mass center limit.
A 0.5 m socket offset along a diagonal has a component of √2 / 4 m.
Rounding this component to `f32` gives an error of 6.05 × 10⁻⁹ m.
The assembly clearance test uses a tolerance of 10⁻¹⁰ m.

### Time, gravity and prediction

At 1,048,576 s, the next `f32` value is 0.125 s later. Two successive 60 Hz ticks give the same value. [checkFlightPrecision](../tests/game/precision.crs) puts a maneuver on the second tick. Keep elapsed time, event offsets, script alarms, burn intervals and the times in the flight log in `f64` when you use seconds. The forecast clock has 3,000,000,000 units per second. Rounding 1/60 s to `f32` adds 0.869 ns, more than two clock units. Keep the time of a contact and any cache key that identifies its substep at the precision of the step.

At 2.8 billion m, the spacing is 256 m. At this distance an angular error of 10^-8 rad gives a position error of approximately 28 m. The lateral limit for docking is 0.08 m. Keep orbital elements, gravitational parameters, reference frames, region boundaries, trajectories and relative states in `f64`. At 2,100 m/s the spacing is 0.000244 m/s. An error of half this size gives 10.5 m of displacement in one day at constant velocity. Subtract the two velocities before you round a closing speed for display.

Cinder takes 78,060.834 s to complete one orbit. Use the orbital angular rate in `f64` for the [surface frame](../src/sim/surface_frame.crs). After one billion seconds, rounding the period to whole seconds moves the substellar point by 25.7 km along the equator. Rounding the angular rate to `f32` moves it by 541 m. The [rotation test](../tests/game/cinder.crs) limits the direction error to 1e-8 rad, or 1.5 mm at the equator.

At 82 million m from the centre of a planetary system, the spacing of `f32` is 8 m. The [stellar point tests](../tests/forecast/stellar_pair.crs) must distinguish a 1 m displacement from a centred start. At a separation of 6.4 billion m, one step of an `f32` root near 0.013 moves the target by approximately 6 m. Keep the roots and relative states in `f64`. Use `f32` for the distance that controls the visibility of the chart diamonds.

Keep the [burn meter](../src/sim/burn_meter.crs) velocity sums and target vector in `f64`. At 32,768 m/s the next `f32` value is 0.00390625 m/s higher. A correction of 0.001 m/s on each of ten ticks can give zero change in the sum. The lost 0.010 m/s exceeds the burn controller tolerance of 0.005 m/s.

Keep the path fraction for a maneuver in `f64` until you have the node time. For a uniform 30-day coast, two adjacent `f32` fractions near 0.75 give times 0.154 s apart. This interval contains more than nine ticks. The [encounter search](../src/sim/encounters.crs) compares chord distances to a tolerance of 1 µm. At a range of 100 m the spacing is 7.63 µm.

Keep the [node adjustments](../src/game/node_adjust.crs) and their readings in `f64` until you round the displayed digits. At 2,097,152 s the spacing of `f32` is 0.25 s. A time step of 0.1 s can disappear. At 16,384 m/s the spacing is approximately 0.00195 m/s. Two successive velocity steps of 0.001 m/s can give the same reading.

At a map scale of 0.001 logical pixels per metre, a position 6.4 billion m from the star gives an offset of 6.4 million pixels. The `f32` spacing is 0.5 pixels. This exceeds the 0.1 pixel limit for [projected curves](../src/ui/map_curve.crs). Use `f64` for the projection, the curve and the distance along a line until you calculate the visible dash ends. Store the display velocity and the period for repeated lines in `f32`. The forecast keeps its own velocity and period in `f64`.

The [flyby check](../tests/game/body_pass.crs) requires a distance error below 1 m at a range of approximately 43.5 million m. At this range the spacing of `f32` is 4 m. Keep the curve and the distance in `f64` during the search for closest approach. Round the result for the display.

The [orbit solver](../src/sim/orbit.crs) tests the squared residual against 10^-28 times the squared target. The [numerical integrator](../src/forecast/dop853.crs) uses 5×10^-14 + 5×10^-12 times the state scale. At unit scale, both tolerances are smaller than the `f32` rounding error of up to 2^-24. This requirement also applies to the inputs to the solvers. For a nearly circular orbit, the eccentricity calculation subtracts two vectors of approximately unit length. The axis selection uses a threshold of 10^-12.

Keep the [landing prediction](../src/game/landing.crs) in surface coordinates until you subtract the terrain position or camera position. At 600,000 m, adjacent `f32` coordinates differ by 0.0625 m. Rounding one coordinate can change the gap by 0.03125 m. This exceeds the 0.01 m tolerance in the [foot clearance check](../tests/game/landing_cues.crs). Use the same position, velocity and surface axes as the local flight solver. Use `f32` for the resulting gap, speeds, angles and vertical braking calculation.

### Assembly and contact

At 600,000 m, the spacing is 62.5 mm. The support layer is 0.5 mm. [checkFlightPrecision](../tests/game/precision.crs) lifts the vehicle 1 mm and measures the gap at the engine. The two rounded positions are equal. After subtraction in the local frame, a gap of 0.5 mm has an `f32` spacing below 0.0001 µm. Use `f32` for this gap in `Contact`.

At 16 m in vehicle coordinates, the spacing is 1.91 µm. The contact tolerance is 1 µm and the terrain strike tolerance is 0.2 µm. Keep cylinder dimensions, attachment points, hulls, sweep bounds, poses, surface planes and contact arms in `f64`. At a radius of 1.15 m, rounding changes the radius by 23.8 nm. Half that error exceeds the 10 nm tolerance in the [cone tests](../tests/game/noses.crs). Rounding the cylinder dimensions also failed both [release tests](../tests/game/physics.crs).

Store each adapter radius in a separate `f32`. If you store the difference between 1.5 m and 0.05 m in `f32`, subtraction from 1.5 m gives 0.049999952 m. This value is below the minimum radius. For the contact hull, calculate the ratio of the two radii in `f64`. A ratio of 1/3 rounded to `f32` gives a radius error of 14.9 nm on a 1.5 m base. The [hull support check](../tests/game/contact_budget.crs) uses a tolerance of 0.1 nm.

Keep terrain coordinates, noise interpolation and the final height calculation in `f64`. The noise function adds an offset above 2^21. The spacing there is 0.25 of a lattice cell. At a height of 4,096 m, rounding the interpolated result can move the surface by 0.244 mm. The stored atlas defines the control points. Use the same control points for the collision surface and the visible surface. The change to `f32` atlas cells moved the surface in [checkSlidingMotor](../tests/game/terrain.crs) by 0.125 mm. The test checks the initial gap against the support layer. It then places the motor on the surface and checks the strike tolerance before the first step.

### Mass, motion and loads

A 190,000 N engine at a throttle fraction of 0.00001 and an exhaust speed of 2,600 m/s uses 0.00001218 kg in one tick. At 4,000 kg, the spacing is 0.000244 kg. [checkSmallBurn](../tests/game/precision.crs) checks this loss in a running engine. At 14% fuel, the same pulse uses 0.00000171 kg from a 560 kg fuel compartment. The spacing there is 0.000061 kg. Keep the fuel mass, total propellant mass, both flow rates, vehicle mass, effective exhaust speed and burn prediction in `f64`. A thrust sum of 100,000,000 N has a spacing of 8 N. A 1 N engine can disappear from that sum. The [booster test](../tests/game/stage_clock.crs) checks the propellant mass in the last tick to within 10^-10 kg. Use the available mass to calculate the mean thrust for that tick.

Keep mass moments, forces, torques, accelerations and integrated state in `f64`. For example, at 100 m from the origin, the parallel axis term per unit mass is 10,000 m². Its spacing is 0.000977 m². A cylinder with radius 0.05 m has axial inertia per unit mass of 0.00125 m². Subtraction of the parallel axis term can lose a large fraction of that inertia. The release tests require relative linear and angular momentum errors below 10^-10.

Keep the forces and moments on a docked structure in `f64`. The [loop solver](../src/native/dock_loops.crs) uses a relative limit of 10^-20 on the squared residual. For unit input, this requires a residual of at most 10^-10. Two opposing unit loads with a difference of 10^-9 can cancel completely in `f32`.

Keep joint motion and contact impulses in `f64`. An angle of 1 rad has a spacing of 1.19×10^-7 rad. The elastic solver tests corrections against 10^-8 rad. The support solver tests the impulse error against mass times 10^-10 m/s. This test includes tire slip and brake reaction. At an accumulated wheel angle of 2^20 rad, a step of 1/60 rad can disappear.

Compare the calculated load with the declared `f32` rating in `f64`. At 500,000 N, an overload of 0.001 N rounds to the rating. [checkFlightPrecision](../tests/game/precision.crs) requires the mount to break. At the part API, multiply the rating by ten in `f64` before you compare it with the spring rate. The [excess strain fixture](../tests/rejected-parts/strain/excess.crs) gives a rating of `0.1f32` and a spring rate of one. Their exact ratio exceeds 0.1. Multiplication in `f32` rounds the product to one.

### Attitude and control

Rounding the fine control fraction of 0.1 changes it by 1.49×10^-9. The [control test](../tests/game/precision.crs) permits 10^-10. Keep the scaled command, attitude basis, angular rates and servo state in `f64`. The [actuator tests](../tests/game/actuators.crs) check the normalized servo command to 10^-12. The [jet mixer](../src/sim/jet_mix.crs) tests the determinant relative to the cube of the force scale at 10^-10. In a matrix with two nearly parallel columns, rounding 1 + 10^-9 to one can change a nonzero determinant to zero.

[checkMeeting](../tests/game/rendezvous.crs) launches two Surveyors one orbital period and one tick apart. Calculate the expected lead from the launch interval and the orbit of the second vehicle. Compare the relative position vectors within 0.01 m. The original tank model gave 17.750198 m. In precision tests with that model and one worker, the range was 17.753722 m. In `pointNose`, conversion of the local direction and transverse length to `f32` gave 36.325516 m. Use of `f32` for only the angle calculation gave 46.445460 m. Both changes together gave 21.296226 m. Keep the local direction, transverse length and angle calculation in `f64`. Convert the resulting angle to `f32` for the steering gain.

The flight raster uses the [RCS mesh](../src/render/rcs.crs). Keep the outlet radius factor of 0.32 in `f64` until you calculate the rim vertices. With this factor, the initial Surveyor range was 17.753722 m. Rounding only the factor to `f32` changed the range to 24.051410 m. For example, a rim coordinate of 1.32 rounds to 1.32000005 in `f32`. If you round the factor first, the coordinate rounds to 1.31999993. Use `f32` for particle sizes.

### Stock ascent replay

Use [checkPresetSteps](../tests/game/controllers.crs) with the stock controller and the flight raster. Check that the controller releases each stage on the first callback after fuel depletion. Check that the engine stops on the first callback after the vehicle reaches a closed orbit with a periapsis above 80 km. The apoapsis must be below 110 km. See the [flight results](aerodynamic-flight.md#flight-results-with-one-force-calculation-per-tick) for a sample run.

The table gives results for the original tank model with a damping ratio of 0.1 and one worker. Each row changes one input or calculation from the reference run. For an input, round it to `f32` and convert it back before use.

| Change | Core separation tick | Cutoff tick | Apoapsis (m) |
| --- | ---: | ---: | ---: |
| Reference | 6039 | 14178 | 92627.672 |
| Gimbal limit, 0.085 rad | 6037 | 14177 | 92650.640 |
| Beam damping ratio, 0.1 | 6032 | 14175 | 92681.488 |
| Servo speed, 1.8 rad/s | 6039 | 14178 | 92627.672 |
| Sea level density, 1.2 kg/m³ | 6032 | 14175 | 92681.448 |
| Exponential in the density calculation | 6031 | 14175 | 92683.288 |
| Complete density calculation | 6036 | 14176 | 92664.024 |

These results measure sensitivity to rounding in this replay. Keep the gimbal limit, beam damping ratio, sea level density and density calculation in `f64`. Use `f32` for servo speed and the final density sample.

## Storage measurements

These are Crust `sizeof` results in bytes for the Linux x86-64 build. The atlas has 396,294 cells.

| Record | Before | After |
| --- | ---: | ---: |
| Part | 856 | 736 |
| Blueprint | 272 | 168 |
| GroundPoint | 56 | 48 |
| Atlas | 12,681,416 | 6,340,708 |

Use `f32` for panel ratings, projections, disc geometry, light levels
and the HUD. Use the flight clock and orbit precision for the surface
frame, ephemeris and rotation phase. At 216,000 J, the spacing between
`f32` values is 0.015625 J. One tick of a 10 W load uses 0.166667 J.
Rounding each subtraction to 0.171875 J would increase demand by
3.125 percent. Keep the energy integral and stored charge in `f64`.
See [solar power](solar-power.md#precision-limits) for phase tests.

The [mission format](development.md) stores the part and pilot data in version `APSMIS29`. The [vehicle file format](vehicle-files.md) uses one byte for the tank mixture.
