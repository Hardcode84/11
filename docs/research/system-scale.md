<!-- SPDX-License-Identifier: Apache-2.0 -->

# System scale and rocket size

[Research record](README.md) · Results apply to the test conditions in this report.

Keep Lyra at its current size. The stock ascent uses 3.47 km/s. This is close to the usual budget for Kerbin. Three other results affect the difficulty of a mission.

- The stock rocket goes around Lyra in the opposite direction to Loom. This adds about 0.25 km/s to capture in the two passes below.
- Keel can cost less to land on than Loom. A good departure time matters more than distance.
- A small probe stage changes the available delta-v more than a larger first stage in some designs. Check the duration of a burn before you use that delta-v.

Run `make audit-scale` from the source directory. Use the stock [catalogue](../../planets), [parts](../../parts/stock), [rocket](../../designs/Rocket.ship) and [ascent controller](../../controllers/ascent.crs). All days in this report have 86,400 seconds. Distances between bodies refer to their centres or group centres of mass.

## Launch tests

The [flight test](../../benchmarks/scale/flight.crs) runs the game from vehicle assembly to engine cutoff. It checks for a bound orbit above the atmosphere and for mount failure. Each successful flight reached a periapsis of about 80 km. The apoapsis was between 86 and 93 km.

Each pair of columns gives the result without legs first and with four legs second. The mass includes the command module, a parachute and all propellant. The vehicle carries no extra payload. The core diameter excludes side motors. All delta-v values are in km/s.

| Core | Module | Height (m) | Parts | Launch mass (t) | Ascent | Left in orbit |
|---|---|---:|---:|---:|---:|---:|
| 2 m | Crew pod | 15.25 | 15 / 19 | 21.58 / 21.80 | 3.47 / 3.46 | 1.84 / 1.62 |
| 2 m | Probe | 18.40 | 18 / 22 | 21.84 / 22.06 | 3.52 / 3.51 | 4.98 / 4.08 |
| 3 m | Crew pod | 24.85 | 19 / 23 | 72.03 / 72.25 | 3.60 / 3.59 | 4.06 / 3.87 |
| 3 m | Probe | 28.00 | 22 / 26 | 72.29 / 72.51 | 3.61 / 3.60 | 7.27 / 6.40 |
| 4 m | Crew pod | 33.55 | 22 / 26 | 128.32 / 128.54 | 3.51 / 3.51 | 5.82 / 5.62 |
| 4 m | Probe | 36.70 | 25 / 29 | 128.58 / 128.80 | 3.52 / 3.52 | 9.03 / 8.13 |

Use these configurations to repeat the tests. Tank sizes give the diameter and length in metres.

- **2 m**. Use the supplied Rocket design. It has a Vector with a 2 × 6 tank, two boosters and an Apogee with a 2 × 3 tank.
- **3 m**. Use an Anvil with a 3 × 9 tank, four 2 × 6 solid motors and an Apogee with a 2 × 9 tank.
- **4 m**. Use a Titan with a 4 × 9 tank and four 2 × 9 solid motors. Put a 3 × 6 tank and a Zenith between the core and the 2 × 9 Apogee stage.
- **Probe**. Replace the 1,200 kg crew pod with the 230 kg probe. Install a 1 × 3 tank, Wren and 1 m separator above the Apogee stage. Keep the 90 kg parachute.
- **Landing**. Attach four 55 kg legs to the bottom of the top tank. The legs stay with the last engine.

Ascent delta-v is the sum of the impulse used in each 0.1 s interval divided by mean vehicle mass. The test uses propellant consumption and exhaust speed. The interval that contains a separation also includes the change in dry mass. The reserve uses the ideal rocket equation for each remaining stage. Each stage has one liquid engine. The mass for each burn excludes parts released before ignition.

