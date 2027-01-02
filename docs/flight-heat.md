<!-- SPDX-License-Identifier: Apache-2.0 -->

# Heat during flight

See the [flight controls](player-guide.md#heat-during-flight) for shield
installation, warnings and corrective action. The game uses heat from
airflow, propulsion, generators and direct sunlight near the star.
The maneuver forecast stops at atmospheric entry.
See the [thermal requirements](thermal-design.md) for the return tests and acceptance criteria.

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

Use one temperature rise S in kelvin for all intact parts of a body.
A part can receive heat without a solar panel.

Let F be the square of the ratio of the reference distance to the
distance from the star. The [power calculation](../src/game/sun.crs) uses
the flux distance from the [star definition](../planets/vesper.crs).
Let V be the visible fraction of the stellar disc after occlusion by planets and moons.
Ignore all vehicle geometry and orientation. For F at or below 4, skip the
shadow calculation for heat.

For constant illumination over t seconds, use the [stellar heat update](../src/game/stellar_heat.crs).

    target = 290 × ((1 + V × max(0, F − 4))^(1/4) − 1)
    S_next = S + (target − S) × (1 − exp(−t / 240))

Full shadow sets the target to zero. The accumulated heat then decays.
The stellar rise has a time constant of 240 s for all parts. Add S to
each core and skin after the [heat transfer calculation](#cooling-and-failure).
Subtract S before the next interval. The part cooling settings and
radiators apply to the remaining temperature rise.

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
[60 Hz reference](research/thermal-islands.md).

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
Compare a bare capsule, a reusable shield and a coated shield on the same path.
Check the exposed regions, mass loss and order of failures.
Repeat the pass after cooling and after a reload at physical warp.
See the [flight trials](research/heat-trials.md) for the test conditions.

The [game tests](../tests/game/heat.crs) compare 600 physical ticks
after engine cutoff with a single coast of the same duration. The
permitted difference is 0.001 K. The tests also check separation of
a hot engine, failure of a parachute and a reload after failure.
Run `make audit-loom` for the [full return from Loom](research/mission-audit.md#loom-round-trip).

### Stellar tests

Run `make experiment-star-heat` for the [stellar replays](research/star-heat.md).
The [game tests](../tests/game/stellar.crs) check the high warp stop,
breakup, reload, a background flight and a planet eclipse with deployed
solar panels.
