# Local reference frames

The [frame experiment](../experiments/frames/) tests whether the choice of origin changes the precision necessary for contact and docking. Run `make test-frames` to repeat the measurements with one worker and with the default pool.

## Proposed coordinate system

1. Give each frame a parent, an epoch, an offset and a velocity. Use the same inertial axes for all translations. Keep attitude separate.
2. Use a frame for the solar system, a child frame for each planet or moon and a moving frame for each group of interacting vehicles. Give the group one shared position and velocity relative to its parent. Store the position and velocity of each body relative to the group in `f32`.
3. Give each contact patch or pair of ports a local origin. For two points, start at their nearest common frame. Subtract the frame offsets and velocities before you add the local differences. Omit all common ancestors. Retain the result as two components until the last subtraction of similar values.
4. Translate an origin only between physics steps. For a change of origin by `d` and velocity by `v`, subtract `d` and `v` from all local states. Translate cached contact points in the same step. Keep body axes, joint arms and impulses unchanged. When the origin accelerates, subtract its acceleration from the acceleration of each body.
5. On a group merge or split, use the same epoch for both groups. Convert each state through the common parent once. Preserve the relative motion at every active contact. Keep the forecast clock and the original coast state through each change.

A single shared `Vec32` origin and N local `Vec32` positions use 12 + 12N bytes of vector data. A separate pair of `Vec32` values for every point uses 24N bytes, equal to N `Vec` values. Share the origin across points where possible. Use a separate residual for an accumulated position if a single local value loses motion.

## Arithmetic under test

The [position test](../experiments/frames/position.crs) reads each reference vector from the flight solver. It converts the vector to an `f32` origin and the remaining difference to an `f32` offset. The initial subtraction uses the precision of the input. All operations on the split coordinates use `f32`.

For nearby points A and B, calculate the two differences separately.

```text
coarse = B.origin - A.origin
fine   = B.offset - A.offset
```

For the gap under the engine, add the coarse component of the engine arm to `coarse`. Add its residual to `fine`. Only then add the two results. For a moving pair, subtract the two displacements at each level before you combine the levels. After each addition to the local position, keep the rounding error for the next step.

## Results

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

The [docking test](../experiments/frames/approach.crs) samples two radial ports during a scripted approach to a rotating vehicle. The reference flight locks the ports after 1,408 ticks. The experiment requires position error below 1 µm and velocity error below 1 µm/s. The maximum velocity error was 0.0298 µm/s. The production speed and alignment test gave the same decision for the local and reference states at each sample.

## Integration decision

Use local frames for the next contact and docking trial. Keep the current flight state until the local solver can advance the vehicle from its own state. The experiment gets new input from the reference solver each tick. It measures the error in coordinate conversion and the accumulation of measured displacements. It cannot measure the feedback of a changed impulse on the next step.

For the next trial, use the local state to calculate force, contact time, impulse and the next pose. Cross a frame boundary during contact and during a docking approach. Require the same first strike, capture and release decisions. Check momentum, surface clearance and the saved state after a reload. Measure the cost per tick and the total storage for active groups. Reject the change if it fails these checks or if neither cost nor storage decreases.

The choice of spatial origin has no effect on a small fuel debit, a clock increment, a spring rating or the rounding of a density coefficient. Keep the [precision requirements](precision.md) for those quantities.