The 2 m probe with legs has 1.34 km/s in the Apogee stage and 2.74 km/s in the Wren stage. Four legs cost about 0.90 km/s on this vehicle. The 4 m probe with legs has 1.04, 4.35 and 2.74 km/s in its three remaining stages. At full thrust these burns take 177, 623 and 289 seconds. A circular orbit at 80 km takes 2,034 seconds. A long burn can take a large part of an orbit. Divide the burn across several passes if necessary.

A trial with a 3 × 9 middle tank on the 4 m probe with legs failed at 131.4 s. The bending moment at the 2 × 9 tank mount reached 650.34 kN·m. The limit was 650 kN·m. The shorter middle tank reduced launch mass from 138.58 to 128.80 t. The vehicle then reached orbit in 370.5 s.

## Destination budgets

Start in an equatorial circular orbit 80 km above Lyra. Use the reserve column above to select a vehicle. Add the ascent cost only for a budget from the pad. All costs in the table are in km/s.

- **Leave** gives the burn at Lyra for the selected encounter. A flyby can use a different transfer.
- **Orbit** includes departure and capture into a low circular orbit. Use a radius 10 km above the atmosphere or maximum relief, whichever is higher.
- **Land** includes orbit and a powered descent to the reference radius. The descent uses two impulses and no drag.
- **Return** includes landing, ascent to the same orbit and departure for Lyra. It ends at atmospheric entry. For Veld and Veil the vehicle returns from orbit.
- **Probe** and **Crew** give the smallest tested core diameters with a 15% delta-v allowance for each mission. Read the sizes in the order orbit / land / return. Use the version with legs for surface missions. A dash means that the body has no ground. The symbol `>4` means that no tested version has that reserve. A different design can use the same diameter.

| Body | Leave | Orbit | Land | Return | Probe (m) | Crew (m) |
|---|---:|---:|---:|---:|---|---|
| Loom | 0.77 | 1.32 | 1.86 | 2.70 | 2 / 2 / 2 | 2 / 3 / 3 |
| Keel | 1.06 | 1.36 | 1.62 | 2.11 | 2 / 2 / 2 | 2 / 3 / 3 |
| Reed | 0.93 | 1.64 | 3.43 | 5.92 | 2 / 2 / 4 | 3 / 4 / >4 |
| Bell | 0.94 | 1.66 | 3.30 | 5.62 | 2 / 2 / 4 | 3 / 3 / >4 |
| Rime | 1.47 | 2.86 | 3.57 | 5.09 | 2 / 3 / 3 | 3 / 4 / >4 |
| Kiln | 1.48 | 3.01 | 3.89 | 5.83 | 2 / 3 / 4 | 3 / 4 / >4 |
| Anvil | 1.98 | 3.11 | 3.22 | 4.18 | 2 / 2 / 3 | 3 / 3 / 4 |
| Wisp | 1.90 | 3.13 | 4.41 | 6.63 | 2 / 3 / 4 | 3 / 4 / >4 |
| Spindle | 1.72 | 3.31 | 4.45 | 6.52 | 2 / 3 / 4 | 3 / 4 / >4 |
| Echo | 1.95 | 3.38 | 3.61 | 4.91 | 2 / 3 / 3 | 3 / 4 / >4 |
| Hush | 2.45 | 3.58 | 4.32 | 5.91 | 2 / 3 / 4 | 4 / 4 / >4 |
| Exile | 2.40 | 3.58 | 3.84 | 4.95 | 2 / 3 / 3 | 4 / 4 / >4 |
| Veld | 1.47 | 3.97 | — | 6.46 | 2 / — / 4 | 4 / — / >4 |
| Veil | 1.96 | 4.03 | — | 5.87 | 2 / — / 3 | 4 / — / >4 |
| Needle | 3.07 | 4.69 | 4.79 | 6.50 | 3 / 3 / 4 | 4 / 4 / >4 |
| Flint | 5.00 | 6.38 | 7.77 | 10.50 | 4 / >4 / >4 | >4 / >4 / >4 |
| Pip | 4.83 | 6.58 | 7.01 | 8.83 | 4 / 4 / >4 | >4 / >4 / >4 |
| Cinder | 4.27 | 16.18 | 16.84 | 29.43 | >4 / >4 / >4 | >4 / >4 / >4 |

