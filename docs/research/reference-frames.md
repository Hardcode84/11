<!-- SPDX-License-Identifier: Apache-2.0 -->

# Local reference frames

[Research record](README.md) · Results apply to the test conditions in this report.

The [frame experiment](../../experiments/frames/) tests whether the choice of origin changes the precision necessary for contact and docking. Run `make test-frames` to repeat the measurements.

## Proposed coordinate system

1. Give each frame a parent, an epoch, an offset and a velocity. Use the same inertial axes for all translations. Keep attitude separate.
2. Use a frame for the solar system, a child frame for each planet or moon and a moving frame for each group of interacting vehicles. Give the group one shared position and velocity relative to its parent. Store the position and velocity of each body relative to the group in `f32`.
3. Give each contact patch or pair of ports a local origin. For two points, start at their nearest common frame. Subtract the frame offsets and velocities before you add the local differences. Omit all common ancestors. Retain the result as two components until the last subtraction of similar values.
4. Translate an origin only between physics steps. For a change of origin by `d` and velocity by `v`, subtract `d` and `v` from all local states. Translate cached contact points in the same step. Keep body axes, joint arms and impulses unchanged. When the origin accelerates, subtract its acceleration from the acceleration of each body.
5. On a group merge or split, use the same epoch for both groups. Convert each state through the common parent once. Preserve the relative motion at every active contact. Keep the forecast clock and the original coast state through each change.

A single shared `Vec32` origin and N local `Vec32` positions use 12 + 12N bytes of vector data. A separate pair of `Vec32` values for every point uses 24N bytes, equal to N `Vec` values. Share the origin across points where possible. Use a separate residual for an accumulated position if a single local value loses motion.

## Arithmetic under test

The [position test](../../experiments/frames/position.crs) reads each reference vector from the flight solver. It converts the vector to an `f32` origin and the remaining difference to an `f32` offset. The initial subtraction uses the precision of the input. All operations on the split coordinates use `f32`.

For nearby points A and B, calculate the two differences separately.

```text
coarse = B.origin - A.origin
fine   = B.offset - A.offset
```

For the gap under the engine, add the coarse component of the engine arm to `coarse`. Add its residual to `fine`. Only then add the two results. For a moving pair, subtract the two displacements at each level before you combine the levels. After each addition to the local position, keep the rounding error for the next step.

## Sampled results

Both worker modes gave the same values. All position errors in the table are peak absolute errors in micrometres. For the docking vectors, use the length of the error vector.

| Calculation | Peak error (µm) |
| --- | ---: |
| Pad, single absolute position | 20,714.69 |
| Pad, distance from the mass center plus the rounded arm | 0.38642 |
| Pad, separate components through the engine contact | 0.00183 |
| Ports, subtraction of single absolute positions | 62,457.05 |
| Ports, subtraction of split positions at each sample | 0.2396 |
| Ports, independent updates of two split positions | 37.5767 |
| Ports, accumulation of relative motion in one local vector | 2.1757 |
| Ports, accumulation of relative motion with a residual | 0.2438 |

The pad test uses 129 engine heights at intervals of 0.2 µm across the surface. The strike tolerance is 0.2 µm. In a separate test, add the orbital radius of the home planet along the lift axis before you split the two endpoints of a 1 mm lift. The error increases from 0.000047 µm to 0.549316 µm. This measurement includes rounding during formation of the absolute endpoints. Remove the common planet offset first.

The [docking test](../../experiments/frames/approach.crs) samples two radial ports during a scripted approach to a rotating vehicle. The reference flight locks the ports after 1,408 ticks. The experiment requires position error below 1 µm and velocity error below 1 µm/s. The maximum velocity error was 0.0298 µm/s. The production speed and alignment test gave the same decision for the local and reference states at each sample.

## Closed-loop trial

Run `make test-frame-loop`. The two executables use the [same flights](../../experiments/frames/loop/replay.crs) and the same compiler options. Each executable runs independently. Each flight starts once with continuous motion and once with mission saves and reloads.

