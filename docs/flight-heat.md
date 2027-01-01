<!-- SPDX-License-Identifier: Apache-2.0 -->

# Heat during flight

See the [flight controls](player-guide.md#heat-during-flight) for shield
installation, warnings and corrective action. The game uses heat from
airflow, propulsion, generators and direct sunlight near the star.
The maneuver forecast stops at atmospheric entry.
See the [flight audit and design proposal](thermal-design.md) for the
return tests and the coating trial.

## Heat input

The [pressure calculation](../src/aero/pressure.crs) uses the visible
area of each part in the airflow. The nearest surface receives the heat.
A shield protects only the area behind it. Each part has one core and
one or more [surface regions](parts.md#surface-heating). The part file
sets the region names, cuts and heat capacity shares. The game
uses single precision for heat calculations.

The pressure pass calculates the heat input once per visible span.
For plane cuts only, each cut takes a fraction of the remaining span
between its first and last sample centers. If the part has a disc or
a sector, divide the span into a maximum of eight equal intervals.
Use one interval per pixel for shorter spans. Give each interval an
equal share of the heat. Assign its midpoint to the first cut that
includes it. A region narrower than one interval can miss the input
from that span. The final
region receives the rest. Both methods use the same pressure raster.
The sum of the regional inputs equals the input for the full span.
The cuts have no effect on pressure or torque.

For each visible span, let A be its projected area in square meters.
Let v be the local airspeed and u the speed into the surface, in m/s.
Use zero for u if the flow moves away from the surface. The projected
velocity includes rotation. Sum the following quantity for each part.

    A v (0.2 v² + 0.8 u²)

Multiply the sum by 0.0007 times the square root of the air density
divided by the part radius. Use kg/m³ for density and a minimum radius
of 1 m. The result gives the skin input in watts.

Multiply actual thrust by exhaust speed and the engine heat factor
to get the core heat input in watts. Stock nuclear engines use 0.036.
Other stock engines use 0.003. For each RCS block, add the magnitudes of the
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

## Ablation

Each [stock shield](../parts/stock/shields.crs) extends 12% beyond the
stack radius. The reusable plate has a limit of 1,800 K. The coated
plate has a limit of 1,250 K. Its back has 10% of the skin capacity.
The center disc extends to half the plate radius. It has 22.5% of
the skin capacity and 25% of the coating. Each of the six 60-degree
rim sectors has 11.25% of the skin capacity and 12.5% of the coating.

For each coated region, use aerodynamic heat to increase the temperature
to 950 K. Use the remaining input to remove coating at 3 MJ/kg. If the
region runs out, apply the excess energy to that region on the same tick.
A hot region cannot use coating from another region. Only aerodynamic
input consumes coating. The plate can continue to protect the vehicle
until a region or the core reaches the failure limit.

The mass calculation distributes the remaining coating over the shell.
The dimensions stay constant. The pressure calculation uses the same
geometry until the plate separates. Each region darkens as it loses coating.

## Cooling and failure

The [part model](../src/sim/heat.crs) stores the temperature rise
above 290 K for the core and each surface region. The core capacity
is 752 J/K per kilogram of dry mass.
For the skin, use 48 J/K per kilogram. Use the larger of the dry mass
and 330 kg per square meter of the larger of the end and side areas.
For the side area, use diameter times length. Multiply this area by
0.78 for a tapered pod. An explicit skin capacity in the part file
replaces this calculation. Coating mass is separate from dry mass.
It contributes to the mass, center of mass and inertia of the vehicle.

The [surface model](../src/sim/skin.crs) uses the heat capacity of each
region as its weight in the mean skin temperature. The mean exchanges
heat with the core with a time constant of 34 s. Lateral exchange
reduces the differences between regions with a time constant of 10 s.
Both exchanges preserve total thermal energy.

Let s be the skin fraction of the part heat capacity and p be the
passive loss fraction. After t seconds, multiply each deviation from
the mean by exp(−t × (p/240 + (1 − s)/34 + 1/10)).
Add the new mean and the common stellar rise.

The [connection model](../src/thermal/assembly.crs) combines the core
capacities of parts in perfect contact. The initial core temperature
is the mean weighted by heat capacity. Each finite mount transfers
heat in either direction. Multiply the temperature difference by the
conductance and apply the power limit of that mount.
See [thermal connections](parts.md#thermal-connections) for the settings.

For a pump, add the ratings of the intact radiators that share
the parent core. Multiply each folding wing rating by its exposed
fraction first. Multiply the sum by 16 and limit the result to
`pumpWK`. Add this conductance to the mount conductance before
you apply the power limit. At full flow, the design allows about
one kelvin across the mount for each 16 kelvins of radiator rise
until the pump reaches its limit. Pump operation is independent of
throttle and battery charge. Damage to the pump stops circulation.
A docking joint uses its own conductance and power limit.

The default passive cooling time is 240 s. The passive loss and
radiator output apply to the rise above the common stellar temperature.
A generator supplies constant heat even when the battery is full.
Direct damage stops the generator or radiator. A failed part cools
separately. After separation, each section keeps its stored energy.

Each docked group uses the lowest stellar rise in the group as
its common reference. Keep the excess heat in the parts. Each
connected port pair transfers heat once per interval. A release
removes only the specified connection.

During warp, the [solver](../src/thermal/coast.crs) checks the core
and the hottest region of each part against the light intervals.
The scheduler shortens the interval for all flights at the first event.
Only the accepted interval changes the part temperatures.
Run `make experiment-islands WORKERS=8` to compare with the
[60 Hz reference](thermal-islands.md).

The highest region or core temperature controls the warning and failure.
The flight log records the region and the source at the event.
Compare the increase in peak temperature before cooling with the
stellar input for the interval. If the first is larger, use airflow
for a skin peak and propulsion for a core peak. If only the final
increase exceeds the stellar input, use internal heat. Otherwise,
use sunlight for positive stellar input and stored heat for zero input.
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
The mission file stores all regional and core temperatures, the warning state and
the failure state of each part. It stores the mass left in each coated
region, even after the part cools. For each body it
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
The table gives the results with eight workers.

| Speed (km/s) | Periapsis (km) | Shield | Result |
| ---: | ---: | --- | --- |
| 2.08 | 20 | No | The pod base reached 1,033.4 K and landed at tick 32,417. |
| 2.95 | 20 | No | The log recorded a warning. The pod failed at 34.400 s. |
| 2.95 | 20 | Yes | The shield reached 1,266.2 K. The pod stayed at 290 K and landed at tick 15,835. |
| 2.95 | 51 | Yes | The shield reached 822.0 K and 882.7 K on two successive passes. It cooled to 290 K between passes. |

The two shielded flights above used a reusable plate. The following
tests stop at shield failure or when the speed falls below 400 m/s.
The periapsis is the initial altitude before drag.

| Module | Speed (km/s) | Periapsis (km) | Initial coating (kg) | Remaining (kg) | Peak (K) | Result |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Pod | 2.95 | 20 | 20 | 0 | 1,180.3 | Intact |
| Pod | 3.60 | 20 | 60 | 1.67 | 949.9 | Intact |
| Pod | 4.20 | 0 | 60 | 0 | 1,250 | Failed |
| Pod | 4.20 | 0 | 140 | 64.71 | 1,049.9 | Intact |
| Probe | 4.20 | 0 | 35 | 18.73 | 1,250 | Failed |
| Cabin | 4.20 | 0 | 135 | 3.10 | 949.8 | Intact |
| Bridge | 4.20 | 0 | 240 | 54.74 | 949.8 | Intact |

The probe turned over. Airflow heated the uncoated back to the limit.
All seven front regions still had coating. At 38 s, the back received
229.6 kW of the 231.6 kW input. With initial roll angles of 0, 22.5,
45, 67.5 and 90 degrees, the back failed between 39.22 s and 41.38 s.

The 2.95 km/s coated pod test also saved the vehicle with less than 0.1 kg
left. After a reload, the next 120 ticks gave the same final mass and
one depletion event. The temperature difference was below 0.01 K.

The fast exposed pod failed on the same tick after a reload at 30 s
and a switch to 2× physical warp. During the fast shielded return,
the angle from retrograde stayed below 0.4 degrees above 1 km/s.
SAS corrects the attitude and angular velocity after a disturbance.
The torque limits of the actuators apply. A larger aerodynamic
moment can turn the vehicle.

The [game tests](../tests/game/heat.crs) compare 600 physical ticks
after engine cutoff with a single coast of the same duration. The
permitted difference is 0.001 K. The tests also check separation of
a hot engine, failure of a parachute and a reload after failure.
Run `make audit-loom` for the [full return from Loom](mission-audit.md#loom-round-trip).

### Cost of the surface cuts

For a 2 m pod with 140 kg of coating at 4.2 km/s, measure ticks 1,201
through 2,700. Use eight workers. Alternate ten runs with four strips
and ten with a disc and six sectors. Keep the uncoated back in both
tests. The median tick time increased from 157 to 166 µs. The 95th
percentile was 203 µs for both layouts. These times exclude rendering.

An earlier trial used all visible pixels for the radial cuts. Its 95th
percentile was 266 µs. With eight samples per span, the pod retained
64.71 kg instead of 66.04 kg. Both tests kept the pod intact. In the
probe test, the change in mass affected the attitude. With all pixels,
the probe survived at 22.5 and 45 degrees of initial roll. Use several
initial attitudes to test a vehicle near its control limit.

### Stellar tests

Run `make experiment-star-heat` for the [stellar replays](star-heat.md).
The [game tests](../tests/game/stellar.crs) check the high warp stop,
breakup, reload, a background flight and a planet eclipse with deployed
solar panels.