The allowance is a design choice. It gives a first estimate of size. It cannot guarantee an encounter, landing or recovery. A 3 m probe has 6.396 km/s with legs. The Kiln return with the allowance needs 6.70 km/s. Small changes to the trajectory can change the selected size. For the Flint system, try a change of plane far from the star, a gravity assist or refuelling in orbit.

For a crewed vehicle, the stock rocket has enough reserve to orbit Loom or Keel with the allowance. A powered landing on Loom needs more fuel. The 3 m crew vehicle with legs has enough reserve for the estimated Loom or Keel return. For a crew return from Rime, the budget with the allowance is 5.85 km/s. The 4 m crew vehicle with legs has 5.62 km/s. For Echo, the same vehicle needs 5.65 km/s with the allowance.

For Cinder, the direct capture burn alone requires 11.92 km/s. The descent from low orbit requires only 0.66 km/s. These estimates exclude heat damage. The orbit stays inside the region where continuous sunlight can destroy a pod. A low orbit can take the vehicle into shadow on each revolution.

For Anvil, the descent estimate assumes a prograde equatorial orbit 12.4 km above the reference radius. The equator moves at 1,047 m/s. The last burn must match this velocity. A retrograde approach adds about 2.09 km/s to the descent. The estimate excludes a change of plane to reach the equator.

Check local thrust before descent. The Wren supplies 11 kN. The full probe stage with legs has a mass of 1,730 kg. Its thrust-to-weight ratio is 0.98 on Reed and 4.21 on Loom. On Reed, use some fuel before the last braking burn. To return from Reed, the Wren must also supply about 2.49 km/s after touchdown. This leaves only about 0.25 km/s for descent with that engine. Use the previous stage for most of the braking. The stock parachute requires an atmosphere, a height of 6 km or less and a speed of 290 m/s or less.

## Two special targets

- **Lyra**. Surface gravity is 8.33 m/s². At 80 km the circular speed is 2.10 km/s. The ideal burn for escape from this orbit is 0.87 km/s. Use the flight results for ascent.
- **Vesper**. The star has a radius of 76,000 km. It has no ground. A direct transfer from low Lyra orbit to the stellar surface costs about 5.81 km/s. Escape from the stellar system costs about 2.56 km/s. These estimates use tangential burns, a circular Lyra orbit and no gravity assist.

## Scale and travel time

Vesper has seven planets and twelve moons. The [body data](../../planets) specify the orbit of each planet group around Vesper. For a moon, the orbit is relative to the centre of mass of the bodies inside its orbit. For example, Reed and Bell are 5,400 km apart. Reed moves about 2,400 km from their common centre. Keel orbits both of them.