- The control uses the [game translation code](../../src/sim/translation.crs). Its two states have a fixed planet origin.
- The [local solver](../../experiments/frames/loop/local.crs) supplies the position and velocity for the next tick from its own frame. It converts these values to the input type of the flight solver. The flight solver uses those inputs for forces, contact detection, impulses, attitude and control. The local translation code also runs during the search for the first contact time.
- For surface motion, apply the velocity change and displacement in `f32`. Keep the rounding residual after each addition. For the approach, advance a reference orbit from the coarse position and velocity. Subtract the gravity of that reference from the acceleration. Apply half the remaining velocity change before the local displacement and half after it.
- The shared origin follows the target before tick 180 and the chaser after the change. Each translating body uses its own rounded reference for the orbital substep. The analytical orbit, force accumulation, contact impulse solve and attitude calculation still use `f64`. The experiment tests the translation and state boundaries only.

The surface flight starts the descent 30 mm above the pad at 1 m/s. Change to a body origin while the engine supports the vehicle. Check the first part to strike, the first strike tick, maximum penetration, clearance at rest and the tick when motion stops. The surface tolerance is 0.2 µm.

During docking, check momentum at the change of origin, after capture and after release. Require a barycenter position change below 10 nm, a barycenter velocity change below 1 nm/s and an angular momentum change below 10^-6 kg·m²/s at each transfer. Require the same lock tick. Compare the last axial and lateral gaps before capture and the axial separation after 120 release ticks to 1 µm.

Save and reload during support, during approach and after capture. Restore the tick, support force, connection state and free body motion exactly. The loader projects the locked members onto their common rigid motion again. Check each member and the assembly in this case with the momentum tolerances. Reconstruct the local frame from the loaded motion.

### Decision

Keep the current game representation. The smaller trial failed the momentum checks. The version that passed used more storage and gave no consistent reduction in tick cost.

The initial version stored a shared `f32` position and velocity and one local `f32` position and velocity per vehicle. This required 72 bytes for a pair. It rounded each difference from the shared origin once and added the origin change to each local vector in `f32`. It matched the impact and lock ticks. The change of origin moved the barycenter by 152 nm. The angular momentum error was 4.47×10^-4 kg·m²/s at the change of origin and 2.56×10^-6 kg·m²/s at release. The lever arm and relative velocity both enter the angular momentum calculation. Rounding them independently changes the result even when both port gaps pass.

The retained experiment adds an `f32` residual to each local component. The following results include a reload. Both worker modes passed the same checks.

| Measurement | Control | With residual |
| --- | ---: | ---: |
| Pair coordinate data (bytes) | 96 | 120 |
| First strike tick, engine | 2 | 2 |
| Peak penetration (µm) | 0.1069 | 0.1061 |
| Sleep tick | 27 | 27 |
| Local RCS ticks through capture | 1,408 | 1,408 |
| Axial gap before capture (mm) | 140.67880 | 140.67880 |
| Lateral gap before capture (mm) | 2.92534 | 2.92534 |
| Axial separation after 2 s (mm) | 541.20208 | 541.20208 |

These byte counts measure the coordinate records. The test also keeps the game bodies to supply the inputs to the other solvers. Those bodies include a further 96 bytes for the two projected states. A direct replacement with a residual would require 24 + 48N bytes of coordinate data for N vehicles. The game uses 48N bytes.

### Tick cost

Use one logical CPU and `--workers 1 --test` for both `build/frame-control` and `build/frame-local`. Discard one run of each. Alternate their order for ten more pairs. Each run gives one mean time per tick for each flight with and without a reload. The timer includes conversion, the simulation tick and collection of the next state. It excludes file access and setup.

The table gives the median of 20 measurements on a Ryzen Threadripper PRO 7995WX. The last column gives the median of the percentage changes for matched runs.

| Flight | Control (µs/tick) | With residual (µs/tick) | Paired change |
| --- | ---: | ---: | ---: |
| Landing | 638.74 | 665.41 | +3.3% |
| Docking | 14.08 | 14.51 | −1.1% |

The docking ranges overlapped. The control took 13.12 to 15.09 µs per tick and the local version took 12.97 to 14.86 µs. A smaller representation must preserve relative momentum during a change of origin and during separation before another integration trial.

The choice of spatial origin has no effect on a small fuel debit, a clock increment, a spring rating or the rounding of a density coefficient. Keep the [precision requirements](../precision.md) for those quantities.
