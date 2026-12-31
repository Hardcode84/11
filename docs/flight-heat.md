<!-- SPDX-License-Identifier: Apache-2.0 -->

# Heat during flight

See the [flight controls](player-guide.md#heat-during-flight) for shield
installation, warnings and corrective action. The game uses heat from
airflow, propulsion and direct sunlight near the star.
The maneuver forecast stops at atmospheric entry.
See the [flight audit and design proposal](thermal-design.md) for the
retrograde hold and electrical faults and the proposed coating trial.

## Heat input

The [pressure calculation](../src/aero/pressure.crs) uses the visible
area of each part in the airflow. The nearest surface receives the heat.
A shield protects only the area behind it. The game uses one skin and
one core per part. It uses single precision for heat calculations.

For each visible span, let A be its projected area in square meters.
Let v be the local airspeed and u the speed into the surface, in m/s.
Use zero for u if the flow moves away from the surface. The projected
velocity includes rotation. Sum the following quantity for each part.

    A v (0.2 v² + 0.8 u²)

Multiply the sum by 0.0007 times the square root of the air density
divided by the part radius. Use kg/m³ for density and a minimum radius
of 1 m. The result gives the skin input in watts.

An engine adds 0.003 times its actual thrust times its exhaust speed
to the core, in watts. For each RCS block, add the magnitudes of the
two thrust components. The [flight step](../src/sim/propellant.crs)
applies both heat inputs once per physical tick. Contact steps share
the same pressure calculation.

## Stellar heat

The [stellar heat calculation](../src/game/stellar_heat.crs) applies
the same temperature rise to the skin and core of each intact part on
one body. A part can receive heat without a solar panel. Use the
[exposure model](star-heat.md#model) for the distance cutoff and the
visible fraction of the stellar disc. Planets and moons can block the
light. Vehicle geometry and orientation have no effect on stellar heat.

The [scheduler](../src/game/scheduler.crs) prepares the positions of
the star and planets once for power and heat. It checks all flights
and their detached sections before it advances the clock. Each coast
ends at the earliest predicted power or temperature event. If the
events occur on the same tick, apply the electrical change first.
After a part fails, check the remaining electrical circuit again.

On a physical tick, use the position at the start of the tick. On a
coast, use the middle of each interval. Limit the interval to 32 s.
Reduce it to 4 s or less near a possible eclipse boundary. For a
temperature crossing, halve the interval until it covers one tick.

## Cooling and failure

The [part model](../src/sim/heat.crs) stores the two temperature rises
above 290 K. The core capacity is 752 J/K per kilogram of dry mass.
For the skin, use 48 J/K per kilogram. Use the larger of the dry mass
and 330 kg per square meter of the larger of the end and side areas.
For the side area, use diameter times length. Multiply this area by
0.78 for a tapered pod. For a shield, replace the area term in the mass
calculation with 1,900 times the square of the radius in meters.

Heat exchange reduces the difference between skin and core temperatures
with a time constant of 34 s. It preserves their total thermal energy.
Passive cooling reduces both temperature rises with a time constant of
240 s. This rate applies in air and in space. Each part cools independently.
While a body retains stellar heat, calculate passive cooling from
the last input of heat from airflow or propulsion, or from the last
mission load. This keeps the same cooling interval when a second
vehicle forces the flight scheduler to advance one tick at a time.

The hotter of the two temperatures controls the warning and failure.
The warning clears below 65% of the permitted rise. A failure is permanent.
The game releases the failed mount. For each body that splits, give
each section an outward change in velocity. Multiply the offset from
the old center of mass by 3.68 m/s and divide by the old hull radius.
Apply this change once per section.

At each failed mount, apply equal and opposite impulses across the
mount face. The mission tick and the part number select a random
direction. A replay uses the same direction. The impulse gives the
sections sideways motion and spin. For each section, limit the sum
of the added sideways speed and the added speed at the hull radius
from rotation to 0.32 m/s. Divide this allowance equally among the
failed mounts on the section. Use the smaller of the two permitted
impulses at each mount. This preserves linear and angular momentum.
The collision checks stay active.

Loss of the command module ends control. The vehicle continues to move.
The mission file stores the two temperatures, the warning state and
the failure state of each part. For each body it
also stores the common stellar rise and the rounding remainder. On
load, subtract the common rise from the part temperatures to start
a new cooling interval. A detached section starts with the same
stellar rise as its parent. Its subsequent exposure depends on its
own trajectory.

## Flight checks

Run `make audit-entry` for the [return flights](../benchmarks/entry.crs).
For the parallel run, use `./build/entry-bench --test`. The test starts
at the top of the atmosphere on Lyra. It uses retrograde hold and opens
the parachute below 500 m when deployment is safe. The table gives
the initial periapsis before drag. The clock runs at 60 ticks per second.
These results are from the first flight tests. The
[current return test](thermal-design.md#flight-audit) loses retrograde
alignment during the fast return with a shield.

| Speed (km/s) | Periapsis (km) | Shield | Result |
| ---: | ---: | --- | --- |
| 2.08 | 20 | No | The pod reached 758.8 K and landed at tick 32,315. |
| 2.95 | 20 | No | The log recorded a warning. The pod failed at 52.400 s. |
| 2.95 | 20 | Yes | The shield reached 1,266.5 K. The pod stayed at 290 K and landed at tick 15,709. |
| 2.95 | 51 | Yes | The shield reached 822.3 K and 883.0 K on two successive passes. It cooled to 290 K between passes. |

Before thermal damage, both exposed pods landed. With heat, the fast
exposed pod failed at the same time after a reload at 40 s and a switch
to 2× physical warp. One worker and a pool on eight logical CPUs gave
the same temperatures to 0.1 K and the same event times. In this run,
600 updates at 2× took a mean of 0.88 ms per update with one worker and
0.22 ms with the pool. These CPU times exclude rendering.

The [game tests](../tests/game/heat.crs) compare 600 physical ticks
after engine cutoff with a single coast of the same duration. The
permitted difference is 0.001 K. The tests also check separation of
a hot engine, failure of a parachute and a reload after failure.
Run `make audit-loom` for the [full return from Loom](mission-audit.md#loom-round-trip).

Run `make experiment-star-heat` for the [stellar replays](star-heat.md).
The [game tests](../tests/game/stellar.crs) check the high warp stop,
breakup, reload, a background flight and a planet eclipse with deployed
solar panels.