| Body | Radius (km) | Gravity (m/s²) | Air height (km) | Semimajor axis (km) | Period | Eccentricity | Inclination (°) |
|---|---:|---:|---:|---:|---:|---:|---:|
| Cinder | 150 | 2.80 | 0 | 420,000 | 21.68 h | 0 | 0 |
| Flint | 310 | 5.62 | 29 | 2,800,000 | 15.55 d | 0.24 | 37.8 |
| Pip | 128 | 1.34 | 0 | 6,200 | 35.94 h | 0 | 180 |
| Lyra | 600 | 8.33 | 70 | 6,400,000 | 53.74 d | 0 | 0 |
| Loom | 182 | 1.51 | 0 | 9,000 | 26.98 h | 0 | 12.6 |
| Reed | 430 | 6.49 | 59 | 8,100,000 | 76.52 d | 0 | 2.3 |
| Bell | 395 | 6.15 | 37 | 5,400 | 14.90 h | 0 | 10.3 |
| Keel | 75 | 0.84 | 0 | 17,000 | 83.15 h | 0 | 21.8 |
| Veld | 2,600 | 13.61 | 240 | 19,200,000 | 279.25 d | 0 | 6.9 |
| Kiln | 280 | 2.55 | 18 | 13,000 | 8.52 h | 0 | 0 |
| Spindle | 355 | 3.17 | 43 | 24,000 | 21.32 h | 0 | 90 |
| Rime | 210 | 2.27 | 0 | 48,000 | 60.28 h | 0.23 | 157.6 |
| Wisp | 275 | 5.29 | 26 | 32,000,000 | 600.86 d | 0.19 | −26.9 |
| Echo | 51 | 0.85 | 0 | 9,000 | 74.31 h | 0.34 | 131.8 |
| Veil | 1,800 | 10.00 | 180 | 60,000,000 | 1,542.67 d | 0.30 | 8.0 |
| Needle | 24 | 0.31 | 0 | 4,500 | 2.93 h | 0 | 82.0 |
| Anvil | 100 | 12.00 | 0 | 9,000 | 8.26 h | 0 | 18.3 |
| Hush | 360 | 1.25 | 84 | 19,000 | 25.28 h | 0.06 | 75.1 |
| Exile | 85 | 0.72 | 0 | 82,000 | 226.68 h | 0.58 | 158.1 |

Inclination uses the axes in the catalogue. Veld and Veil have cloud decks. Use the reference radius for gravity. For Anvil the table gives gravitational acceleration before the correction for rotation.

### Loom

The [two coast tests](../../benchmarks/scale/moon.crs) use the live flight forecast. Each starts at (−680, 0, 0) km from Lyra after an instantaneous burn. The state at departure is an input to the test. The tests do not include the ascent or the capture burn.

| Direction | Epoch (s) | Velocity along y (m/s) | Sample time after burn (s) | Predicted periapsis (km) | Injection (m/s) | Circularization (m/s) |
|---|---:|---:|---:|---:|---:|---:|
| Stock orbit | 84,720 | +2,868 | 20,100 | 11.34 | 768 | 551 |
| Opposite orbit | 83,280 | −2,864 | 21,400 | 11.71 | 764 | 299 |

The [launch guidance](../../src/sim/guidance.crs) gives the stock orbit a pole along negative z. The [ephemeris](../../src/forecast/ephemeris.crs) gives Loom a pole near positive z. The angle between the poles is 167.4°. The [course control](../../src/game/assembly.crs) has 24 positions at intervals of 15°. Select 180° for the opposite orbit. The return estimate uses 0.30 km/s for departure from Loom. This uses the lower capture cost as a reference. It assumes that the vehicle can wait and select its ascent plane.

### Interplanetary transfers

The [transfer test](../../benchmarks/scale/transfers.crs) uses the game ephemeris for all bodies. It searches departure days 0 through 365 and flight times of 5 through 730 days in one-day steps. It selects the lowest combined injection and capture cost on that grid. The return search starts one day after arrival and covers another 365 days. The two legs have independent parking planes at the destination.

| Target | Departure day | Coast (d) | Return departure day | Return coast (d) | Return burn (km/s) | Orbit cost with free launch plane (km/s) |
|---|---:|---:|---:|---:|---:|---:|
| Cinder | 231 | 11 | 598 | 11 | 11.93 | 16.18 |
| Flint | 292 | 12 | 491 | 16 | 1.33 | 5.57 |
| Pip | 23 | 19 | 273 | 19 | 1.39 | 5.80 |
| Reed | 182 | 36 | 365 | 35 | 0.70 | 1.62 |
| Bell | 181 | 36 | 361 | 38 | 0.67 | 1.60 |
| Keel | 176 | 39 | 364 | 38 | 0.23 | 1.14 |
| Veld | 23 | 82 | 242 | 77 | 2.49 | 3.97 |
| Kiln | 157 | 88 | 503 | 84 | 1.05 | 2.81 |
| Spindle | 231 | 145 | 450 | 78 | 0.94 | 2.93 |
| Rime | 156 | 88 | 373 | 79 | 0.82 | 2.79 |
| Wisp | 212 | 161 | 374 | 160 | 0.95 | 3.11 |
| Echo | 213 | 159 | 434 | 154 | 1.07 | 3.32 |
| Veil | 131 | 193 | 690 | 485 | 1.84 | 4.02 |
| Needle | 148 | 713 | 865 | 305 | 1.60 | 4.31 |
| Anvil | 132 | 193 | 690 | 434 | 0.86 | 3.10 |
| Hush | 315 | 717 | 1362 | 471 | 0.85 | 3.45 |
| Exile | 315 | 727 | 1255 | 409 | 0.84 | 3.49 |

