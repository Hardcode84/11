<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight test of the pressure mesh

Run `make bench-aero`. Read the results from "Wind trials" through
"Wind trials complete".

The [replay](../experiments/aero/replay.crs) uses the mission scheduler,
the flight controller, the structural solver and the contact solver.
The game uses the [pressure mesh](../src/aero/native/flight_host.crs).
The [reference model](../experiments/aero/default.crs) with a fixed
area per part is available in the benchmark. In the tables below,
"Reference" identifies that model.

## Surface data in flight

Build the [surface catalog](../src/aero/native/catalog.crs) when the
part definitions load. Store the triangles and vertex arrays once.
Each flight keeps a reference to the same catalog. Allocate the
projection plan, images and load arrays on the first step in air.
Keep these arrays separate for each flight. Reuse the storage for
the next projection. Release the storage with the flight.

Use the same catalog for a new launch, a retry, a restored flight
and each side of a released docking port. Save the part and body
states. Rebuild the working arrays from those states. If a memory
allocation or a task fails, return the error to the simulation
caller before integration.

Run the [launch check](../tests/game/pressure.crs) at 150 m/s and
1 km altitude. The axial drag area must stay at 1.425836 m² after
a load and a retry. The [port check](../tests/game/port_stack.crs)
measures both sections before and after a load and a change of focus.
The upper and lower areas are 0.724614 m² and 1.540789 m².

## Calculate the loads

1. Prepare gravity, thrust and control loads for each active body.
   Calculate the air load once at the start of the physics tick.
   Skip this calculation in a vacuum. Apply the impulse before the
   first contact search. After a separation or a contact, use the new
   motion for the next search. Calculate the next air load on the next tick.
2. Use the velocity of the center of mass in body coordinates for the
   projection direction. Project each body separately. Use the world
   part index for each surface of an assembly. Exclude the open canopy
   mesh. Use the [separate part test](aerodynamic-debris.md) for
   the impulse limit and the smaller images after separation.
3. At the center of each visible span, calculate the velocity of the
   surface. Include body rotation, the linear velocity of the flexible
   mount and its angular velocity about the displaced part center.
   Use the [four-lane mesh pass](aerodynamic-simd.md) and single precision
   for the air calculation. Calculate [atmospheric density](precision.md)
   in `f64` and convert it to `f32` before the mesh pass. Convert part
   forces and moments to `f64` for the flight solver.
4. Let V be the speed of the center of mass, v the local velocity,
   n the unit normal toward the upstream side and A the projected
   span area. Use the following force in the [trial](../src/aero/wind.crs).

       F = -density * V * A * (C * max(0, v dot n) * n + 0.065 * v)
       M = V / 340
       C = 0.18 * (1 + 0.14 * M² / (M² + 4 * (M² - 1)²))

   The coefficients are game parameters. With a normal force alone,
   a scale of 0.43 gave the correct axial drag within 1%. It also
   reduced the height after steering by 5.5%. The second force term
   acts along the local flow. It permits a smaller normal force.
5. At zero translation, omit the projection. At all speeds, use the
   velocity relative to the center of mass for additional damping.
   Limit the force so that it cannot add energy at the part center.
   Use the speed at the rim for angular damping. Apply the fin side
   force along the deflected fin normal. Apply the canopy force once
   at its mount. Calculate the effective area as given below.
6. Sum the moment of each span about the body center of mass. Transfer
   the sum to the nominal part center. Add the offset moment of the
   local damping, fin and canopy forces. The structural solver then
   gets the force and torque on each part.

The projection gives one visibility direction per body. A rotation
can change the local force without exposing a hidden surface.
The test excludes wake recovery and shielding between separate bodies.

## Parachute load

Use the [velocity at the mount](../src/aero/wind.crs) in the frame of the
vehicle. Include the velocity of the vehicle through the air, the rotation
about the center of mass and the vibration of the mount. Let v be this
velocity in m/s and V its magnitude. For each open parachute, use the
time t in seconds since deployment.

    u = min(t / 3, 1)
    spread = u² (3 − 2u)
    effective area = 1200 m² × spread² / (1 + (V / 14)²)
    force = −0.5 × air density × V × effective area × v

At the same speed, the load after 1.5 s is one quarter of the load
after 3 s. At 14 m/s, the effective area after 3 s is 600 m². The
speed term limits the load during a fast descent. The moment arm
extends from the center of mass to the displaced mount.

The [canopy model](../src/render/canopy.crs) shows the change in
effective area. Its dimensions are for display. The lines extend
over 0.9 s. The canopy tilts with the flow during descent. Side
mounts spread the canopies apart. These angles have no effect on
the force. The flight solver excludes the fabric and lines from
the pressure raster. It uses no separate mass for the canopy.

## Flight results with one force calculation per tick

Run the [wind trials](../experiments/aero/replay.crs) with eight workers.
The reference model uses the analytic drag calculation. The game uses
the mesh at 304². Both rockets reached orbit with all mounts intact.

