<!-- SPDX-License-Identifier: Apache-2.0 -->

# Add a part

1. Make a file with the extension `.crs` in `parts/custom/` or a subdirectory.
2. Give each part a unique ID and a short name.
3. Start Apsides again. The game reads the files at start-up.
4. In the assembly bay, press **Page Down** to see the next nine parts. You can also use the arrow buttons or the wheel over the list.
5. Press the number next to a part to add it. To select a position, click the part and then click the vehicle.

Use this example to add a tank. All lengths are in meters. All masses are in kilograms.

```rust
var body: Blueprint = uninit;
var sections: f32 = 2f32;
cylinder(&body, 350f32, 1.5f64 * sections as f64, 0.9f64);
fuelTank(&body, 1600f32 * sections);
body.paint = 0x7d94d6u32;
body.strength.shear = 320000f32;
body.shock.torsion = 48000f32;
registerPart("example.tank", "DELTA TANK", &body);
```

Use `f32` for part data with a decimal point, with these exceptions.

- Use `f64` for the height and radius in `cylinder`.
- Use `f64` for the gimbal angle in `liquidEngine`.
- Use `f64` for the damping ratio in `Beam`.

Use `f32` for the wheel radius, leg damping and engine slew rate. See [Simulation precision](precision.md) for the test results.

The game compiles each file with the Crust script JIT. Each file has private memory. It can contain functions, calculations and up to 128 part registrations. Each call to `registerPart` or `registerVariant` copies the current data. You can then use the same variable for a different part. Start each definition with `cylinder` or `adapter` to reset all fields.

The game loads the files in parallel and adds the results in directory order. A script has a 64 KiB arena, 64 call frames and a limit of 16384 polls. A part script has no flight controls or flight callbacks. The game releases the scripts before assembly.

If a file fails to compile or run, the game stops before it opens the bay. Read the terminal message for the file, line and column. Correct the file and start the game again. A duplicate ID also prevents start-up.

## Part ID and name

Use 1 to 47 lower-case letters, digits, periods, underscores or hyphens for the ID. Use 1 to 12 upper-case letters, digits, spaces, periods or hyphens for the name. Keep spaces inside the name.

Vehicle files contain part IDs. You can change a file name or the order of the files. Keep each ID the same. If an ID is missing, the game rejects the vehicle file and keeps the current design. The terminal message gives the missing ID. See the [vehicle file format](vehicle-files.md) for the order of the IDs. The catalog reserves the first eleven positions for stock parts. The nose cones, landing legs and wheels use the same catalog lookup as custom parts. Keep the files in `parts/stock/`.

## Add a part with size options

Call `registerVariant` once for each combination. The bay shows one
entry for the family. The first call sets the default. For example,
use this script to add two lengths of a 2 m cylinder.

```rust
fn addTube(h: f32) -> unit {
    var p: Blueprint = uninit;
    cylinder(&p, 60f32 * h, h as f64, 1f64);
    p.features = openStack;
    var o: PartOptions = uninit;
    roundSize(&o, 2f32, h);
    registerVariant("example.tube", "TUBE", &p, &o, null(*u8));
}
addTube(3f32);
addTube(6f32);
```

* Use the same family ID, title, features and option names in each
  call. Supply each combination exactly once. Keep the order of the
  options the same. The order of the values can change.
* Use `roundSize(&o, diameter, length)` for a cylinder. Set the length
  argument to zero for a diameter selector only. Use
  `stackSize(&o, upper, lower, length)` for two end diameters. Supply the
  same set of diameters at both ends. Use meters for each dimension.
