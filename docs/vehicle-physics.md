<!-- SPDX-License-Identifier: Apache-2.0 -->

# Vehicle physics for modular spacecraft

Section 1 gives the result of a one-dimensional experiment. [Section 7](#elastic-response-in-flight) describes the flexible mounts in the game. Section 8 gives the acceptance tests for the full design.

## Design decision

Use one rigid body for each set of parts that move together. Keep the attachment graph for construction, structural loads and separation. Give a mechanism only the degrees of freedom that its motion requires.

A rocket with 1,000 fixed parts has six degrees of freedom in free flight. Each part has a constant pose in the body frame. The flight solver has no joint equations for the fixed attachments. A weak mount can still break under load.

| Operation | Representation | Result |
| --- | --- | --- |
| Build a vehicle | Parts and attachment edges | Rigid bodies, mechanisms and load paths |
| Fly a rigid assembly | Mass, inertia and applied loads | One pose and one velocity field |
| Check a mount | Forces and moments on each side | Load at the attachment point |
| Hit the ground | Compound collision shape | Body impulse and local impact data |
| Release a stage | Graph with the released edges removed | New bodies with continuous point velocities |

Start with a two-stage rocket. Give it two radial boosters, a heavy payload and a gimballed engine. Fly it under thrust, turn it and release the boosters. Measure the trajectory, mount loads, separation velocities and time per tick. Use this same vehicle for the tests in section 8.

## 1. Why a stack of fixed joints can move

Consider a 100,000 kg stack at rest in a vacuum. Ignore gravity. Apply 2,000,000 N at the base for 1/60 s. A rigid stack gains 0.333333 m/s at every point.

Divide the same mass into equal sections. Apply the full impulse to the bottom section. In each sweep, visit adjacent pairs from the base to the nose. Give both sections in each pair their mean velocity. This operation conserves momentum. The next pair can change the velocity of a section that the solver just corrected.

The table gives the velocities after eight sweeps. Advance all positions once with these velocities to calculate the loss of length. The last column gives the first sweep at which every speed is within 1% of the rigid speed.

| Sections | Base (m/s) | Nose (m/s) | Length loss (cm) | Sweeps to 1% |
| ---: | ---: | ---: | ---: | ---: |
| 10 | 0.654602 | 0.137529 | 0.8618 | 53 |
| 50 | 3.273010 | <0.000001 | 5.4550 | 1,342 |
| 100 | 6.546021 | <0.000001 | 10.9100 | 5,368 |

Run this example with Python 3. It measures the first step of a sequential impulse solver with zero initial joint impulses. Measure the frame time separately with the flight replay in section 8.

```python
from math import isclose

dt = 1 / 60
mass = 100_000
impulse = 2_000_000 * dt
speed = impulse / mass

for n in (10, 50, 100):
    v = [0.0] * n
    v[0] = impulse / (mass / n)
    sweep = 0
    first = None
    while True:
        sweep += 1
        for i in range(n - 1):
            v[i] = v[i + 1] = (v[i] + v[i + 1]) / 2
        if sweep == 8:
            base, nose = v[0], v[-1]
            loss_cm = 100 * dt * (base - nose)
            assert isclose(sum(v) * mass / n, impulse)
        if first is None and max(abs(x - speed) for x in v) < 0.01 * speed:
            first = sweep
        if sweep >= 8 and first is not None:
            print(n, f"{base:.6f}", f"{nose:.6f}", f"{loss_cm:.4f}", first)
            break
```

The example shows why a check of total momentum alone can miss a large error in shape. Use fixed local poses to preserve the shape by construction.

## 2. Build the flight model

Use SI units. Select the type for each quantity from the [precision requirements](precision.md). Give each part and each attachment a stable identifier. Keep the body frame fixed to the structure. Its origin stays at the same material point as fuel drains.

At assembly time, validate the part definitions and the attachment graph. Check the units, finite values, mass properties, endpoints and allowed motions. Require a positive mass and a positive definite inertia tensor for each free body. Report the affected part or assembly if a check fails.

1. Find the connected components of the fixed attachments. Include locked docking ports.
2. Build one body for each component. Store each part pose relative to its body.
3. Build a local hierarchy of collision bounds. Keep the part identifier on each shape.
4. For a tree, store the parent edge of each part. Order the parts so that children precede parents.
5. For a structure with redundant load paths, retain all edges. Use the stiffness model in section 4.
6. Connect the bodies at the movable joints. A hinge adds one angle. A piston adds one displacement.

For the first flight test, use fixed attachments with a tree topology. Reject a vehicle with an unsupported mechanism or load path at assembly time. An arbitrary spanning tree can put the full load on the wrong mount.

### Mass properties

For part `i`, let `m_i` be its mass and `p_i` its center of mass in the body frame. Let `J_i` be its inertia about that center in part axes. The rotation `R_i` maps part axes to body axes. In the equations below, `E` is the identity matrix and `T` denotes transpose.

```text
D(p) = dot(p, p) E - p p^T
M    = sum(m_i)
s    = sum(m_i p_i)
I_O  = sum(R_i J_i R_i^T + m_i D(p_i))
c    = s / M
I_C  = I_O - M D(c)
```

Cache the dry contributions to `M`, `s` and `I_O`. For each tank that changes, subtract its old contribution and add its new contribution. Use the fill state to calculate the fuel mass, center and inertia. Rebuild the sums from the parts after a split or a merge.

### Fuel removal

For the first model, assume that fuel moves with the tank until removal. Represent exhaust thrust by a force at the nozzle. Neglect the motion of fuel in the feed lines. Use the same mass flow for thrust and tank depletion.

Hold the masses constant during each physics tick. At the end of the tick, remove the consumed fuel with its local rigid velocity. Keep the pose and velocity of the material frame continuous. For a change from `c_old` to `c_new`, use the body-to-world rotation `R`. Express the angular velocity `omega` in world axes.

```text
delta = R (c_new - c_old)
x_new = x_old + delta
v_new = v_old + omega × delta
```

Here `x` and `v` refer to the current center of mass. Keep `omega` unchanged during this mass update. Apply the thrust impulse only once.

Calculate the [propellant demand](../src/sim/propellant.crs) for one tick. Draw fuel and oxidizer separately. Use the side tanks first. Divide the demand equally between the available tanks in a row. If a tank becomes empty, divide the remainder between the other tanks. Use the next row for any remaining demand. If the total supply is insufficient, decrease the mean thrust for the tick in proportion to the available burn time. Use the same rule for solid motors and reaction control jets. Report empty tanks at the end of the tick.

Check the burn against the ideal rocket equation as the step size decreases.

## 3. Advance an active vehicle

Use a fixed physics tick of 1/60 s. Apply scheduled releases at tick boundaries. The contact solver can divide the motion within a tick. Use the same simulation time for all bodies that can interact.

For each interval, use one local inertial frame. Express all vectors and inertia tensors in its axes. Let `x` be the vehicle center of mass. Each force `f` acts at a point `q` on a specified part. Keep pure torques as separate inputs.

```text
F     = sum(f)
tau   = sum((q - x) × f + torque)
I     = R I_C R^T
a     = F / M
alpha = inverse(I) (tau - omega × (I omega))
```

For uniform gravity, assign `m_i g` to every part at its center. Use those contributions once in the body sum. This gives zero support load in free fall.

Use this sequence for [one flight](../src/sim/step.crs) and for [multiple flights](../src/native/mission.crs).

1. Apply the controls. Calculate the propellant supply and mean thrust for the full tick.
2. Calculate thrust, aerodynamic forces, gravity and control torques at the initial pose. Apply the change in velocity and spin from thrust, air and controls once.
3. Solve the initial supports. Include their reactions in the continuous mount loads. Check the mounts and advance the elastic response once per tick. If a mount fails, separate the parts and check the supports again.
4. Advance motion with gravity and contact reactions. At each impact, apply the impulse and check for impact damage. Repeat the contact search for the remaining time. A change of motion affects the next contact immediately. The next calculation of air loads and continuous mount loads occurs on the next tick.
5. Apply the mass and heat changes once to each part on its current body.
6. Publish the completed state. Interpolate between completed states for display.

For the first free-flight integrator, update linear velocity before position. Integrate angular momentum in inertial axes with the applied torque. Calculate angular velocity from the current inertia and angular momentum. Advance orientation with a unit quaternion for the rotation over the interval. Normalize the result. Recalculate angular momentum after a mass change from the new inertia and angular velocity.

Measure attitude and energy error in torque-free rotation. Repeat the test at half the step size. A change in the display frame rate must have no effect on the physics result for the same timed inputs.

## 4. Calculate structural loads

### One load path

Cut the edge between a parent and a child. The parent must supply the force and moment that make the entire child subtree follow the vehicle.

Use a common reference point for all moments in the sum. The following calculation uses the vehicle center `x`. For each part, let `x_i` be its center and `I_i` its inertia about that center in simulation axes. Let `f_i` and `t_i` be the external force and the external moment about `x_i`.

```text
r_i = x_i - x
a_i = a + alpha × r_i + omega × (omega × r_i)
b_i = m_i a_i - f_i
h_i = I_i alpha + omega × (I_i omega) - t_i + r_i × b_i
```

Initialize each part with `b_i` and `h_i`. Visit the children before their parents.

```text
for each non-root part i in child-first order:
    q = attachment point on the edge from parent[i] to i
    force_on_child  = b[i]
    moment_on_child = h[i] - (q - x) × b[i]
    record the force and moment in the attachment axes
    b[parent[i]] += b[i]
    h[parent[i]] += h[i]
```

For a continuous load, use the actual acceleration after the solver includes all support reactions. The two sums at the root must be zero within numerical error. Check this residual in tests. Resolve the force into axial and shear components. Point the axis from the joint into the child part. A positive axial reaction puts the mount in compression. A negative reaction puts it in tension. Apply the same rule to an impact impulse. Resolve the moment into bending and torsion. Compare each component with the specified attachment strength. Record the failed edge, load, limit and time.

**Example.** A 10 t payload sits above tanks of 20 t and 30 t. A 10 t engine supplies 1,400 kN. Ignore gravity and drag. The acceleration is 20 m/s².

| Cut | Mass above the cut | Compression |
| --- | ---: | ---: |
| Under the payload | 10 t | 200 kN |
| Between the tanks | 30 t | 600 kN |
| Above the engine | 60 t | 1,200 kN |

A 500 kN mount between the tanks fails. Two equal and opposite thrust forces on the same axis can also break a mount. Their total force and moment are zero. Keep both forces in the part records.

### More than one load path

A brace can give a load two paths through the structure. Equilibrium alone cannot determine the force in each path. Specify the axial stiffness of a strut and the bending, axial and torsional stiffness of a beam.

Assemble the stiffness matrix `K` in body axes. Use the applied forces and moments **minus** the inertial loads as the right-hand side `f`. Express each moment about its structural node. Remove the six free rigid motions of a connected body. Solve `K u = f` for small displacements and rotations. Use the element displacements to calculate the end loads.

Reuse the matrix factorization while the geometry, topology, stiffness and supports stay constant. If a free motion remains, identify the mechanism or the missing support. A free hinge requires a motion coordinate. An arbitrary diagonal stiffness would change the load distribution.

Test two parallel axial members with stiffnesses in a 1:3 ratio. A common displacement under a total load of 400 kN must give 100 kN and 300 kN. Reverse the order of the edges and repeat the test.

This calculation assumes slow load changes relative to elastic vibration. Use separate impact criteria for sudden changes of velocity.

## 5. Contacts, separation and docking

### Contact and impact

Use the body bounds to find candidate pairs. Search the local shape hierarchies only for pairs that can touch. Exclude pairs of shapes on the same rigid body. Keep the point, normal, part identifier and impulse for each contact. Use a swept collision test when a shape can cross an obstacle in one step.

Apply the contact impulse to the body at the contact point. Let `delta_v` and `delta_omega` be the changes in center velocity and angular velocity from the impact alone. For an impact, use the change in momentum to recover the impulse at each mount. Use the same tree sum as in section 4 with these replacements at the instant of impact.

```text
b_i = m_i (delta_v + delta_omega × r_i) - external_impulse_i
h_i = I_i delta_omega - external_angular_impulse_i + r_i × b_i
```

The external angular impulse is about the part center. Test impact limits in N·s and N·m·s. Dividing a collision impulse by the frame duration gives a force that changes with the frame rate.

A launch clamp fixes its connected assembly in the surface frame. The assembly stays rigid until the last clamp releases. Calculate the part loads with zero linear and angular acceleration. Divide the total reaction force equally between the clamps. Divide the remaining moment about the center of the clamp joints equally between them. Check the usual mount limits. After separation, the tower stays fixed and can take impacts. The arm disconnects without an impulse.

For sustained ground support, include the support reaction in the continuous load calculation. If the solver gives a support impulse, average it over its physics interval. Account for each impulse once. Test a stationary vehicle on its legs under gravity and a single off-center touchdown.

### Release and failure

Process all edges that open at the same event time together. Find connected components again. An intact brace can keep two sections connected after a decoupler opens.

For each new body, compute its mass properties and center `x_j` at the event time. Retain the world pose of every part. Use the following velocities before any separation impulse.

```text
v_j     = v_old + omega_old × (x_j - x_old)
omega_j = omega_old
```

For example, a booster 3 m from the spin axis has a relative tangential speed of 0.6 m/s at 0.2 rad/s. Giving it the velocity of the old center would remove this speed.

Apply equal and opposite decoupler impulses at the same world point. Include the moment of each impulse about its new body center. Rebuild the collision filters before the next contact query. Start a new display history for each new body at the separation pose.

### Docking

Solve contact and capture before a hard lock. At lock, use the combined center `x` and inertia `I`. Express both bodies in the same inertial frame at the same time.

```text
P     = sum(m_j v_j)
L_x   = sum(I_j omega_j + (x_j - x) × (m_j v_j))
v     = P / sum(m_j)
omega = inverse(I) L_x
```

An ideal passive lock can dissipate kinetic energy. Check that the lock conserves linear and angular momentum and that kinetic energy does not increase. Add the locked edge to the structural graph. A second docking port can create a redundant load path.

### Loads on connected flights

The flight solver keeps the part numbers and parent links of each flight. A locked port identifies the flight and part on the opposite face. On a change of connections, the solver builds a spanning tree over the parts of each connected assembly. It keeps each extra edge for the stiffness calculation. A pair installed before launch is a parent link in one vehicle. A manual release divides the part list and assigns a flight number to the new section.

All connected flights use the same time interval for their main bodies. Each flight calculates its propellant supply for the full tick. The solver sums the forces and moments about the center of mass of the assembly. It uses the full inertia tensor to get angular acceleration. Each part contributes its inertial force and moment, less its applied loads. The solver sums these contributions from the leaves to the root. It calculates the reaction at each mount and at the midpoint between each pair of locked faces.

For each extra edge, the solver finds three force components and three moment components that close the gap in displacement and rotation. It uses conjugate gradients. Each iteration requires one pass up the tree and one pass down the tree. The calculation uses the stiffness of each flexible mount. A lock between flights has a linear stiffness of 500 MN/m and a rotational stiffness of 200 MN·m/rad in each direction. These values set the load distribution in a loop. The connected flights keep a common rigid motion.

If either face exceeds its load rating, the lock opens without an impulse. The solver calculates the loads again before it advances time. A broken part mount can also separate a port from its flight. Each flight uses its own bending modes for the resulting mount loads. The graph calculation applies to continuous loads. For an impact, the contact solver calculates the shock loads on the struck flight and then updates the motion of the assembly.

## 6. Control the cost per tick

Keep part masses, centers, inertias, parent indices and load sums in dense arrays. Store active engines, tanks and exposed aerodynamic surfaces in separate lists. Allocate the work arrays when the assembly changes. Keep allocation and graph construction out of the regular flight step.

| Work | Cost for one rigid assembly |
| --- | --- |
| Integrate free motion after the force sum | Constant |
| Update mass properties for k changed tanks | O(k) |
| Evaluate e engines and a surfaces with known exposure | O(e + a) |
| Recover loads on a tree of n parts | O(n) |
| Find components with n parts and b edges | O(n + b) |
| Sweep c contact constraints for s iterations | O(c × s) for independent rigid bodies |

Measure collision searches, aerodynamic exposure updates, matrix factorization and structural solves separately. Their costs depend on geometry and connectivity. A constant cost for pose integration still leaves a linear pass over a loaded tree.

Run independent groups of interacting bodies on separate workers. Use a stable order for force sums and simultaneous events. Measure the longest group as well as total worker time. A single large vehicle can determine the time for a tick.

### Simulation time and distance

Use a common clock for physics and scheduled events. Keep the elapsed time that the simulation still has to process. Limit the number of catch-up ticks per display frame. If the backlog grows, reduce the requested time acceleration and show the actual simulation rate. Never skip a release, a burn or an impact to clear the backlog.

| Condition | Action |
| --- | --- |
| Active thrust, drag, contact or control | Integrate the active state at fixed steps with event splits. |
| Two-body coast with no other force | Propagate the center directly from its orbital state and epoch. |
| Additional gravitational sources | Use a numerical orbit integrator with an error bound. |
| Stable contact with no input or change in support | Put the body to sleep. Wake it on a load, terrain or contact change. |

Before a coast, establish the next safe propagation interval. Check scheduled burns and staging times. Bound the time to atmospheric entry, terrain contact, an encounter or a change of gravity model. If the interval can contain an encounter, locate the first crossing or resume active integration before it. Endpoint distance checks can miss a complete flyby.

Keep attitude, angular momentum and resource state at the same epoch as the orbit. A two-body orbit solution gives only the motion of the center. Advance torque-free rotation separately. Resume active simulation if attitude changes affect forces or controls.

For close flight, use a common local frame for position and velocity. Store its epoch, origin and velocity. Subtract the same origin and velocity from all participants. Use inertial axes and constant frame velocity between frame changes. If the origin accelerates, subtract its acceleration from the equations of motion. Give the renderer camera-relative positions.

## 7. Add motion only where the vehicle needs it

For a tree of mechanisms, use reduced coordinates and the articulated-body algorithm. Keep one coordinate per independent joint motion. Solve loop closure and contact constraints explicitly. For a wheel, distinguish suspension travel, wheel spin and tire contact.

If the flight tests require elastic vibration, use the stiffness model from section 4. For a fixed mass distribution, solve the generalized eigenvalue problem for the elastic modes.

```text
K phi_j = w_j^2 M_struct phi_j
phi_j^T M_struct phi_j = 1
q_j'' + 2 zeta_j w_j q_j' + w_j^2 q_j = phi_j^T f
```

Here `M_struct` is the structural mass matrix. The mode shape is `phi_j`, the angular frequency is `w_j`, and the damping ratio is `zeta_j`. Exclude rigid motion. Select modes by their effect on the measured response at engines, sensors and mounts.

Use the deformed poses for thrust, aerodynamic forces and sensors. Include the motion of each mode in point velocities at release. When the mass distribution changes, check the modal frequencies against a new solution. Transfer displacement and velocity to the new basis before use. Verify the response against a beam with a known natural frequency. Check momentum at separation again.

### Elastic response in flight

The game uses one body for each connected tree. Each part can specify a [flexible mount](parts.md#flexible-mounts) to its parent. The [solver](../src/sim/elastic.crs) uses small displacements and rotations about the assembled shape. The mass and inertia of the body refer to this shape. A rigid mount can move with a flexible parent.

1. Sum the reactions from the leaves to the root. Reverse the sign of the reaction to get the load on each branch. Calculate the moment at the mount.
2. Divide each force or moment component by its stiffness. Add the relative motions from the root to each part. Include the displacement from rotation about each joint.
3. Remove the displacement of the center of mass. Remove the rigid rotation that has the same angular momentum as the displacement field for a unit time interval. Apply the same projection to the two bending shapes.
4. Calculate the mass matrix for the two shapes. Include the inertia of each part about its own center. Solve the two equations with the current mass distribution and a constant load over one physics tick.
5. Replace the static contribution of the two bending shapes with the calculated dynamic response. Keep axial displacement, shear, twist and the remaining bending components in static equilibrium.

The two shapes describe bending in the two transverse directions of each mount. For mount `i`, let `c_i = 1 / k_i` for bending stiffness `k_i`. Let `C` be the sum of these compliances. A unit change of one coordinate turns each mount by `c_i / C` radians about its corresponding transverse axis. Each coordinate has stiffness `1 / C`. The damping ratio is the mean of the mount ratios with weights `c_i / C`. The two principal axes of the projected mass matrix give the two independent oscillators. Each oscillator uses the closed form solution for a damped spring.

The two dynamic coordinates refer to the X and Z axes of the vehicle. For each side mount, rotate these axes through the smallest angle that aligns the stack axis with the mount normal. This rotation keeps the tangent to the tank circumference fixed. Use the same axes for loads, displacements and velocities. When opposite tanks bend equally away from the core, their contributions cancel. Each tank keeps its static deflection. A load on one tank can still bend the core.

A side decoupler supports the outer part along its length. Project the length of the decoupler onto the stack axis. Limit this span to the length of the shorter of the two attached parts. Divide the span by the outer part diameter. Use a minimum ratio `r` of one.

For bending about the tangent to the circumference, multiply the stiffness by `r²`. Divide the tangent component of each mode shape by `r`. Multiply the same component of the measured angle and angular speed by `r` before projection onto the modes. This keeps the stiffness of each mode at `1 / C`. Use the increased stiffness to calculate the elastic moment for the load check. The other bending stiffness, torsional stiffness, shear stiffness and axial stiffness stay the same.

For each type of stock side decoupler, the shear force and impulse limits increase in proportion to rail length. At the inner mount, reduce both limits by the fraction of the projected length that extends past the host. At the outer mount, multiply the shear limits of the attached part by `r`. For a flexible part, limit the continuous shear force to the force that gives 0.1 m of displacement. The two mounts can fail separately.

The solver makes a fixed number of passes over the part array per active flexible body. The calculation for multiple load paths between flights uses the static deflections described in section 4.

The engine, fins, pod instruments, exhaust and collision shapes use the local deflections. The contact search holds the part shape fixed in the body frame during each trial interval. The solver updates the continuous deflection before the first impact search of the tick.

For sustained contact, use the mean bending velocity over the support interval. Use the current bend as the equilibrium position for the support calculation. Use the current modal velocity and the displacement per unit force to predict the motion at the contact. Include the response of both modes in the effective mass. Each change in contact force or torque changes the velocity at all the contact points on that vessel. A fixed initial bending velocity can cause the contact forces to increase the vibration.

When the full rim touches the pad, keep the same four points on the rim. A short interval of duration `t` can correct a fraction `t / tick_duration` of the initial closing speed at a rigid support on an assembled vehicle. This permits small temporary penetration. It prevents an arbitrarily large mount load when the rim changes contact near the end of a tick. Calculate the full support force for gravity. Use the separate impulse calculation for touchdown.

An impact that leaves the tree intact can excite both modes. The increase in vibration energy is limited to the ground impact loss or half the nominal loss for each body in a two-body impact. The continuous mount check uses the larger of the applied and elastic bending moments at the start of each tick. A peak between ticks can escape this check. Each impact has a separate impulse check at the time of contact.

After fuel removal, project the motion about the new center of mass. At separation, [transfer the motion](../src/sim/elastic_transfer.crs) of each group to its new body. Apply opposite separation impulses at the same point in space. Check the remaining mounts on each body separately.

At the start of a coast, calculate the equilibrium with the external loads removed. Keep the loads from rotation. Continue physical ticks until the bending error is at most 10⁻⁸ rad and the angular speed of the modes is at most 10⁻⁷ rad/s. The orbit can then advance to the next event if the other conditions for time warp are satisfied.

The [tests](../tests/game/elastic.crs) compare the motion of the pod and tank with the analytical frequency of two free bodies connected by one rotational spring. They also check release momentum, load limits, impact energy, the saved vibration phase and the transition to a coast.

For the flight test, launch the 15-part preset with guidance off. After 120 ticks, apply full steering about the Z axis for eight ticks. Then release the control. Measure the lateral component of the exhaust direction in the body frame after removal of the gimbal command. It reached 0.745 mrad, reversed to −0.673 mrad and decreased to −0.026 mrad by tick 215. The rigid control gave zero. The test used 11 pairs of runs on one CPU core. Each run used the same executable and timed 600 ticks without drawing. The median of the per-run averages was 28.82 µs per tick with a rigid tank and 38.59 µs with the flexible tank.

## 8. Acceptance tests

Use the rocket from the design decision. Save the vehicle definition, timed inputs and initial state with the results. For the control run, use the same physical rocket with the fewest fixed sections. Subdivide the tanks to reach 10, 100, 1,000 and 10,000 parts. Preserve the mass distribution, outer shape, exposed surfaces, thrust points and physical mount locations. Keep the added cuts rigid.

| Test | Required observation |
| --- | --- |
| Straight ascent | The local poses of fixed parts stay constant. The center follows the constant-force solution within integration error. |
| Gimbal step and one booster cutoff | The angular acceleration agrees with the applied moment. The loads at common cuts agree across subdivisions. |
| Free fall and opposed thrust | Uniform free fall gives zero mount loads. Opposed axial forces give a load at the intervening cut. |
| Fuel drain | The material frame stays continuous. For constant exhaust speed and zero gravity, the speed gain converges to `v_e ln(M_start / M_end)`. |
| Overload and bracing | The 500 kN mount fails in the stack example. The parallel members carry the specified load fractions. |
| Spinning release | Every point keeps its velocity before ejection. Check total momentum about one common origin before and after the event. |
| Dock and release | A passive lock adds no kinetic energy. A release with an intact second path leaves one body. |
| Landing | The legs carry the vehicle weight at rest. The first strike identifies the correct part and produces the correct angular impulse. |
| Coast and return | The active and orbital states agree at handoff. A fast encounter between two sample times wakes both vehicles before contact. |

For a release without external impulse, target a relative error below `1e-10` in both momentum sums. Divide each error by the sum of the magnitudes of its contributions across the separated bodies. For angular momentum, count spin and orbital terms separately. If a scale is zero, check the absolute error against a declared tolerance in SI units.

### Vehicle size check

Run `make bench-vehicle`. Each run uses 48, 50, 100, 250, 500 and 1,000 parts. Each vehicle has a pod, a stack of spacers, a separator, a tank and an engine.

The program gives times in microseconds. The assembly time is the mean of ten rebuilds. The powered flight time is the mean of 60 ticks. The program measures a stage release, failure of all remaining joints and the first tick of debris motion separately. It checks the number of bodies after each separation. These times exclude rendering.

The last test drops the standard rocket from 1 m above the pad at 80 m/s. The program measures 300 ticks. It gives the total time, the slowest tick and the number of ticks that took more than 16.67 ms. Check the body count and the number of impacts after each run.

#### Cost of the first debris tick

The test used an AMD Ryzen Threadripper PRO 7995WX, Crust `7784a16` and the standard build options. Five runs of the control build at `baca7b9` alternated with five runs of the new build. Both builds used the same benchmark. The table gives the median times in milliseconds with eight threads, including the host. The last column gives one run of the new build with the host alone.

| Operation | Control | New | Host alone |
| --- | ---: | ---: | ---: |
| Mean powered tick for 1,000 parts | 12.95 | 0.67 | 0.48 |
| Failure of all remaining joints for 1,000 parts | 1.37 | 0.30 | 0.29 |
| First tick for 250 fragments | 36.05 | 2.41 | 6.84 |
| First tick for 1,000 fragments | 151.87 | 8.52 | 25.98 |
| Slowest tick in the pad test | 2.60 | 2.64 | 2.56 |

During powered flight, the simulation checks the range of motion of each part. It skips detailed terrain and launch site checks for parts that cannot reach the surface.

The first debris tick starts with all the spacers in contact. The collision search uses the width of each hull along the search axis. For two parts that start local motion at the same time, the search uses their relative acceleration. Each body has an index of its parts. Motion tasks update the bodies in place. The [allocation check](task-scheduling.md#task-storage-during-powered-flight) includes the first debris tick.

The pad test produced 12 bodies and 95 debris impacts in each run. In a separate check, each build saved the mission after the first tick with 1,000 fragments and after the 300 pad ticks. For each test, both builds and both worker settings gave identical files.

The first tick for 1,000 fragments exceeded the 16.67 ms interval on the host alone. The number of active bodies and candidate pairs affects the cost of each tick. The limit on contact refinement applies to each search.

### Timing experiment and decision

1. Record the CPU, compiler, build options, worker count and tick rate. Use a release build.
2. Replay the same timed flight at 60 Hz. Warm up the simulation before each run. Measure at least 10,000 active ticks per size across repeated runs.
3. Record median, 95th percentile and maximum wall time per tick. Report staging, contact and rebuild times separately. Keep these events in the full distribution.
4. Record the number of bodies, active contacts, solver iterations, part visits and allocations. Measure display time and simulated seconds per wall second separately.
5. Repeat with half the time step. Compare the trajectory, event times and peak loads with the control run.

Use one 1,000-part rocket in atmospheric flight for the timing target. On the recorded CPU, aim for a 95th percentile below 1 ms per physics tick. A 60 Hz clock gives 16.67 ms for a complete tick at normal speed. Check the maximum event cost and the backlog even if the percentile target passes.

Require a flight replay with correct loads and separation before adding elastic modes. If the timing target fails, use the measured cost of each phase to select the next experiment. The stack experiment in section 1 establishes only the convergence cost of its joint model.

## References

- [Felipe Falanghe on vehicle physics in KitHack](https://www.reddit.com/r/KerbalSpaceProgram/comments/1hft3i1/ama_with_felipe_harvester_falanghe_creator_of/) describes separate systems for rigid motion and internal loads.
- [PhysX joint configuration](https://nvidia-omniverse.github.io/PhysX/physx/5.4.1/docs/Joints.html) describes convergence and mass ratios in iterative joint solvers.
- [MuJoCo computation](https://mujoco.readthedocs.io/en/stable/computation/index.html) describes rigid-body dynamics, inverse dynamics and contact constraints.
