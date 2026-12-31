<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal protection and heat management

This is a proposal. See [heat during flight](flight-heat.md) for the current model.

## Flight audit

The player must be able to select a return path, size a shield and keep it
between the vehicle and the airflow. Two faults affect that decision.

1. **The capsule turns over during retrograde hold.** In the [entry
   test](../benchmarks/entry.crs), start at 2.95 km/s with a 20 km
   periapsis and the stock shield. At 70 s the pod still receives 0 W
   from the air. At 75 s it receives 2.15 MW. At 80 s the nose points
   within 12 degrees of the velocity vector. Retrograde hold stays on.
   The pod lands at tick 13,564. Its peak is 454.8 K. The test permits
   a rise of less than 30 K. In a control run with the earlier SAS
   response, the same pod stays at 290 K and lands at tick 15,710.
   The [turn controller](../src/sim/turn.crs) limits the target rate
   and corrects the rate error. Its [torque estimate](../src/sim/actuators.crs)
   includes engine torque and omits the aerodynamic moment. Measure
   the air moment, requested torque and available torque through the
   turn. Test compensation for the air moment within actuator limits.
   Retain the check for oscillation on long rockets.
2. **Heat damage to a child can remove the power demand of the parent.**
   Use the [hot parachute test](../tests/game/heat.crs). Before failure,
   the pod has 216 kJ and draws 10 W. When the pack fails,
   [mount separation](../src/sim/staging.crs) marks both ends as damaged.
   The [circuit](../src/sim/electric.crs) skips the pod. It reports 0 J
   and 0 W, so the blackout condition is false. A reload gives the same
   readings. Keep damage to a mount separate from failure of equipment.
   Require the intact pod to retain its charge, consume 10 W and lose
   control at battery depletion.

On the same flight build, the bare pod reaches 758.3 K at 2.08 km/s.
At 2.95 km/s it fails at 52.417 s. Reload and 2× warp give the same
failure tick. Keep these cases and the two shallow passes as controls.
Repair the two faults before changes to heat limits.

The [pressure raster](../src/aero/native/facets.crs) already identifies
the exposed part, position, normal and local velocity. The
[reduction](../src/aero/pressure.crs) adds all heat on a part into one
value. A small hot nose thus shares its energy with the full skin.
All ordinary parts have the same 1,100 K limit. The only stock shield
has a diameter of 2.24 m, a mass of 220 kg and a limit of 1,800 K.
Each part cools independently in air and in vacuum.

## First flight trial

Use the 2 m pod, the shield, a separator and a parachute. Run the normal
assembly, staging, guidance, pressure, mass, save and display code.
Compare three configurations on the same initial path.

| Configuration | Intended use | Cost or risk |
| --- | --- | --- |
| Bare pod | Return from low orbit | Exposed surface can fail on a fast return |
| Reusable plate | Repeated shallow passes | Permanent dry mass and a limit on peak temperature |
| Coated plate | Fast direct return | Extra launch mass and a finite coating |

Start with the reusable plate. Add one coated variant for the trial.
Use the same outline. In the assembly bay show total mass and coating
mass. Keep the choice discrete. If the trial passes, use the standard
1, 2, 3 and 4 m stack sizes. Scale the overhang and coating mass with
diameter and face area respectively. Test the probe, pod, cabin and
bridge. A side tank outside the outline must remain exposed.

### Heat input and storage

* Use one pressure pass per physical tick. Assign each visible span to
  the base, wall or nose of the part from its local surface geometry.
  Use the part frame for tilted and inverted parts. Define the regions
  when the part mesh is built. Keep one skin for a part without distinct
  regions. Compare the sum of the inputs with the original heat load.
* Define heat capacity, maximum temperature and coating properties in
  the part blueprint. Validate them when the catalogue loads. Keep
  one limit per part in the first trial. Divide the skin capacity by
  surface area. Keep one core. Use f32 for thermal calculations.
* For passive cooling, use the capacity-weighted mean of the skin
  temperatures and the core temperature in the current two-temperature
  solution. Give each zone a share of the core conductance proportional
  to its capacity. Let C be total skin capacity, G the total conductance
  to the core and τ the lateral transfer time. Multiply each difference
  from the mean by exp(−t × (1/240 + G/C + 1/τ)). Add the new mean.
  The weighted differences sum to zero. This preserves energy during
  exchange and permits one update per coast interval. Start with τ = 10 s.
