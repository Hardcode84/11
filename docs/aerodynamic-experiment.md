# CPU test of aerodynamic exposure

Run `make bench-aero`. For a test with one worker, run
`./build/aero-bench --single-worker --test`. The [test](../experiments/aero/bench.crs)
uses the vehicle assembly code and the Crust task pool. Flight still uses
[the part force model](../src/sim/forces.crs).

## Test conditions

Represent each part, including the capsule and engine, by its parallel
cylinder. Use the radius, height, position and center of mass from assembly.
Use one air velocity for the vehicle. Measure pitch from the positive vehicle
axis. Test pitch angles from 0 to 90 degrees in steps of 1 degree. At each
step, use the next azimuth in the sequence 0, 27, 54, 81, 108, 135, 162 degrees.
Repeat the sequence.

Project the cylinders onto a plane perpendicular to the velocity. Omit a
top face if the axial parent above it covers the full face. Use the first
surface on each ray. For a unit outward normal **n** and a unit direction
**v** of motion through the air, use the following pressure load per unit
dynamic pressure on projected area dA.

```
dF = -2 (n · v) n dA
dM = (surface position - center of mass) × dF
```

This law isolates errors in exposure and integration. The test excludes
skin friction, wakes, lift from circulation, rotation and deformation.
A surface behind another part receives zero pressure at all distances.
Use separate measurements or reference data to validate a flight model.

## Integration and tasks

- **Pixels.** Use the depth at each pixel center to select the part.
  Fit a fixed number of pixels to each axis or increase the number along
  the long axis to keep approximately equal spacing.
- **Spans.** Cut each cylinder at the scanline. Sort the intervals by
  their start position. Keep the intervals that intersect the current
  position. Split at each start, end and change from a cap to a wall.
  The cylinders have disjoint interiors. Thus the nearest surface stays
  the same within each span. Its normal is constant along the span.
  Use the midpoint to integrate force and moment exactly along this axis.
  Across the rows, split at each cylinder edge and use two Gauss points
  per interval.
- **Tasks.** Use one projection grid. Divide the grid into square tiles
  or into bands of full rows. The last tile can be smaller. Assign the
  tiles to at most eight tasks. Each tile has separate storage. Add the
  loads for each part in tile order.

The test checks the area, force and moment of a stack against a continuous
cylinder. It checks the force on a tank behind a booster. It then reverses
the flow and checks that the tank hides the booster. For the same division of work, the serial
and task results must agree exactly. For different divisions, the sum of
absolute area differences and force and moment difference magnitudes must
stay below 1e-7 in the test units.

## Measurements

These results use a Ryzen Threadripper PRO 7995WX with CPU affinity 8–15.
Use `taskset -c 8-15 ./build/aero-bench --test` on a machine with these CPUs.
Each time is the median of the specified percentile from three runs.
For each method, do one warm-up. Then time 101 evaluations of the
vehicle with one booster or 51 evaluations of each other case. The clock includes
projection, assignment to tiles, integration, task waits and reduction.
It excludes assembly and the rest of the physics step.

The first vehicle has 12 long tanks, a capsule, an engine and one booster
on the last tank. Times use 70 degrees of pitch and 15 degrees of azimuth.
At this angle the dense grid uses 36 square tiles. The error columns give
the maxima over the angle sweep. The reference uses 1,024 transverse
intervals and the same span solver. Divide the sum of the force error
magnitudes on the parts by the magnitude of the reference net force.
Divide the net moment error magnitude by the same force to get an equivalent
lever arm.

| Method | Median µs | 95th percentile µs | Part force error | Lever arm error |
|---|---:|---:|---:|---:|
| 32 × 32 fitted pixels | 22 | 22 | 22.08% | 777.74 mm |
| Dense pixels, 32 across, serial | 468 | 504 | 1.60% | 61.47 mm |
| Dense pixels, square tasks | 105 | 192 | 1.60% | 61.47 mm |
| 16 span intervals, serial | 19 | 20 | 0.120% | 2.86 mm |
| 16 span intervals, square tasks | 29 | 69 | 0.120% | 2.86 mm |
| 16 span intervals, row tasks | 16 | 27 | 0.120% | 2.86 mm |
| 32 span intervals, square tasks | 48 | 88 | 0.038% | 0.98 mm |
| 32 span intervals, row tasks | 19 | 37 | 0.038% | 0.98 mm |

A second vehicle has three long tanks and six boosters. With 16 intervals,
its maximum part force error was 0.213% and its lever arm error was 1.12 mm.
The span tests require less than 1% part force error and less than 5 mm of
lever arm error on both vehicles.

### Thin sections

Use the [125 mm test section](../benchmarks/parts/spacer.crs) between the
capsule and engine. This test measures the cost of many part boundaries.
Use eight transverse intervals. The table gives median times in µs.

| Parts | Pitch | Serial | Square tasks | Row tasks |
|---:|---:|---:|---:|---:|
| 100 | 70° | 49 | 35 | 32 |
| 100 | 1° | 48 | 48 | 33 |
| 500 | 70° | 223 | 123 | 141 |
| 500 | 1° | 246 | 228 | 142 |
| 2,000 | 70° | 909 | 431 | 500 |
| 2,000 | 1° | 945 | 836 | 507 |

At 1 degree, only four square tiles contain the 2,000 parts. An initial
test examined every part in the tile at every span boundary. In three
alternating runs the median time fell from 59.35 ms to 0.82 ms after
removal of covered caps and use of the active intervals. Many overlapping
intervals can still increase the work. Each distinct transverse edge also
adds an integration boundary. The thin sections share the same two edges.

### Side mounts

Use 24 long tanks with one booster on each tank. Use 70 degrees of pitch,
11 degrees of azimuth and 16 transverse intervals. First, align the
boosters in one column. Then move each successive booster one slot around
the axis. The second vehicle has more distinct transverse edges. The wider
projection also reduces the number of square tiles from 70 to 32. The
serial test uses the same number of rows for both vehicles.

| Mounts | Serial µs | Square tasks µs | Row tasks µs |
|---|---:|---:|---:|
| Aligned | 87 | 50 | 29 |
| Staggered | 164 | 59 | 58 |

The table gives median times. With staggered boosters, the 95th
percentile was 164 µs for squares and 65 µs for row tasks.

## Selection

For small stacks, use one span pass to minimize variation in step time.
For large stacks, use row tasks if the projection is short. Square tiles
reduce the number of parts per task when the projection is long. A long
projection alone is insufficient to select square tiles. A single tank
can cross many tiles and cause repeated work.
