<!-- SPDX-License-Identifier: Apache-2.0 -->

# Standalone orbit forecast

Use a source checkout. Run the commands from the repository root. See the [interplanetary flight audit](interplanetary-audit.md) for additional tests and results.

Run `make forecast` to build the Crust command line client and run the [two-vessel mission](flight-design.md#reference-mission). The client, live flight, the maneuver map and the solar chart share the system forecast. The local map uses the same two-body solution for an orbit inside one gravity region. The client requires the Crust toolchain. It runs without a display, SDL or Vulkan. The [task pool](development.md#task-execution) uses up to two logical CPUs, including the host. Run `make test-forecast` to check the simulation with the default pool. To repeat the checks with one worker, run `./build/forecast-tests --single-worker`.

```sh
./build/forecast 1570 1571 2000
./build/forecast --stop --alarm 15 2000
./build/forecast --pair 6e10 200000 630000 10 400000 0 0 0 447.213595499958 0 -400000 0 0 0 -424.26406871192853 0 3000
```

The first command extends one forecast to three successive times in seconds. Both crossings of the 10 m threshold occur between 1,570 s and 1,571 s. The second command stops at the first event. Here the alarm occurs before the approach. The third command supplies two lunar orbits. A reaches the outer boundary at 2,640.759763 s. B continues to 3,000 s.

Use `--help` for the order of the arguments. Give `--pair` the gravitational parameter in m³/s², the inner hazard radius, the outer radius and the encounter distance in meters. Then give each vessel's position in meters and velocity in m/s. Use three components per vector in nonrotating axes relative to the same body. Both orbits must be bound ellipses with nonzero angular momentum.

The client reports the position and velocity of B relative to A. Vessels pass through each other. Each path ends at the first radial boundary. The hazard radius represents the upper limit of terrain or atmosphere, including vessel clearance. The outer radius limits the two-body solution. This experiment supplies no clearance for game time warp.

## Coast near a Lagrange point

Use `--lagrange point dx dy dz vx vy vz` to fly one vessel in the [planet and moon experiment](flight-design.md#adaptive-coast-test). Select a point from 1 to 5. Give the position offset from that point in meters and the velocity in m/s. Both vectors use axes that turn with the pair. The positive x axis points from the planet to the moon. The positive z axis follows the orbital angular momentum.

```sh
./build/forecast --lagrange 1 1200 0 0 0 0 0 0 86400
./build/forecast --lagrange 4 1200 0 0 0 0 0 0 86400
./build/forecast --lagrange 4 0 0 0 0 0 3 --alarm 3600 86400
./build/forecast --lagrange 1 0 0 0 500 90 0 86400
```

The first two flights start 1,200 m from L1 and L4. Compare their positions after one day. The third flight starts at L4 with a velocity of 3 m/s out of the orbital plane. The last flight ends at the first `MoonSurface` event.

The client gives the position relative to the center of mass of the pair and the velocity in the rotating axes. A surface crossing or an exit from the local system ends the forecast. Use `--stop` before `--lagrange` to stop at an earlier alarm. The last line gives the counts of accepted steps, rejected steps and force evaluations.

## Add moons to the forecast

Use `--moon distance phase inclination mu surface inner outer` once for each additional moon. The [forecast client](../tools/coast.crs) adds moon 1 from the [ephemeris](../src/forecast/ephemeris.crs). Add the other moons in order of increasing semimajor axis. To set the eccentricity, add `--ecc e` immediately after the seven values for that moon. The default is zero. Use `0 ≤ e < 1`.

| Input | Unit | Meaning |
| --- | --- | --- |
| `distance` | m | Semimajor axis of the orbit about the center of mass of all interior bodies |
| `phase`, `inclination` | rad | Mean anomaly at time zero and tilt about the x axis |
| `mu` | m³/s² | Gravitational parameter of the moon |
| `surface`, `inner`, `outer` | m | Surface radius and the two limits of the gravity correction |

Keep the three radii in increasing order. The client rejects orbits if the gravity corrections can overlap. Use `--state` for position and velocity in nonrotating axes about the center of mass of the complete system. Use meters and m/s. The outer limit of a local flight is 1.5 times the apoapsis distance of the last moon.

```sh
./build/forecast --moon 24e6 0 .2 6e10 200000 630000 1620000 --state 11700000 0 0 2000 340 70 10000
./build/forecast --moon 24e6 0 0 6e10 200000 630000 1620000 --lagrange 1 0 0 0 0 0 0 --drift 2000 5000
./build/forecast --moon 24e6 0 .2 6e10 200000 630000 1620000 --reference 2 --lagrange 1 0 0 0 0 0 0 --script examples/forecast/station.crs 20000
```

The first flight reaches moon 2. The second flight starts at the nominal L1 of moon 1. The outer moon causes the vessel to cross the drift limit. The last flight uses the rotating axes of moon 2 for the start, the drift event and the script command.

Use `--reference N` to select the moon for `--lagrange`. The default is 1. Combine the masses of all bodies inside orbit N to calculate the nominal point. The x axis points from their center of mass to moon N. The origin is the center of mass of this group and moon N. For an elliptical orbit, the nominal point moves in the rotating frame. The initial offset and the drift event use the position and velocity of this moving point. Other moons can cause drift even at zero initial offset.

## Fly between planets

Use `--transfer cutoff` with a cutoff time in seconds after ignition. The [transfer experiment](flight-design.md#solar-system-experiment) uses one star and three planets. Each planet has the same moon catalog with a different orientation. The vessel starts in the [departure orbit](../src/forecast/study.crs) about planet 1. The forecast checks all three systems and the star.

```sh
./build/forecast --transfer 83.983333333333 2600000
./build/forecast --transfer 84 100000 2000000 2600000
./build/forecast --moon 24e6 0 .2 6e10 200000 630000 1620000 --transfer 84.9 3000000
```

The first flight hits planet 2. One more tick of thrust at 60 Hz gives a flyby. The last flight hits moon 2 of planet 2. Each line gives time since ignition and the relative state in nonrotating axes. Use the system center for cutoff, entry and exit. Use the body center for surface contact. During stellar cruise the origin is the star.

`BodyEntry` and `BodyExit` mark the inner gravity boundary of a planet (`body=0`) or a moon. A coast inside this boundary uses a direct Kepler solution through the first exit, contact or command. Compare `evaluations` at cutoff and at the first `BodyExit`. The count must stay constant during the Kepler coast.

Run `make bench-forecast` to repeat the [fleet experiment](flight-design.md#fleet-experiment). It compares independent forecasts with the extra cost of encounter searches. Run `make bench-planning` for the [1, 7, 30 and 90 day forecasts](flight-design.md#maneuver-planning-over-days-and-months).

Run `make bench-stellar` to measure the CPU time for 512 independent 90-day parking forecasts and one 2,600,000 s transfer. The last column gives the number of force evaluations for the transfer. The test excludes encounter searches.

See [live map forecast time at 60 FPS](map-forecast-timing.md) for measurements that include flight and rendering.

## Use the Vesper system

Use `--vesper` in place of the star, planet and moon definitions. The [body catalogue](../src/solar/catalogue.crs) gives the system order, physical data and initial orbits. The [solar chart](player-guide.md#explore-vesper) uses the same catalogue.

The catalogue sets the minimum region radius for each planet. The [stellar point calculation](flight-design.md#stellar-l1-and-l2) can increase this radius to include L1 and L2. The game and `--vesper` use the same gravity field. To test a specified transition with a fixed radius, use `--star` and `--planet`.

For a single ship or a fleet, put the uppercase body name in the frame field of `--ship`. For example, use `LYRA` for a state relative to the centre of Lyra. Use `BELL` for a state relative to the moving binary companion. Give position and velocity in nonrotating axes. A numeric planetary frame refers to the centre of mass of the full planetary system.

For a transfer from Lyra through the Reed system, use the initial state in [the flyby test](../tests/forecast/vesper.crs). Check for `SystemExit`, `SystemEntry` and a second `SystemExit`, in that order. The surface event marks the change to local flight. It occurs at the top of the atmosphere or the maximum terrain height, whichever is higher. For Vesper, it occurs at the stellar radius.

## Define a world and a flight plan

Use `--star` to supply a custom world. Add each planet with its own moons. Then give the initial state, the maneuvers and the observation times. Use SI units and radians. All times are absolute seconds from the world epoch. The following examples supply their own body data. You can run them independently of the game settings.

```sh
./build/forecast --star 3.06e16 1000000 \
  --planet 3.6e9 0 0 0 1e12 250000 1000000 2500000 50000000 \
  --planet 5.4e9 .5096 .1 1.4 2e12 410000 1000000 2000000 60000000 \
  --moon 12e6 0 .2 6e10 200000 630000 1620000 \
  --ship 0 1 6000 640000 0 0 0 1250 0 \
  --burn 100 200 300 0 0 3000 --impulse 200 0 0 1 \
  --burn 200 300 0 0 -300 3000 0 150 300 3000000000
```

The vessel starts in a circular orbit about planet 1. At 200 s the first burn ends. The vessel gets a 1 m/s increase in velocity along the z axis and starts the second burn. At 300 s the mass is 5,980 kg. The orbit qualifies for analytical parking. Compare `evaluations` at 300 s and 3 billion seconds. The number of force evaluations stays the same.

| Argument | Meaning |
| --- | --- |
| `--star mu radius` | Give one stellar gravitational parameter in m³/s² and a surface radius in meters. |
| `--planet orbit phase inclination yaw mu surface inner outer edge` | Give the semimajor axis, three angles, the gravitational parameter and four radii. Phase is the mean anomaly at time zero. Inclination tilts the orbit about x. Yaw turns the local axes about z. |
| `--moon distance phase inclination mu surface inner outer` | Add a [moon](#add-moons-to-the-forecast) to the last planet. A custom planet starts with zero moons. |
| `--ecc e` | Set the eccentricity of the preceding planet or moon. Use `0 ≤ e < 1`. The default is zero. |
| `--ship time frame mass x y z vx vy vz` | Give the initial epoch, frame number, mass in kg, position in meters and velocity in m/s. |
| `--impulse time dx dy dz` | Add a velocity change in m/s without propellant consumption. |
| `--burn start stop fx fy fz exhaust` | Apply a constant force in newtons until cutoff. Give the exhaust speed in m/s. |

Use frame 0 for stellar coordinates. Number planetary systems from 1 in input order. For a planetary frame, give the state relative to the center of mass of the planet and its moons. Use nonrotating local axes. Supply a stellar state for a start outside all planetary regions. Maneuver vectors always use stellar axes.

Keep `surface < inner < outer`. The stellar transition starts at `outer` for a planet without moons. With moons, it starts at 1.5 times the apoapsis distance of the outermost moon. Set `edge` above this limit. The radial ranges of planetary regions must stay separate from each other and from the star.

To test entry near periapsis, run this example. The ship enters the planetary region after approximately one second.

```sh
./build/forecast --star 3.06e16 1000000 \
  --planet 3.6e9 0 0 0 3e12 600000 1560000 3480000 60000000 --ecc 0.25 \
  --moon 12e6 0 .2 6e10 200000 630000 1620000 --ecc 0.2 \
  --ship 0 0 1000 2760001000 0 0 -1000 3763.863263545405 0 3
```

Give commands in time order. Burns cannot overlap. Put impulses between burns, including at a common cutoff and ignition time. Keep the vehicle mass positive. A surface contact ends the flight before any command at that time. The client prints `parked_body=0` for parking about the star or the active planet. A positive number identifies a moon.

You can also add commands to the study flight after the departure burn. This correction takes the vessel clear of planet 2 through the deadline.

```sh
./build/forecast --transfer 84 --impulse 150000 0 0 100 2600000
```

See the [Crust forecast API](flight-design.md#single-vessel-forecast-api) for the event order and the rules for switching propagation methods.

## Forecast a fleet

Put `--fleet meters` after the world data. Give one `--ship` for each vessel. Put the maneuvers for each ship after its initial state. Use the same initial time for all ships. Give the deadlines after the last ship.

```sh
./build/forecast --star 3.06e16 1000000 \
  --planet 3.6e9 0 0 0 1e12 250000 1000000 2500000 50000000 \
  --fleet 10 \
  --ship 0 1 1000 999980 0 0 10 0 0 --burn 1 3 0 0 10 3000 \
  --ship 0 1 1000 1000020 0 0 -10 0 0 2 5
```

The two ships start 40 m apart on opposite sides of the planet's inner boundary. The first ship starts its burn at 1 s. The ships come within 10 m at approximately 1.5 s. Each ship changes gravity domain during the encounter. Separation increases to 10 m at approximately 2.5 s. The burn ends at 3 s.

Read the events in time order. Ship IDs start at 0 in input order. A pair event gives both IDs. A flight event gives the frame before the change. Use `--stop` before `--star` or `--vesper` to stop at the first event. A surface contact ends the path of that ship. Other ships continue to the deadline. The [fleet cursor](flight-design.md#fleet-forecast-api) reports approaches without changing the flight plans.

## Receive a drift event

Use the standalone client to measure the distance from the selected Lagrange point. The first command stops when the distance reaches 2,000 m. The second runs a [Crust correction script](../examples/forecast/station.crs) for one day.

```sh
./build/forecast --stop --lagrange 1 1200 0 0 0 0 0 --drift 2000 86400
./build/forecast --lagrange 1 1200 0 0 0 0 0 --script examples/forecast/station.crs 86400
```

Select either `--drift meters` for one notification or `--script path` for a controller. Put an optional `--alarm time` after that option. Check that both commands give the same time for the first `DriftLimit` event. The script applies a velocity change at that time. The vessel returns inside 1,000 m before the next notification.

The standalone client compiles one Crust script at startup. Register one handler with `onDrift(limit, reset, handler)` at global scope. Give the handler the type `fn(*DriftEvent) -> unit`. Set both distances in meters. Use a positive limit and a smaller positive reset distance to get repeated notifications. Use zero for the reset distance to get only one notification.

The client sends the first event when the vessel reaches or exceeds the limit, including at the initial time. For repeated notifications, the vessel must return to the reset distance or closer before another outward crossing can trigger the handler. A surface crossing or system exit ends the flight and takes priority over a correction at the same time.

| `DriftEvent` fields | Value before correction |
| --- | --- |
| `moon` | Reference moon number, starting at 1 |
| `point` | Lagrange point number, 1 through 5 |
| `ticks`, `time` | Absolute time in clock units and seconds |
| `limit`, `distance` | Selected limit and actual distance in meters |
| `dx`, `dy`, `dz` | Offset from the point in rotating axes, in meters |
| `vx`, `vy`, `vz` | Relative velocity in rotating axes, in m/s |
| `radialSpeed` | Rate of change of distance in m/s, positive for outward motion |

Call `impulse(x, y, z)` at most once per callback. Give the change in rotating velocity in m/s. The client applies the change only after the handler returns successfully. A script error stops the run and discards the command. This experiment uses instantaneous impulses without fuel consumption. The game uses a separate flight controller interface.