For comparison, a Hohmann transfer from Lyra takes 76.00 days to Veld and 139.63 days to Wisp. This calculation uses circular orbits in one plane with radii equal to the semimajor axes. The table uses the actual orbits.

Use these days to compare the time scales. A day step can skip several orbits of a moon or a complete orbit of Cinder. A vehicle in parking orbit also needs time to reach the burn position. Use the map to find the actual departure.

At the [maximum requested warp](../../src/game/time.crs) of 1,000,000×, a 36-day coast takes 3.11 seconds. The 161-day coast to Wisp takes 13.91 seconds. At 10,000× these times increase to 5.18 and 23.18 minutes. Tick processing or nearby traffic can reduce the actual rate. The [730-day forecast limit](../../src/game/script_plan.crs) applies to each script request. Some trips need a new forecast after the wait for departure.

### Calculation and checks

1. Use the group positions and velocities from the prescribed orbits. Solve Lambert's problem for a prograde arc around Vesper with no complete revolutions. Exclude collinear endpoints and arcs that reach the stellar surface before arrival. The search covers 265,716 pairs of dates per direction and launch plane choice.
2. Check the time residual against one part per million. Propagate each new best arc with the [conic solver](../../src/forecast/core/conic.crs). Require position error below 100 m and velocity error below 0.001 m/s. At the apoapsis of the Veil system (78 billion metres), adjacent `f32` values are 8,192 m apart. The orbit calculations use `f64`.
3. Estimate the local velocity at the target. Use the direct hyperbolic approach around the other member with the largest value of μ divided by distance. Use its position at the encounter and hold it fixed in the group frame. Subtract the target velocity in that frame. Exclude a pass through that member before arrival. Reverse the motion for departure.
4. Calculate the speed at periapsis from the excess speed and the local escape speed. For departure from an equatorial orbit, include the angle between the circular velocity and the required velocity at periapsis. The free-plane case allows alignment before the burn at no cost.
5. For descent, use an ellipse from the parking orbit to the surface. Add the burn to leave the circle and the burn to stop at the surface. For Anvil and Cinder, subtract the speed of the equator for a prograde arrival. Use the same amount for ascent. Allow atmospheric braking at Lyra on return.

Only the stellar arc has the endpoint checks in step 2. The local calculation neglects the duration of a passage through a group, motion of the attracting companion during that passage and forces from other members. The error can be large in the Reed binary or near Veld. The estimates exclude steering losses, drag, finite burns and landing control. They also exclude gravity assists and aerobraking at the destination. A test of a complete mission must start with the actual parking orbit, apply timed thrust in the live forecast and check the target altitude and speed after capture.

## Comparison with other games

Use the figures to compare the scale of missions. The example vehicles have different payloads and engines. Their launch masses are examples only.

