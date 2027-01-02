<!-- SPDX-License-Identifier: Apache-2.0 -->

# Joint convergence and vehicle cost

[Research record](README.md) · Results apply to the test conditions in this report.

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

## Elastic response

For the flight test, launch the 15-part preset with guidance off. After 120 ticks, apply full steering about the Z axis for eight ticks. Then release the control. Measure the lateral component of the exhaust direction in the body frame after removal of the gimbal command. It reached 0.745 mrad, reversed to −0.673 mrad and decreased to −0.026 mrad by tick 215. The rigid control gave zero. The test used 11 pairs of runs on one CPU core. Each run used the same executable and timed 600 ticks without drawing. The median of the per-run averages was 28.82 µs per tick with a rigid tank and 38.59 µs with the flexible tank.

## Vehicle size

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
