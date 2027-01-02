<!-- SPDX-License-Identifier: Apache-2.0 -->

# Aerodynamic loads in flight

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

Use the [launch check](../tests/game/pressure.crs) to compare the axial drag area before and after a load or retry.
Repeat the [port check](../tests/game/port_stack.crs) for both sections after a load and a change of focus.

## Pressure shapes

Use a closed cylinder with 32 sides for each stack separator. Use a
second closed cylinder for the frame around one or more engines.
Its radius is 0.06 m larger than the base radius. Its ends are at the
base and the top of the separator. Apply the load and heat from both
cylinders to the separator. Remove the second cylinder when the joint
opens. Use a closed box for a side decoupler. The two styles of each
decoupler have the same pressure shape.

In the [crosswind tests](../tests/game/pressure.crs), check the load on the separator.
The frame must protect the engines from aerodynamic heat while the joint is closed.
Check engine exposure again after release. Test a single engine and a cluster.

Use the part meshes for the other pressure surfaces. The tank,
adapter, capsule and nose models include end faces. The docking
target fills the gaps between the rings of the port. The engine
nozzles have open outlets. Use the current positions of the bells,
landing gear and panels. Keep the gaps between separate components.
Use the separate parachute load for the open canopy.

## Calculate the loads

1. Prepare gravity, thrust and control loads for each active body.
   Calculate the air load once at the start of the physics tick.
   Skip this calculation in a vacuum. Apply the impulse before the
   first contact search. After a separation or a contact, use the new
   motion for the next search. Calculate the next air load on the next tick.
2. Use the velocity of the center of mass in body coordinates for the
   projection direction. Project each body separately. Use the world
   part index for each surface of an assembly. Exclude the open canopy
   mesh. Use the [separate part test](research/aerodynamic-debris.md) for
   the impulse limit and the smaller images after separation.
3. At the center of each visible span, calculate the velocity of the
   surface. Include body rotation, the linear velocity of the flexible
   mount and its angular velocity about the displaced part center.
   Use the [four-lane mesh pass](research/aerodynamic-simd.md) and single precision
   for the air calculation. Calculate [atmospheric density](precision.md)
   in `f64` and convert it to `f32` before the mesh pass. Convert part
   forces and moments to `f64` for the flight solver.
4. Let V be the speed of the center of mass, v the local velocity,
   n the unit normal toward the upstream side and A the projected
   span area. Use the following force in the [pressure model](../src/aero/wind.crs).

       F = -density * V * A * (C * max(0, v dot n) * n + 0.065 * v)
       M = V / 340
       C = 0.18 * (1 + 0.14 * M² / (M² + 4 * (M² - 1)²))

   The coefficients are game parameters. The term along the local flow
   permits a smaller normal force for the same axial drag. This reduces
   the change in pitch response during a turn.
5. At zero translation, omit the projection. For a moving body, use
   the [projection limits](#projection-limits). At all speeds, use the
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
Only the nearest surface along each projection ray receives the load.
This model omits wake recovery. A single depth image gives no flow
information behind the first surface. Separate bodies have separate images
and cannot shield each other.

## Projection limits

Apply the same limits to powered vehicles, coasting vehicles and
detached parts. Use air density ρ in kg/m³ and speed V in m/s.

    dynamic pressure = 0.5 × ρ × V²
    maximum heat flux at this speed = 0.0007 × √ρ × V³

Check the center of mass first. Use the full load if the dynamic
pressure is at least 2 Pa or the estimated heat flux is at least
1 W/m². Otherwise, check each part. Include the motion of the mount
from rotation and flex. To estimate the speed at the surface, add
the angular speed of the part times its hull diameter. Include the
length of the interstage frame in this distance.

Use the highest speed estimate for the full body. If the estimated
heat flux reaches 1 W/m², use the full load. At lower heat flux,
skip projection at or below 1 Pa. Between 1 and 2 Pa, increase the
pressure load smoothly. At 1.5 Pa, apply half the calculated force
and torque. Apply the full heat input whenever the mesh is active.

When the [speed check](../src/aero/wind.crs) skips the mesh, set the
pressure load and aerodynamic heat input to zero for this tick.
Continue to apply fin loads, parachute loads and local damping.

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

For a radial pack, use half this area. At a constant speed, the load
after 1.5 s is one quarter of the load after 3 s. At 14 m/s, the
effective area after 3 s is 600 m² for a top pack and 300 m² for a
radial pack. The speed term limits the load during a fast descent.
The moment arm extends from the center of mass to the displaced mount.

The [canopy model](../src/render/canopy.crs) shows the change in
effective area. Its dimensions are for display. The lines extend
over 0.9 s. The canopy tilts with the flow during descent. Side
mounts spread the canopies apart. These angles have no effect on
the force. The flight solver excludes the fabric and lines from
the pressure raster. It uses no separate mass for the canopy.

Count [surface support](../src/sim/contact.crs) once per physics tick.
The surface must carry a load and remain in contact at the end of the
tick. A load from another vehicle alone cannot start the timer. Reset
the timer when the vehicle loses support. At release, remove the load
immediately. The [collapse animation](../src/render/canopy.crs) changes
the camera framing and the fabric geometry only.

## Detached parts

Use one [task per isolated part](../src/aero/native/loose.crs).
Keep all surfaces of that part in one image. At breakup, give each
fragment the motion at separation. Project it on the next tick.

For a body with one part, [limit the air impulse](../src/aero/wind.crs)
for translation and rotation together. A long array can have a large
moment about its mount and a small moment of inertia. A limit on the
linear impulse alone can let the array gain energy on each step.

Use body coordinates. Let F be the air force and T the air moment
about the centre of mass. Let v be the velocity relative to the air,
ω the angular velocity, m the mass, I the inertia tensor and h the
step duration. Calculate two quantities.

- D = −(v · F + ω · T) is the rate of energy loss.
- Q = |F|² / m + T · (I⁻¹ T) includes linear and angular acceleration.

If D is zero or negative, apply no air impulse. Otherwise, set
s = D / (D + h Q). For positive linear momentum P = m |v|, also
limit s to P / (P + h |F|). Multiply the force and moment by s.
For a single impulse at the initial attitude, the change in kinetic
energy is −h s D + (h s)² Q / 2. Thus the impulse can only remove
energy. For pure quadratic drag opposite the velocity with zero
moment, this gives the exact speed at the end of the step.

## Verification

Run `make bench-aero` with the same vehicle, controls and worker count for each model.
For a change to the pressure mesh, repeat the [calibration](research/aerodynamic-calibration.md).

- Compare axial drag area at 150 m/s within 5% of the control. Check for an increase at Mach one.
  A cone on a side tank must reduce drag.
- Check stage order, mount survival and the [orbit limits](../tests/game/orbit.crs).
  Compare fuel reserve within 2% and cutoff time within 1% of the control.
- With fixed controls, check the pitch direction. Compare height and speed at 55 s within 2%.
  Check damping after release.
- Record changes to mount failures. Repeat the load calculation on a finer grid at the same flight state.
  Measure the [complete tick](vehicle-physics.md#timing-experiment-and-decision).

See the [pressure trials](research/pressure-trials.md) for the comparison with a fixed area per part.