* For other options, call `option(&o.axes[0usize], "MASS KG", kg)`.
  Set all three entries in order. For each unused entry at the end,
  use an empty name and `0f32`. Use the title character set and a
  maximum of nine characters for each name. Use values from 0 to
  999.999. The game rounds each value to the nearest 0.001 for the
  selector and the [vehicle ID](vehicle-files.md#format-h).
* Use `null(*u8)` for the last argument. To give one combination an
  additional ID, use a unique part ID in this position. The complete
  ID with the option values must fit in 47 bytes.

For a separator, use the option name `STYLE`. Use `0f32` for **SOLID**
and `1f32` for **FRAME**. Set the mass, model and limits for each
combination before you call `registerVariant`. To omit a final zero
from the part ID, set `omitZero` to `1u8` on the last option for
all combinations. This option must follow at least one other option.
See the [stock separators](../parts/stock/systems.crs).

When a stack separator releases, the frame around the engines splits
into four petals. To change the number of petals, set `p.petals` to
`2u32`, `4u32` or `8u32` after you call `decoupler(&p)` and before
you register the part. This setting changes only the visual effect.

For each part with `adapterMesh`, the game adds the **STRAIGHT** and
**FLUSH** profiles to the size panel. Register the part once. The
profiles have the same mass and capacity. The flat side of a flush
part connects the two rims. Its socket centers and mass center move
with the change in radius.

The game prepares all sizes at start-up. Each size has a separate
mesh and aerodynamic geometry. The game uses the selected definition
during flight.

## Match the stock sizes

The [assembly guide](player-guide.md#select-a-size) gives the diameters and lengths. Use half the diameter for each radius. For example, use these values for a 2 m upper joint and a 4 m lower joint.

```rust
var joint: Blueprint = uninit;
adapter(&joint, 270f32, 2.25f32, 1f32, 2f32);
scaleMount(&joint, 2.5f32);
registerPart("example.adapter", "ADAPT 2 TO 4", &joint);
```

Use different radii for the two ends. Keep both radii in the range from 0.05 to 20 m. Use `f32` for all four numerical inputs to `adapter`. See [the stock adapters](../parts/stock/transitions.crs).

To make a tapered tank, call `fuelTank` or `monopropellantTank` after `adapter`. For a fuel tank with end radii a and b in meters, multiply the capacity of the 2 m cylinder by (a² + ab + b²) / 3. The simulation distributes dry mass over the tapered wall and the remaining fuel throughout the volume.

For a given length, the cylindrical [stock tanks](../parts/stock/tanks.crs) and [solid boosters](../parts/stock/solids.crs) use the 2 m version as a reference. Multiply the dry mass, fuel capacity and mount limits by the square of the diameter ratio. For example, a 3 m tank has 2.25 times the fuel capacity of a 2 m tank of the same length. The solid motor thrust uses the same factor. The burn time stays constant.

## Surface heating

By default, the entire surface has one temperature. To divide the surface,
add cuts after you set the dimensions and before you register the part.
Each cut takes a name, a percentage of the total skin heat capacity
and the parameters for the shape. Use `skinRegion` for a plane.
Supply three plane coefficients and an offset. There is no fixed cut count.
Each extra region needs storage on the part and in the pressure tiles.
Use only the cuts that the part needs.
Use `skinRest` after the last cut to name the remaining region.
Its default name is `SKIN`.

```crs
var tank: Blueprint = uninit;
cylinder(&tank, 500f32, 4f64, 1f64);
fuelTank(&tank, 3000f32);
skinRegion(&tank, "BOTTOM", 25f32, 0f32, 1f32, 0f32, -1.5f32);
skinRegion(&tank, "LEFT", 35f32, 1f32, 0f32, 0f32, 0f32);
skinRest(&tank, "RIGHT");
registerPart("custom.split", "SPLIT TANK", &tank);
```

For coefficients a, b and c, a point belongs to the first region where
a·x + b·y + c·z ≤ offset. Use coordinates in meters from the part center.
The local Y axis points toward the top of the part. The planes turn with
the part. The first cut in the example takes the bottom 0.5 m. The second
cut divides the remaining surface along the X axis. The right side has
40% of the skin heat capacity.

Use `skinDisc` for points within a given distance of the local Y axis.
Supply a positive radius in meters. Use `skinSector` for an angular
sector about that axis. Supply the X and Z components of a unit vector
along the middle of the sector. The last argument is the cosine of half
the sector angle. Use a value from zero up to but excluding one.
The first cut that includes a point takes that point. To limit these
cuts to one face, take the back and the sides first with a plane.

```crs
skinRegion(&plate, "BACK", 10f32, 0f32, -1f32, 0f32, 0.10f32);
skinDisc(&plate, "CENTER", 22.5f32, 0.56f32);
skinSector(&plate, "RIM 1", 11.25f32, 1f32, 0f32, 0.8660254f32);
skinRest(&plate, "REST");
```

Use a distinct part label of one to six characters for each region.
The name `CORE` is reserved for the interior. Use a finite, nonzero
normal for each plane. Give each cut a positive percentage. The sum
must be less than 100%. The last region gets the balance. Put the cuts
where they intersect the surface. A region with no exposed surface
can receive heat only through exchange or stellar heating.

## Heat shields

Use a cylinder with the barrel or striped mesh. Set both feature bits.
Set `skin.limitK` to the failure temperature in kelvin. The default is
1,100 K. Set `skin.capacityJK` to the total skin heat capacity in J/K.
Leave it at zero to use the dimensions and dry mass of the part.

This example has an uncoated back and a coated face. The initial mass
is 175 kg. The dry plate stays in place after the coating wears away.

```crs
var plate: Blueprint = uninit;
cylinder(&plate, 115f32, 0.25f64, 1.12f64);
plate.features = openStack | heatShield;
plate.skin.limitK = 1250f32;
plate.skin.capacityJK = 90000f32;
skinRegion(&plate, "BACK", 10f32, 0f32, -1f32, 0f32, 0.10f32);
coating(&plate, 60f32, 950f32, 3000000f32);
skinRest(&plate, "FACE");
registerPart("custom.shield", "RETURN PLATE", &plate);
```

Call `coating` before each cut or `skinRest` that needs a coating.
Supply the mass in kg, the start temperature in K and the energy per
kilogram in J/kg. Use positive values. The start temperature must be
above 290 K and below the part limit. Each cut clears the coating
setting for the next region. For a uniform coating, omit the cuts.

The [stock shields](../parts/stock/shields.crs) have a coated center and
six coated rim sectors. Each has its own supply. The outline of the shield determines
which parts it protects. See [heat during flight](player-guide.md#heat-during-flight).

## Thermal connections

Set these `f32` fields after the part helper. The table gives the
defaults from `cylinder`. See the [stock parts](../parts/stock/electric.crs)
for a generator and a radiator.

| Field | Default | Function |
| --- | ---: | --- |
| `p.thermal.mountWK` | −1 | Use −1 to share the parent core, 0 to insulate the mount, or a positive conductance up to 1,000,000 W/K. |
| `p.thermal.pumpWK` | 0 | For a positive mount conductance, set the maximum extra conductance to the parent core from 0 to 10,000,000 W/K. |
| `p.thermal.limitW` | 0 | For a positive conductance, set the maximum transfer in either direction up to 1,000,000,000 W. Use 0 for no limit. |
| `p.thermal.passive` | 1 | Set a fraction from 0 to 1 of the normal cooling rate for this core and skin. |
| `p.thermal.sourceW` | 0 | Add continuous heat to the core, up to 100,000,000 W. |
| `p.thermal.radiatorWK` | 0 | Remove heat from the core, up to 1,000,000 W/K. |

Each mount uses the settings of the child. Engine helpers set
1,000 W/K with a 100 kW limit. The RCS helper sets 50 W/K.
A pair of docking ports conducts 1,000 W/K with a 25 kW limit.
Each skin keeps its own regions when cores share a temperature.

A pump adds up to 16 times the active radiator rating on the parent
core. The mount power limit applies to the combined transfer.
See [heat transfer](flight-heat.md) for the calculation.

For a [radial fin](../parts/stock/radiators.crs), set `p.mesh = bladeMesh`
and `p.features = sideMount`. Set `heightM` along the wall.
Set `radiusM` to half the distance from the wall to the outer edge.
The frame is 0.06 m thick. The collision model uses an elliptical
cross section. The air pressure calculation uses the visible mesh.

The stock fin uses the product of height and length for area A in m².
For each square meter, add 20 W/K of cooling and 10 kg of mass.
Add 3 kg for the fittings and 2 kg for each meter of height.
Set the skin heat capacity to 15,840 A J/K.
The fin shares the core temperature of its parent.

Use `foldingRadiator(&p, ratingWK, spanM, ticks)` after `cylinder`.
Use the dimensions and travel limits for [folding panels](#electrical-equipment).
Set a positive cooling rate in W/K at full extension. This helper
sets passive cooling to zero. A damaged or folded radiator supplies
zero active cooling. A wing with zero solar output keeps its initial
orientation relative to the mount.

## Electrical equipment

After `cylinder`, set `p.electric.storageWh` for battery capacity in Wh
and `p.electric.loadW` for continuous demand in W. Both default to zero.
Set `p.electric.generatorW` for constant electrical power from 0 to
10,000,000 W. The default is zero. Set the waste heat separately
with `p.thermal.sourceW`.
A vehicle with a load needs battery capacity before launch.
Include a battery on each branch that must operate after separation.
Use `solarPanel(&p, watts)` for a fixed radial panel.
Use `foldingPanel(&p, watts, spanM, ticks)` for a retractable array.
Set the full extension in metres as an `f32` from 0.6 to 60.
The extension must be at most six times the housing height.
Set the travel time as a `u32` from 1 to 3,600 ticks. One second
has 60 ticks. The cylinder height sets the width of each plate.
The array has 32 plates of equal length. The housing width is one
quarter of the cylinder diameter or 1.25 times the length of one
plate, whichever is larger.
Set the mount limits for the air loads on the open array.

Supply a positive `f32` rating in W. The reference distance is the
semimajor axis of the home planet. Each rating has a maximum of
10,000,000. See the [stock parts](../parts/stock/electric.crs).

## Mount limits

Each part sets the limits for its attachment to its parent. The root part has no parent. Set the limits after `cylinder` or `adapter` and before `registerPart`. Use a positive, finite value for each limit.

| Field | Continuous load (`strength`) | Impact impulse (`shock`) |
| --- | ---: | ---: |
| `tension` | 500000 N | 60000 N·s |
| `compression` | 500000 N | 60000 N·s |
| `shear` | 220000 N | 25000 N·s |
| `bending` | 650000 N·m | 45000 N·m·s |
| `torsion` | 650000 N·m | 45000 N·m·s |

The table gives the defaults. The 2 m stock fuel tanks, monopropellant tanks, engines and solid motors have a compression limit of 1500 kN. The tanks have a shear limit of 400 kN. The stock Vector engine has an axial impact limit of 75000 N·s for recovery on the engine. If a load exceeds one limit, the mount breaks. The example increases the shear limit for continuous loads and the torsion limit for impacts. A released stage keeps the limits of its remaining mounts.

## Flexible mounts

By default, `cylinder` sets all five fields of `beam` to zero. This gives a rigid mount. To make the mount flexible, set all five fields before `registerPart`. The [2 m diameter, 6 m long tank](../parts/stock/tanks.crs) uses these values.

```rust
body.beam = make Beam {
    axial: 2e9f32,
    shear: 5e8f32,
    bending: 6.4e7f32,
    torsion: 8e7f32,
    damping: 0.32f64
};
```

Use N/m for axial and shear stiffness. For axial stiffness, use the larger of the tension and compression limits in the check below. Use N·m/rad for bending and torsion stiffness. Each stiffness must be between 1 and 10¹⁵. Set each stiffness to at least ten times the numerical value of the corresponding continuous load limit in SI units. This limits the static displacement at that load to 0.1 m or the rotation to 0.1 rad.

Set the damping ratio to a value greater than zero and at most one. A ratio of one gives critical damping. Lower values let the mount oscillate. A stack mount uses the long axis of the vehicle. A side decoupler can increase the bending stiffness of a flexible part on its outer face. The support span depends on the height of the decoupler and the two attached parts. See the [flight model](vehicle-physics.md#elastic-response-in-flight).

On a tank or adapter, the axis of a side mount is perpendicular to the wall at the attachment point. Each copy in a group uses the slope at its own position. For example, on a flush adapter, a bracket on the straight side stays vertical. The opposite bracket tilts with the wall. A tank or booster attached to either bracket stays parallel to the main stack.

## Properties

| Operation | Effect |
| --- | --- |
| `cylinder(&p, dryKg, heightM, radiusM)` | Set the dry mass, height and radius. Set the model to `barrelMesh`. The part attaches to the stack. |
| `adapter(&p, dryKg, heightM, topRadiusM, bottomRadiusM)` | Set the mass and the two end radii of a tapered stack part. Fuel can flow through the part. Use the `adapterMesh` model. |
| `scaleMount(&p, factor)` | Multiply all five continuous load limits and all five impact limits by the same positive factor. Set beam stiffness separately. |
| `fuelTank(&p, kg)` | Set the total mass capacity for fuel and oxidizer. |
| `monopropellantTank(&p, kg)` | Add a tank for the reaction control system (RCS). |
| `rcsBlock(&p, newtons, exhaustMps)` | Add a side mount with four fixed nozzles. Set the thrust of each nozzle and the exhaust speed. |
| `liquidEngine(&p, newtons, exhaustMps, gimbalRad)` | Add a throttle control and an ignition action. Set the model to `bellMesh`. |
| `engineSound(&p, pitch, gain)` | Set the pitch and gain of the engine, booster or RCS jet. Use `f32` values. Both factors start at 1. The pitch range is 0.25 to 4. The gain range is 0 to 2. |
| `decoupler(&p)` | Add a release action at the upper joint of the part. |
| `booster(&p, kg, newtons, exhaustMps)` | Add a solid motor with its own fuel and an ignition action. Set the model to `boosterMesh`. |
| `stackBooster(&p, kg, newtons, exhaustMps)` | After `cylinder`, add a solid motor with a flat top and its own fuel. Use the `motorMesh` model. A side stack can take a nose cone or adapter on top. |
| `sideDecoupler(&p)` | Add a side mount with a release action. Set the model to `bracketMesh`. The radius is half the distance between the two mounting faces. |
| `noseCone(&p, flush)` | Fit a cone to an open side stack. Use `false` for a centered tip or `true` for a tip above the inner edge. |
| `landingLeg(&p, dropM, reachM, strokeM, spring, damping, capacityN)` | Add a side mount and a retractable leg. Set the model to `legMesh`. |
| `poweredWheel(&p, radiusM, inertia, torqueNm, maxRate, brakeNm)` | Replace the foot with a powered wheel. Call this function after `landingLeg`. |
| `registerPart(id, name, &p)` | Check and copy the definition into the catalog. |

Use separate parts for the RCS tank and the nozzle block. See the stock [tanks](../parts/stock/monopropellant.crs) and [nozzle block](../parts/stock/rcs.crs). Use `rcsMesh` only with `rcsBlock`. Keep both gimbal settings at zero. The two nozzle pairs can operate together. Each pair can fire in one direction at a time. All attached blocks use the same supply of monopropellant. Each tank supplies a fraction of the flow in proportion to its remaining mass of monopropellant. Separation disconnects the tanks and blocks on the released section.

Set `p.engine.fuelPercent` after `liquidEngine` to change the mass ratio. For example, `p.engine.fuelPercent = 16u32;` specifies 16 kg of fuel and 84 kg of oxidizer per 100 kg of propellant. Set `100u32` for an engine that uses only fuel. The ratio applies to the total mass flow at all throttle settings. Tanks in **AUTO** use the ratio of their connected engine. See [Set the tank mixture](player-guide.md#set-the-tank-mixture).

For a [nuclear engine](../parts/stock/nuclear.crs), set the fuel
percentage to 100. Use `reactorMesh` with `liquidDrive` for a long
casing and a short movable nozzle. The model uses `paint` for the
band and ribs. Set `p.engine.heatFactor` from 0 to 1 after the engine
helper. The default is 0.003. Stock nuclear engines use 0.036.
Multiply the factor by the actual thrust in N and the exhaust speed
in m/s to get the heat input in W.
Use `thermal.passive` to set the fraction of normal passive cooling.
Set `thermal.limitW` for the maximum heat transfer to the parent.

You can combine liquid fuel storage, a liquid engine and a decoupler on one part. The engine can use its own fuel and fuel from tanks above it in the same section. A decoupler stops fuel flow across its upper joint. Press **V** to change the ignition and release groups.

Use `sideDecoupler` on a separate part. The editor copies its attached cylinder and all subsequent parts to each matching mount. A side tank supplies the liquid engine on its own branch first. If the branch has no engine, fuel can flow through the side decoupler to the parent section. Separation stops this flow.

Use `noseCone` on a separate part. The default diameter setting is `AUTO`. During assembly the base takes the top radius of the tank, adapter or flat solid booster. The dry mass and height stay constant. To use the specified base radius, set `p.fixedBase = 1u32`. The cone shields the top face in forward flight. The [pressure calculation](aerodynamic-flight.md) uses the exposed surfaces of both parts. See [the stock cone options](../parts/stock/noses.crs).

Use `landingLeg` on a separate part. Keep `legMesh` for a leg with a foot. Use `cylinder` to set the mass of the complete leg and the size of the housing. Measure the position of the extended foot from the center of the housing.

| Parameter | Permitted values |
| --- | --- |
| `dropM` | Downward distance in m. Use more than half the housing height plus the full stroke. The maximum is 100 m. |
| `reachM` | Outward distance from 0 to 100 m. |
| `strokeM` | Positive travel in m along the vehicle axis. |
| `spring` | Positive spring rate up to 10¹⁰ N/m. |
| `damping` | Damping coefficient from 0 to 10⁹ N·s/m. |
| `capacityN` | Positive finite limit for the normal force on one foot in N. |

The mount has separate limits. The [stock leg](../parts/stock/legs.crs) has a force limit of 280 kN and a mount shear limit of 320 kN.

For a wheel, measure `dropM` to the bottom of the tire with no load. Include the mass of the wheel in `dryKg`. See the [stock wheel](../parts/stock/wheels.crs). Use the same part for all positions. Each wheel turns about its own steering axis.

| Parameter | Permitted values |
| --- | --- |
| `radiusM` | Tire radius in m, from 0.05 to half of `dropM`. |
| `inertia` | Moment of inertia about the axle, from 0.001 to 10⁹ kg·m². |
| `torqueNm` | Positive motor torque at zero speed, up to 10⁸ N·m. |
| `maxRate` | Positive motor speed without load, up to 10,000 rad/s. |
| `brakeNm` | Positive brake torque, up to 10⁸ N·m. |

For a command pod, set `p.features = commandModule`. Select the pod to replace the first row. For a standard parachute, use `recovery`. This permits one mount on top of the pod and symmetric groups on the sides of cylinders.

For a radial parachute, use `sideMount | recovery` and select `canopyMesh` for the pack. You can install symmetric groups on the sides of pods and cylinders. Each radial parachute has half the drag area of a standard parachute at the same airspeed and opening fraction. Set the mass in the part definition. Each copy of either type has its own stage action.

For a launch clamp, set `p.features = launchClamp()` and `p.mesh = clampMesh`. Set `heightM` to the height of the attachment area and `radiusM` to the tower radius. The tower stays vertical on a sloped wall. Its axis is 2.5 radii from the wall. The game sets the tower length to reach the pad. Each copy has a separate release action. See `stock.launch-clamp` in the [stock definitions](../parts/stock/vehicle.crs).

For fins, use `sideMount | stabilizer`. Use each of these configurations separately. See the stock [command modules](../parts/stock/systems.crs), [parachute and fins](../parts/stock/vehicle.crs) and [the example parts](../parts/custom/expedition.crs).

For a docking port, set `p.features = dockingPort` and `p.mesh = portMesh`. Use the top socket of the command pod. The outer end of the part is the contact face.

For a radial port, set `p.features = dockingPort | sideMount`. Use the same mesh. Set `heightM` to the distance from the cylinder wall to the port face. Set `radiusM` to the radius of the face. The local positive Y axis points out from the cylinder. The local positive Z axis points toward the top of the cylinder. Each copy has a separate connection. See `stock.port` and `stock.radial-port` in [the stock definitions](../parts/stock/vehicle.crs).

Set `p.mesh` after the other operations to select a model. Use `frameMesh` for an open frame on a stack separator or a side decoupler. The other models are `barrelMesh`, `stripedMesh`, `bellMesh`, `capsuleMesh`, `collarMesh`, `boosterMesh`, `canopyMesh`, `finMesh`, `bracketMesh`, `coneMesh` and `flushMesh`. Use the last two models only with `noseCone`. The game scales the model to the specified height and radius. Use `p.paint` to set the body color of a barrel, striped tank, nose cone, adapter or flat solid booster. On a liquid engine, this value sets the color of the upper band. Use a 24-bit RGB value.

| Quantity | Permitted range |
| --- | --- |
| Dry mass | 0.01 to 10,000,000 kg |
| Height | 0.1 to 100 m |
| Radius | 0.05 to 20 m |
| Fuel capacity | More than 0 and up to 100,000,000 kg |
| Thrust | More than 0 and up to 10,000,000,000 N |
| Exhaust velocity | 1 to 10,000,000 m/s |
| Liquid engine gimbal angle | 0 to 1.57 rad |
| `engine.fuelPercent` | Integer from 1 to 100 for a liquid engine. The default is 14. Use 0 for other parts. |
| `engine.slewRate` | 0 to 1,000 rad/s. Use a positive speed if the gimbal angle is positive. The `liquidEngine` helper sets 1.8 rad/s. |