* For a coated face, limit the energy removed to the least of the
  incident aerodynamic energy, the energy above the coating threshold
  and the remaining coating mass times the energy per kilogram. Apply
  all excess energy to the face on the same tick. The dry plate remains
  in place until it fails. Use 950 K and 3 MJ/kg as trial values.
  Sunlight alone cannot consume coating.
* Apply the mass change once with the other mass changes after motion.
  Update the center of mass and inertia. Exclude coating from engine
  feed and fuel readings. Keep the remaining mass with the part through
  staging, docking and reload. Check the mass after a cold coast too.
  Persist coating even if the temperature has returned to 290 K.

### Player feedback

Use the existing **F5 SHIP** pane. Show the part and region with the
least relative margin, temperature and limit, trend in K/s and coating
remaining. Mark the part on the vehicle when the player points to the
reading. Give the first warning and first failure a part identifier,
region and cause in **F3 LOG**. Distinguish air heating, propulsion and
stellar heating. Use the same readings for flight scripts. Send a
generic event with the part identifier on a warning, coating depletion
or failure. Retain the normal callback order.

Keep the map forecast boundary at atmospheric entry. For a selected
entry, show predicted airspeed and flight path angle at that boundary.
A landing or skip prediction requires a separate flight replay with
a specified attitude and control policy.

### Acceptance tests

The [earlier experiment](thermal-experiment.md#surface-temperatures)
used a fixed angle and a different shield and cooling law. These results
justify the flight trial. They cannot set production part limits.

* At 2.95 km/s nose first, the experiment gave 1,006 K with a single
  skin and 1,270 K with three zones and 10 s transfer. Check that a
  wrong attitude can cause failure while a protected return succeeds.
  Keep the slow bare return safe. Test free rotation as well as SAS.
* At 4.2 km/s the 20 kg coating ran out and the shield failed. With
  140 kg the shield retained 40.73 kg. Test depletion within one tick,
  two shields on the same vehicle, a second pass after cooling, and a
  save just before depletion. Keep the same failure order across reload,
  physical warp and a change of focus. Compare mass loss with a reference
  that uses eight thermal steps per tick. Allow 0.1 kg error.
* Compare median and P95 tick time with the same flight and worker count.
  Include pressure reduction. Test 15 and 256 parts and a breakup into
  1,000 pieces. Reject a second raster pass, allocation per tick or
  more than 10% extra P95 time for the complete atmospheric tick.
  Check that a cold fleet of 100 vessels can still take a million-tick
  coast in one request. Measure the extra thermal cost against a 1 ms
  budget per request on eight workers.

## Sustained heat and cooling

Keep the [uniform stellar model](star-heat.md). It uses the same
planetary shadows as power. The nine replays on eight workers gave
a maximum error of 0.0281 K or less at live endpoints. The largest
failure time error was 19 ticks. Retain the 0.25 K and one-second
limits. Keep the first electrical event ahead of heat damage on a tie.

The separate [orbital experiment](thermal-experiment.md) failed its
peak test at Flint apoapsis. With grouped rotations, the peak was
0.018524 K below the 60 Hz reference. The solver missed a limit
0.005 K below that reference. With the same inputs and short rotation
steps, the error was +0.001221 K. Shorter light intervals alone did
not remove the error. Before using grouped rotations for a thermal
stop, bound the accumulated error from earlier groups.

Test a long engine burn before adding radiators. The stock Vector
produces 1.482 MW of core heat at full thrust. With a cold start,
no air or stellar input and ample fuel, the current equations give
about 557 K after 120 s and 954 K at equilibrium. The failure limit
is 1,100 K. There is little benefit to a radiator on that flight.

For a second trial, compare a sustained burn close to the star with
a sequence of shorter burns. Measure the effect of a thermal link
between the engine and its parent. Try a passive radiator on that
parent only if it changes the safe burn duration. Require a clear
trade between mass, cooling time and throttle. Test heat transfer
after cutoff and after separation. A hot neighbour can heat a cold
part past its limit during a coast. Bound the peak inside the interval
and locate the first crossing before the clock advances. An endpoint
check alone is insufficient. Verify against 60 Hz replay and repeat
the fleet cost test before extending conduction to the whole vehicle.