| Measurement | Reference | Mesh |
| --- | ---: | ---: |
| Height at 60 s, m | 20,226.75 | 20,056.55 |
| Booster separation, tick | 3,523 | 3,523 |
| Lower stage separation, tick | 5,736 | 6,034 |
| Cutoff, tick | 14,049 | 14,175 |
| Fuel at cutoff, kg | 1,781.146 | 1,772.447 |
| Periapsis, m | 80,006.68 | 80,002.85 |
| Apoapsis, m | 93,551.14 | 92,679.30 |
| Peak mount load, kN | 206.20 | 202.08 |

At a transverse speed of 900 m/s, the rocket split into four bodies
with the reference model and six with the mesh. The 304² and 1,024²
runs each used one pressure projection in the breakup tick.
Both recorded the failure of part 14. See the [debris tests](aerodynamic-debris.md)
for pressure checks after separation.

## Earlier calibration results

Use the [calibration limits](aerodynamic-calibration.md) and the
standard ascent controller. Advance 18,000 ticks at 60 Hz. Both
rockets reached orbit with all mounts intact. Repeat the flight
checks with one worker and eight workers. All reported flight values
agreed at the displayed precision. Exclude wall times from this check.

| Measurement | Reference | Mesh |
| --- | ---: | ---: |
| Axial drag area at 150 m/s, m² | 1.470 | 1.426 |
| Height at 60 s, m | 20,227.07 | 20,056.91 |
| Booster separation, tick | 3,523 | 3,523 |
| Lower stage separation, tick | 5,736 | 6,039 |
| Cutoff, tick | 14,049 | 14,178 |
| Fuel at cutoff, kg | 1,781.083 | 1,772.351 |
| Periapsis, m | 80,007.92 | 80,015.39 |
| Apoapsis, m | 93,548.24 | 92,627.66 |
| Peak mount load, kN | 206.25 | 200.75 |

Disable guidance for the steering test. Apply full pitch for six ticks
at 30 s. The pitch rate changed from 0.041980 to 0.041969 rad/s.
At 55 s, the height changed from 16,829.06 to 16,764.07 m.
The speed changed from 702.408 to 698.003 m/s.

Start the [tumble](../experiments/aero/wind_checks.crs) with zero
translation. Remove gravity and check the sign of the aerodynamic
power on each of 120 steps. The remaining kinetic energy was 99.872%
with the reference model and 99.252% with the mesh. In the recovery test,
the tank speed changed from 6.068 to 6.064 m/s before contact.
Both bodies landed intact. All three canopies collapsed.

## Damage in the earlier calibration

Use a mixed vehicle with a side tank, a cone, a radial port and four
fins. Apply rotation and flex. Test 37 directions and five speeds
from 250 to 1,250 m/s. The mesh predicted breakup in 120 of 185 states.
The 304² and 1,024² budgets gave the same failed mounts in all states.
Relative to the reference model, 39 survival results and 112 sets of failed
mounts changed. Each change in survival was an additional breakup.
Both grids gave the same overload component for every failed mount.

| Speed at 1 km, m/s | Dynamic pressure, kPa | Additional breakups out of 37 |
| ---: | ---: | ---: |
| 250 | 32.15 | 0 |
| 500 | 128.61 | 17 |
| 750 | 289.37 | 8 |
| 1,000 | 514.44 | 8 |
| 1,250 | 803.82 | 6 |

For each additional breakup, count the first failed mount in the
structural check. This check visits the parts in reverse index order.
Several mounts can fail at the same instant. Bending at tank 3
accounted for 21 cases. Shear at side tank 5 accounted for 13.
Cone 6 had four shear overloads and one axial overload. The reference model
assigns a fixed drag area to a tank. The mesh uses the visible
surface and applies the load at the center of each visible span.

Keep the current mount strengths for the trial. The standard rocket
survived ascent and atmospheric entry with both calculations. The
first additional breakups in the sweep occurred at 128.61 kPa.
This is the lowest sampled pressure with a change in survival.
The pressure at failure also depends on the vehicle and its attitude.

| Maximum dynamic pressure, kPa | Reference | Mesh |
| --- | ---: | ---: |
| Ascent | 33.172 | 32.819 |
| Entry to 100 m above terrain | 128.190 | 51.056 |

For the [entry test](../experiments/aero/envelope.crs), hold
retrograde for 20 s after the ascent replay. Apply full thrust for
11 s. Cut thrust and release the hold. Advance to the predicted
entry tick. Check that the upper stage retains all its parts until
the surface impact tick. In the mesh test, the height above the
reference sphere was 1,163 m at 99.5 m above terrain. Use terrain
clearance for the end of the entry measurement.

One additional mount failed at 256². Repeat the state at 80° pitch,
54° azimuth and 500 m/s. Check the maximum load ratio of part 2 and
advance one full tick.

