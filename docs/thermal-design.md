<!-- SPDX-License-Identifier: Apache-2.0 -->

# Thermal protection and heat management

Use the [flight heat model](flight-heat.md) for the equations and event order.
Use these tests to check the effects on the player and the cost per tick.

## Return from orbit

The player must be able to select a return path, size a shield and keep it between the vehicle and the airflow.

Use the 2 m pod, the shield, a separator and a parachute. Run the normal
assembly, staging, guidance, pressure, mass, save and display code.
Compare three configurations on the same initial path.

| Configuration | Intended use | Cost or risk |
| --- | --- | --- |
| Bare pod | Return from low orbit | Exposed surface can fail on a fast return |
| Reusable plate | Repeated shallow passes | Permanent dry mass and a limit on peak temperature |
| Coated plate | Fast direct return | Extra launch mass and a finite coating |

All [shield options](player-guide.md#select-a-heat-shield) use the
same outline for a given stack diameter. The assembly bay shows total
mass and coating mass. The overhang scales with diameter. Coating
mass scales with face area. The [size tests](../tests/game/ablation.crs)
use the probe, pod, cabin and bridge. A side tank outside the outline
must remain exposed.

## Heat and mass

Use one pressure pass for [surface regions](parts.md#surface-heating).
Check tilted and inverted parts. Validate thermal properties when the catalogue loads.
Use `f32` for the thermal calculation.

Check the [coating energy balance](flight-heat.md#ablation) at depletion.
Apply excess energy to the face in the same tick. Sunlight alone must leave the coating intact.
Apply the mass change once after motion. Update the centre of mass and inertia.
Keep coating separate from propellant. Check the mass after staging, docking, a cold coast and a reload.

## Flight controls

The [flight display](player-guide.md#heat-during-flight) shows the
critical region, temperature, limit and trend on **F5 SHIP**.
**HEAT** and **COAT** show the surface temperatures and the remaining
coating on the vehicle. **F3 LOG** records the part, region and heat
source. The [display tests](../tests/game/thermal_display.crs) check
the controls, part selection and event history after a reload.

- In the [entry test](../benchmarks/entry.crs), check that retrograde hold keeps the shield upstream under aerodynamic load.
  Compare with free rotation and a nose first entry. The wrong attitude can expose the pod and cause failure.
- In the [parachute test](../tests/game/heat.crs), break the parachute mount.
  Keep the intact battery connected to the pod. Direct damage to an electrical part disconnects that part.
  Check the load after a reload and loss of control at depletion.

## Proposed controls

Give scripts the same temperature and coating readings as the flight display.
Send a part event at a warning, coating depletion or failure. Keep the normal callback order.
Show the entry angle with the predicted airspeed at the atmospheric boundary.
A landing or skip prediction requires a separate flight replay with a specified attitude and control policy.

## Acceptance tests

- Check a safe bare return at low speed. Compare shields during a fast direct return and repeated shallow passes.
- Test depletion within one tick, two shields on the same vehicle, a second pass after cooling and a save just before depletion.
  Keep the same failure order across reload, physical warp and a change of focus.
  Compare mass loss with a reference that uses eight thermal steps per tick. Allow 0.1 kg error.
- Compare [stellar exposure](flight-heat.md#stellar-heat) with a 60 Hz replay through eclipse entry and exit.
  Allow 0.25 K temperature error and one second of error at failure. On a tie, process power loss before heat damage.
- Compare a sustained engine burn with shorter burns of the same total impulse.
  Vary radiator area, mount location and throttle. Measure safe burn time, vehicle mass and cooling time.
  After cutoff, check for a temperature peak inside the coast. A hot neighbour can heat a cold part past its limit.
  Locate the first crossing before the clock advances. Repeat across a docking joint and after release.
  Check the [thermal connection trials](research/thermal-islands.md) against individual ticks.
- Compare median and P95 tick time with the same flight and worker count.
  Include pressure reduction. Test 15 and 256 parts and a breakup into
  1,000 pieces. Reject a second raster pass, allocation per tick or
  more than 10% extra P95 time for the complete atmospheric tick.
  Check that a cold fleet of 100 vessels can still take a million-tick
  coast in one request. Measure the extra thermal cost against a 1 ms
  budget per request on eight workers.