| System | Home radius (km) | Low orbit speed (km/s) | Typical ascent (km/s) | Reference |
|---|---:|---:|---:|---|
| Spaceflight Simulator, Normal | About 315 | 1.66 | About 2.5 | [Difficulty settings](https://w.atwiki.jp/spaceflightsimulator/pages/59.html), [planet guide](https://spaceflightsimulator.org/planets/), [version 1.5 map](https://sfsforum.com/index.php?attachments/deltavmap_1-5-png.40435/) |
| Apsides | 600 | 2.10 at 80 km | 3.46–3.61 | Flight tests above |
| KSP 1, stock | 600 | 2.28 at 80 km | 3.4 | [Body table](https://wikiwiki.jp/ksp/%E5%A4%A9%E4%BD%93), [community planner](https://ksp.loicviennois.com/) |
| Juno: New Origins | 1,274 | 3.40 at 100 km | About 4.5–5 | [Default system](https://www.simplerockets.com/PlanetarySystems/View/caVE1s/Juno-System), [Droo](https://www.simplerockets.com/CelestialBodies/View/4Dsm29/Droo), [player reports](https://www.reddit.com/r/simplerockets/comments/1gb8g8h/deltav_for_orbit/) |
| KSP with RSS and Realism Overhaul | 6,371 | 7.79 at 200 km | Nearly 10 | [Earth data](https://github.com/KSP-RO/RealSolarSystem/blob/master/GameData/RealSolarSystem/RSSKopernicus/Earth/Earth.cfg), [RO guide](https://github.com/KSP-RO/RealismOverhaul/blob/master/GameData/RealismOverhaul/RO_Readme.txt) |

- **First moon**. The [KSP planner data](https://ksp.loicviennois.com/assets/routes-jP4fU7hS.js) give 860 m/s for injection, 310 for capture and 580 for landing on the Mun. This totals 1.75 km/s from low Kerbin orbit. The comparable Loom estimates are 1.86 km/s from the stock direction and 1.60 km/s from the other direction. The [SFS map](https://sfsforum.com/index.php?threads/delta-v-map-for-sfs-1-5.5118/) gives 0.83 km/s to low lunar orbit before landing.
- **Travel time**. Use half the period of an ellipse between the two orbit radii. From low orbit the ideal time to the moon's mean distance is 5.36 h for Loom, 7.41 h for the Mun and 19.46 h for Juno's Luna. Lyra orbits at 6.4 million km. Kerbin orbits at 13.6 million km and Droo at 14.96 million km. The period of Lyra is about half the period of Kerbin.
- **Propulsion**. The Vector and Apogee have exhaust speeds of 2.6 and 3.0 km/s. The [KSP Swivel and Terrier](https://wikiwiki.jp/ksp/%E3%83%91%E3%83%BC%E3%83%84) have vacuum exhaust speeds of about 3.14 and 3.38 km/s. Both the 2 × 3 stock tank and the FL-T800 carry 4 t of propellant in a 4.5 t tank. The [Apsides engine model](../../src/sim/propellant.crs) uses the same exhaust speed in air and vacuum.
- **Vehicles**. A [published KSP Minmus vehicle](https://kerbalx.com/JohnsterSpaceProgram/KSP-14-Minmus-Rocket) has 79 parts and a mass of 96.79 t. The builder of the [Juno Canon-2A](https://www.simplerockets.com/c/FA3bcw/Canon-2A) reports a height of 35 m, a mass of 119 t and a 5 t payload to orbit. The [early RP-1 example](https://github.com/KSP-RO/RP-1/wiki/Early-Light-Orbital-Rocket-Tutorial-%28P%26LC%29) uses about 53 t to put a 260 kg test mass in a 180 km orbit.

## Design priorities

1. Keep the launch pad at a fixed location. If you add more launch sites, give each site a fixed latitude and longitude. Show the angle between the launch plane and the target orbit before launch.
2. Show the time to the next low-cost transfer and the duration of each burn. Add a warning when a burn takes a large fraction of the parking period. Show the available delta-v after each separation.
3. Keep the high cost of Flint and Pip if these are advanced destinations. Test a two-burn change of plane before changing the orbits. The 4 m probe can reach the estimated orbit budgets. Its long burns make a single departure impulse a poor model.
4. Test three complete missions before changing the parts. Use Loom for direction and capture, Keel for the binary encounter and Flint for long burns. Measure actual fuel at capture and touchdown. Compare these values with the 15% allowance.