| Pixel budget | Load relative to limit | Bodies after one tick |
| ---: | ---: | ---: |
| 256² | 100.200% | 3 |
| 304² | 98.762% | 2 |
| 512² | 99.501% | 2 |
| 1,024² | 99.248% | 2 |
| 2,048² | 99.496% | 2 |

In a separate test, give the standard rocket a transverse speed of
900 m/s. The reference model produced five bodies. Both mesh runs produced
nine bodies. The recorded failure changed from part 5 to part 14.

## Cost of flex

The first powered test at 512² took approximately 50 ms per tick
on the straight stack. A displacement of 16 micrometers prevented
the exact joint test from removing internal caps. The raster had
394,022 triangles and no shared projections.

For a cylindrical section of radius r and a budget of N² pixels,
use a distance limit of r / (2 N). Remove two matching ends only
when their centers and rim displacement fit this limit. For repeated
sections, allow half this distance for a shared orientation and half
for alignment across raster rows. Compare each copy with the common
orientation and row. Keep its own depth, part index and local velocity.

The 1,001 placements used eight projections. Compare the forces at
ticks 60 and 110 with a second pass that uses the original geometry
at the same resolution. Divide the sum of force differences by the
sum of reference force magnitudes. The errors were below 0.00001%
and 0.019%. Both tests gave the same survival result. In the short
steering test, 320² took 1.05 ms at the 95th percentile.
The 304² budget kept the same damage results with less work.

## Complete tick times

Use a Threadripper PRO 7995WX, CPUs 48–55, eight workers, Crust
`c67f293` and LLVM at `-O3`. Use a nominal budget of 304² pixels.
Adjust the width and height to the aspect ratio of each projection.
Measure one call to `flightBatch` with a limit of one tick.
Include scripts, forces, structural response, contacts and staging.
Exclude vehicle assembly, catalog construction, rendering and exhaust
particles.

For each model, launch the 1,000-part stack 100 times. Omit the
first ten ticks of each launch. Measure 50 ticks with no steering
input and 50 ticks with full pitch. The table also gives the results
for the separate 18,000-tick ascent of the standard rocket.

| Test | Model | Median, µs | 95th percentile, µs | Maximum, µs |
| --- | --- | ---: | ---: | ---: |
| Standard ascent | Reference | 8 | 104 | 1,071 |
| Standard ascent | Mesh | 379 | 592 | 1,543 |
| Straight stack | Reference | 288 | 306 | 470 |
| Straight stack | Mesh | 644 | 667 | 806 |
| Steering stack | Reference | 287 | 306 | 464 |
| Steering stack | Mesh | 865 | 892 | 1,054 |

The booster and lower stage release ticks took 53 and 34 µs in the
reference run and 622 and 598 µs in the trial. No measured tick exceeded
the 16.67 ms interval. Both stack tests met the
[1 ms target](vehicle-physics.md#timing-experiment-and-decision)
at the 95th percentile.

In the full suite with the debris tests, the straight stack took
669 µs and the steering stack took 1,061 µs at the 95th percentile.
A separate replay gave 669 µs and 891 µs. The steering result can
exceed the 1 ms target. Both runs completed each tick within 16.67 ms.

The stack test covers repeated axial sections and one pitch input.
See the [debris test](aerodynamic-debris.md) for the cost of the
release tick and the next 60 ticks after breakup.

## Rendered flight check

Run the launch with the Vulkan renderer and one simulation tick per
frame. Use a 1,280 × 800 X11 display, software Vulkan (llvmpipe),
16 logical CPUs and a 60 Hz frame limit. Start with the four-booster
vehicle from the display test. Omit the first 20 frames. Use the
interval between successive frames after presentation. Measure the
simulation separately with the exhaust calculation active.

| Model | Median frame, ms | Median simulation, ms | Simulation at the 95th percentile, ms |
| --- | ---: | ---: | ---: |
| Reference | 16.67 | 0.075 | 0.097 |
| Pressure mesh | 16.67 | 0.600 | 0.777 |

Repeat with the [crossing launch](aerodynamic-debris.md#breakup-with-a-second-flight).
Measure the first 32 frames after separation. With 100 parts the
median frame took 16.69 ms. With 1,000 parts it took 29.23 ms.
The first 1,000-part frame took 44.34 ms. The processor ran both
the simulation and the Vulkan driver in this test.

## Rolling contact

For the [released tank](../tests/game/rolling.crs), use the rolling
resistance arm as the precession distance limit. The previous limit
used half the arm. It consumed the contact budget at tick 172 and
the tank rose 0.54 m from the surface. With the new limit, the
absolute clearance stayed below 0.18 mm. At 60 Hz the tank lost
900.718 J/kg in ten seconds. The final spin was 16.7574 rad/s.
At 240 Hz the loss was 900.739 J/kg and the spin was 16.7563 rad/s.
