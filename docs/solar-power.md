<!-- SPDX-License-Identifier: Apache-2.0 -->

# Solar power during time warp

## Flight simulation

See the [player guide](player-guide.md#electrical-power) for panel selection
and controls. Each intact battery keeps its own charge. The batteries
on one body supply the load in proportion to their charge. They receive
surplus energy in proportion to their free capacity. A hard impact or
thermal failure disconnects the damaged part. A broken mount leaves
each intact part on the circuit of its own section. Docked vehicles
keep separate circuits.

Each [array](../src/render/wings.crs) has 32 rigid plates.
The width of each plate equals the height of the housing.
The plates move out of the housing as one stack during the first 10%
of travel. Then the plates unfold along the span. Opposite arrays
start with their cells facing the same direction. Each array turns
about its radial axis toward the star. During retraction, the array
turns back to its initial angle before the stack enters the housing.
A change of direction during travel keeps the current hinge angle.

The simulation advances on the pad. A moving array requires individual ticks.
At the start of each tick, multiply the rated power by the
[open fraction of the span](../src/sim/wing_motion.crs).
Use the ideal tracker model for the exposed area. Fixed panels
keep their original orientation on the vehicle.

The air load calculation uses the visible geometry. The contact model
uses one elliptical section along the current span. The mass stays at
the mount. When motion ends, the flight can use a longer interval again.

## Energy during a coast

Multiply the panel rating by the visible fraction of the stellar disc and
the square of the ratio of reference distance to actual distance.
For a fixed panel, multiply by the positive part of the cosine of the angle
between its normal and the direction to the star.
Use the [same shadow calculation](../src/game/sun.crs) for panels and [stellar heat](flight-heat.md#stellar-heat).

The [scheduler](../src/game/scheduler.crs) asks each flight for the first
tick of power loss or recovery. It uses the earliest tick for all flights.
If the interval changes, it calculates charge again for the shorter
interval. It applies the change once. A power event ends a batch.
The selected warp rate stays in effect.

For a constant net load above zero, divide the charge by the net load to
get the time to power loss. For vehicles with panels, use a maximum of
1,000,000 ticks per batch. A longer request uses more batches.
The vehicles share a table of body positions and velocities at 128 s
intervals. Each flight has its own orbit data. Separate tasks calculate
the output of the panels on each flight.

For one physics tick, use the initial positions. For a coast, sample
the orbit and the direction to the star at the middle of each interval.
Use the apparent discs of all bodies between the vehicle and the star.
Reduce the interval near a shadow boundary to 0.25 s or less. If the
battery can become empty in the interval, reduce this limit to 1/128 s.
For three or more partial shadows, count the visible cells on a 64 by
64 grid across the star.

Use the [cycle integral](../src/sim/solar_cycles.crs) for one fixed
panel that rotates about a principal axis. For a constant light vector,
power has the form `max(0, A + B cos(ωt + φ))`. The axis, panel normal and light
direction determine the mean term A, amplitude B and initial phase φ.
Split the cycle at zero output and where the output equals the load.
For a net energy gain G followed by a loss D, calculate the charge with
`max(0, min(capacity, charge + G) − D)`. Skip complete turns only up to the next battery event.

For mixed arrays and
precession, add the output of the panels before you apply the battery
limits. Use a maximum rotation step of 0.25 rad in full light and
0.16 rad near a shadow boundary. Calculate the direction to the star
in vehicle coordinates. Advance the two rotation angles in `f32`.
Calculate the angles again from the clock every 32 steps.

## Flight tests

Run `make test` for the [electrical tests](../tests/game/electric.crs).
Compare the final charge from a coast with the charge from individual ticks.
Include a rotating panel, precession and a tracker in eclipse.
Save the mission at power loss. After a reload, check the order of the
power events and the throttle position.

Run `make experiment-power` to compare [orbit and fleet cases](research/power-trials.md).
Keep the same illumination, initial charge and load for both calculations.
Compare the first loss and recovery times as well as the final charge.
See the [battery precision requirements](precision.md#battery-charge).
