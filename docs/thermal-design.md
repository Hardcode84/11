<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal protection and heat management

See [heat during flight](flight-heat.md) for the current model and the shield trials. This document also describes proposed tests and controls.

## Flight audit

The player must be able to select a return path, size a shield and keep it
between the vehicle and the airflow. The flight tests
identified two faults. Both have regression tests.

1. **Retrograde hold.** In the [entry test](../benchmarks/entry.crs)
   at 2.95 km/s and a 20 km periapsis, the capsule turned over with
   retrograde hold on. At 75 s the exposed pod received 2.15 MW.
   It reached 454.8 K. The [turn controller](../src/sim/turn.crs)
   now corrects the rate error faster. The pod stays at 290 K. See the
   [flight results](flight-heat.md#flight-checks).
2. **Electrical supply.** A failed parachute mount disconnected the
   battery and removed the 10 W load of the pod. This allowed control
   with no electrical supply. The [mount model](../src/sim/staging.crs)
   now distinguishes a broken connection from a damaged part. The
   [hot parachute tests](../tests/game/heat.crs) check the remaining
   charge, the load after a reload and loss of control at depletion.

The [pressure raster](../src/aero/native/facets.crs) already identifies
the exposed part, position, normal and local velocity. The
[reduction](../src/aero/pressure.crs) distributes the input between
the [regions in the part definition](parts.md#surface-heating).
The stock command modules have separate base, wall and nose regions.
The default limit is 1,100 K. Stock shields fit four stack diameters.
The reusable plates have a limit of 1,800 K. The coated plates have
a limit of 1,250 K.
Parts exchange heat through [mounts and ports](flight-heat.md#cooling-and-failure) in air and in vacuum.

## First flight trial

Use the 2 m pod, the shield, a separator and a parachute. Run the normal
assembly, staging, guidance, pressure, mass, save and display code.
Compare three configurations on the same initial path.

| Configuration | Intended use | Cost or risk |
| --- | --- | --- |
| Bare pod | Return from low orbit | Exposed surface can fail on a fast return |
| Reusable plate | Repeated shallow passes | Permanent dry mass and a limit on peak temperature |
| Coated plate | Fast direct return | Extra launch mass and a finite coating |

All four [shield options](player-guide.md#select-a-heat-shield) use the
same outline for a given stack diameter. The assembly bay shows total
mass and coating mass. The overhang scales with diameter. Coating
mass scales with face area. The [size tests](../tests/game/ablation.crs)
use the probe, pod, cabin and bridge. A side tank outside the outline
must remain exposed.

### Heat input and storage

* Keep the [regional skin model](flight-heat.md#cooling-and-failure)
  and its single pressure pass. Divide the coated face into a center disc and rim sectors.
  Test the heat load for tilted and inverted parts.
* Define heat capacity, maximum temperature and coating properties in
  the part blueprint. Validate them when the catalogue loads. Keep
  one limit per part in the first trial. Use f32 for thermal calculations.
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

The [flight display](player-guide.md#heat-during-flight) shows the
critical region, temperature, limit and trend on **F5 SHIP**.
**HEAT** and **COAT** show the surface temperatures and the remaining
coating on the vehicle. **F3 LOG** records the part, region and heat
source. The [display tests](../tests/game/thermal_display.crs) check
the controls, part selection and event history after a reload.

For script access, use the same readings. Send a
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

See the [thermal connection tests](thermal-islands.md) for the engine
cutoff, generator, radiator and fleet results.

Keep the [uniform stellar model](star-heat.md). It uses the same
planetary shadows as power. The nine replays on eight workers gave
a maximum error of 0.0281 K or less at live endpoints. The largest
failure time error was 19 ticks. Retain the 0.25 K and one-second
limits. Keep the first electrical event ahead of heat damage on a tie.

In the separate [orbital experiment](thermal-experiment.md), long
groups of rotations gave a peak 0.018524 K below the 60 Hz reference
at Flint apoapsis. The solver missed a limit 0.005 K below the reference
peak. The energy test now limits each group to 1/64 of the
maximum thermal step, even when the temperature is far below the
limit. The peak error was +0.001221 K. The test detected the lower
limit and stayed below the upper limit. This case gives no general
bound on the accumulated error.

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
