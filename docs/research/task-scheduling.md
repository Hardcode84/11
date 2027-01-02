<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight task measurements

[Research record](README.md) · Results apply to the test conditions in this report.

Use `make bench-scheduling` on Linux x86-64. Use the supplied ascent controller. The command builds a separate executable. It runs the test once with the default pool. To select a pool width, use `make bench-scheduling WORKERS=8`.

Each flight uses the preset vehicle and 18,000 ticks. The first test uses one script. The second test adds seven scripts. Each additional script increments a private counter at each tick. The last test replaces the seven counters with longer callbacks. Each callback does 1,500 iterations of `v = (v + 2 / v) / 2` in double precision per tick.

The test checks the number of bodies, the tick count, the mount condition, both apsides and the state of each observer. It discards one flight and measures five more flights for each case. The clock starts after ignition and stops before the orbit checks. For complete flights, the test reports the minimum, median and maximum times.

All tests exclude drawing, Vulkan, file access, compilation and script initialization. The complete flight test calls `simulateFlight` once per flight. The final 144 ticks occur after engine cutoff. Thus this test produces no exhaust tasks. Earlier tests used 7,500 ticks before the change in planet size. In a separate test with one tick per call, the same flight with one script required 7,045 exhaust groups and 24,401 exhaust tasks.

## Crust ba8945b

The test used game revision `a35ece2`, Linux, a Threadripper PRO 7995WX
and LLVM at `-O3`. Only the Crust revision changed. The new
[scheduler](../../crust/lib/tasks/README.md) can select an idle worker
that shares the L3 cache of the requesting thread. It can also delay
the first steal if the owner completes short tasks quickly. This
comparison includes two compiler changes to aggregate returns.

Each row gives the median of two process medians for the one-script
ascent. The order was old, new, new, old. The four CPU masks ran in
parallel on separate physical cores. Each group of eight adjacent
cores shares one L3 cache. The pool width includes the host.

| Placement | CPUs | Width | d981a09, s | ba8945b, s | Time change |
| --- | --- | ---: | ---: | ---: | ---: |
| Fixed | 0–7 | 8 | 7.319 | 7.216 | −1.4% |
| Fixed | 16–31 | 16 | 9.984 | 7.760 | −22.3% |
| Fixed, alternate caches by thread | 48–63 | 16 | 9.873 | 7.781 | −21.2% |
| OS placement on two caches | 32–47 | 16 | 7.507 | 7.682 | +2.3% |

With fixed placement on CPUs 16–31, CPU time fell from 285 to 254 s.
Voluntary context switches fell from 2.43 to 1.97 million. Both
measurements include startup and all six flights. With OS placement
on CPUs 32–47, the two new medians were 7.541 and 7.824 s. The old
medians were 7.497 and 7.517 s. The change in this case was smaller
than the spread between the two new results.

With the full set of 192 logical CPUs available, the game selected
16 participants. In the first pair, the median fell from 9.593 to
9.129 s (4.8%). This pair ran during other benchmarks. After those
benchmarks stopped, the test ran in reverse order. The median fell
from 8.166 to 7.900 s (3.3%). Use these results for a launch with
default CPU placement. The 22% reduction required fixed placement
in this test.

### Scripts and physical warp

The two scheduling tests ran at the same time. The old build used
CPUs 64–79. The new build used CPUs 80–95. Each participant had a
fixed core. Each build ran once. Different cores can affect the result.

| Case | d981a09 | ba8945b |
| --- | ---: | ---: |
| One script, median flight time | 10.201 s | 7.630 s |
| Eight scripts with counters, median flight time | 10.248 s | 7.554 s |
| Eight scripts with long callbacks, median flight time | 9.853 s | 7.375 s |
| One script, mean time for 200 ticks | 100.75 ms | 81.86 ms |
| Eight scripts with counters, mean time for 200 ticks | 104.91 ms | 78.82 ms |

For groups of 200 ticks, all 900 updates in each build took more than
16.67 ms. The two cases each used 450 updates. The simulation alone
exceeded the time available for a frame at 60 Hz.

### Vehicle and debris

The [vehicle test](../../benchmarks/vehicle.crs) used fixed placement on
CPUs 64–79. There were eight pairs of runs. The new build ran first
in the last four pairs. The table gives the median for each build.

| Case | d981a09 | ba8945b |
| --- | ---: | ---: |
| 1,000 parts, mean powered tick over 60 ticks | 696 µs | 634 µs |
| First tick after separation into 1,000 bodies | 5.118 ms | 4.522 ms |
| Pad impact, 300 ticks | 205.76 ms | 170.99 ms |
| Longest tick in each pad impact | 2.081 ms | 1.709 ms |

All 16 pad tests ended with 11 bodies and 64 debris impacts.
All 4,800 pad ticks took less than 16.67 ms each.

### Task groups and oneTBB

The [oneTBB comparison](scheduler-locality.md#comparison-with-onetbb)
used the same clients and six runs per case with base CPU 80.
The OS selected the core for each thread. Each value is the median
time per group in µs, including a share of process startup.

| Width | Tasks | d981a09 | ba8945b | oneTBB 2023.3.0 |
| ---: | ---: | ---: | ---: | ---: |
| 8 | 8 | 0.849 | 0.499 | 0.393 |
| 8 | 128 | 10.786 | 4.643 | 5.229 |
| 16 | 8 | 1.597 | 0.296 | 0.803 |
| 16 | 128 | 26.757 | 4.531 | 10.280 |

The owner can complete all the empty tasks. A second test used the
[callback benchmark](../../crust/benchmarks/tasks/groups.py) with the
game LLVM adapter, CPUs 8–15 and six runs. For eight tasks with 128
integer iterations each, Crust `ba8945b` took 2.174 µs per group and
oneTBB took 1.423 µs. At 2,048 iterations, the times were 4.370 and
7.102 µs. These comparisons measure separate task groups. Use the
flight tests to estimate the effect on simulation time.

## Pool width and CPU placement

See the [local wake experiment](scheduler-locality.md) for the comparison
with oneTBB and the tests with fixed cache groups.

The game uses up to 16 participants, including the host. The forecast
tool still uses up to two. The control was game revision `01153c3`.
Both builds used Crust `d981a09` on a Threadripper PRO 7995WX.
Each group of eight adjacent physical cores on this CPU shares one
L3 cache. All tests below used one hardware thread per physical core.

### Fixed CPU placement

The [affinity helper](../../crust/benchmarks/tasks/affinity.py) assigned
one core to each participant. The ascent test used the first case of
[the scheduling benchmark](../../benchmarks/scheduling.crs). The three
processes ran at the same time. The table gives the median of five
flights after one warm-up flight.

| Participants | CPUs | L3 caches | Ascent time, s |
| ---: | --- | ---: | ---: |
| 8 | 0–7 | 1 | 7.206 |
| 8 | 64–67 and 72–75 | 2 | 9.763 |
| 16 | 80–95 | 2 | 9.636 |

With two L3 caches, the median decreased by 1.3% at width 16.
The ranges of the five flights overlapped. With eight participants
on one L3 cache, all five flights finished in less than 7.27 s.

The [vehicle benchmark](../../benchmarks/vehicle.crs) used CPUs 0–7,
0–3 and 8–11, or 0–15. Each row gives the median of six runs.
The test reversed the order of the three configurations after each
round. Each powered test measured 60 ticks. The pad drop used 300 ticks.

| Measurement | 8 on one L3 | 8 on two L3 caches | 16 on two L3 caches |
| --- | ---: | ---: | ---: |
| Powered tick, 48 parts, µs | 237 | 279 | 279 |
| Powered tick, 1,000 parts, µs | 591 | 668 | 662 |
| First debris tick, 1,000 parts, ms | 4.77 | 5.60 | 4.77 |
| Pad drop, ms | 164 | 200 | 201 |

### Linux thread placement

With the same CPU mask (48–63) and no individual thread assignments,
the median ascent took 9.105 s at width 16 and 7.454 s at width 8.
The test ran width 16 first. On CPUs 0–15, eight runs at each width
in alternating order gave a median first debris tick of 4.27 ms
at width 16 and 5.47 ms at width 8 for 1,000 parts. The median
powered tick increased from 645 to 663 µs. No pad drop tick exceeded
16.67 ms.

The complete scheduling benchmark ran on separate CPU masks. Linux
could move each thread within its mask. The two runs overlapped.
These results include the effects of CPU placement. The order of
the ascent times changed in the test with the same mask above.

| Measurement | 8 on CPUs 16–31 | 16 on CPUs 32–47 |
| --- | ---: | ---: |
| Ascent only, median s | 9.190 | 7.426 |
| Ascent and seven counters, median s | 9.183 | 7.399 |
| Ascent and seven long callbacks, median s | 7.863 | 7.950 |
| 200 ticks with one script, mean ms | 100.18 | 89.44 |
| 200 ticks with eight scripts, mean ms | 96.15 | 89.08 |

At both widths, all 900 groups of 200 ticks exceeded the 16.67 ms frame
budget. The larger pool alone cannot sustain this warp rate in powered
flight.

## Crust d981a09

The scheduling test reports the [pool width](../development.md#task-execution).
On Linux, a test with an affinity mask of two CPUs started seven worker
threads before the change. With `available_parallelism()`, the game starts
one worker thread for this mask. With one CPU, the host runs all tasks.

The [pressure calculation](../../src/aero/native/reduction.crs) keeps a task
handle for each child until the parent takes its event. The root has no
parent. The host drops the root handle and waits for the scope to finish.
This wait also protects the input and output buffers if submission fails.
GPU uploads still require an external event for the Vulkan fence.

### Child task completion

Use `make bench-aero` to check the [adaptive trees](aerodynamic-adaptive.md).
For each child, the test calls `task_poll!` once before it adds a dependency.
A completed child needs no event. A pending child needs an event even
if the child finishes before the parent starts. Crust checks the event
again when it registers the parent.

On CPUs 16–23, the single booster and six booster tests gave zero early
completions for 12,801 children in the timed passes. A separate flight
test used the eight tiles of the flight grid. It checked the first child
of each pair after submission of the second child. No first child had
finished in 19,920 passes during pressure, script, staging, landing and
impact checks. Thus the flight code uses the dependency check in Crust
and omits the extra poll.

## Crust 43985ee

The [game build](../../compile.crs) uses the Crust LLVM task adapter at
`-O3`. The adapter supplies the atomic operations for the task pool.
The raw library builds use the standard LLVM entry point.

The [executor](../../src/native/jobs.crs) submits one batch for each
independent group. Each index keeps its own task and can yield.
If the pool rejects the batch, no task in that batch starts.
The [upload tasks](../../src/native/draw.crs) wait for the GPU event.
They report completion through their scope. The
[pressure calculation](../../src/aero/native/reduction.crs) keeps a
completion event for each input to a reduction.

### Cost of a synchronous group

This test used eight physical cores on one L3 cache of a Threadripper
PRO 7995WX. Each call to `runBatch` included scope creation, submission,
execution and the join. Each task incremented a separate counter on
its own cache line. For each group size N, the test ran
`floor(131072 / N)` groups and checked each counter. The test reversed
the order of the four builds after each run.

Each cell gives the median of ten process means in microseconds per group.

| Tasks | c67f293 with handles | 43985ee with handles | 43985ee detached | 43985ee batch |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 0.390 | 0.226 | 0.183 | 0.182 |
| 8 | 2.856 | 1.048 | 0.854 | 0.927 |
| 52 | 15.422 | 9.835 | 8.406 | 6.286 |
| 128 | 36.071 | 26.054 | 22.886 | 12.913 |

### Flight at 18,000 ticks

The control used game revision `52c3653`. Both builds used the same
vehicle, scripts and flight checks. The two processes ran at the same
time. The [Crust affinity helper](../../crust/benchmarks/tasks/affinity.py)
assigned one physical core to each thread. The control used CPUs 0 to 7.
The updated game used CPUs 16 to 23. Each group shared one L3 cache.
Use a timeout of at least 300 seconds on this system. The default
120-second timeout in the Crust flight driver stops the test too early.

The first three rows give median flight times. The next two rows give
means for 450 groups of 200 ticks. The last three rows include all warm-up
flights and setup time.

| Measurement | c67f293 | 43985ee with batches |
| --- | ---: | ---: |
| Ascent only, ms | 7293.32 | 7108.30 |
| Ascent and seven counters, ms | 7442.34 | 7067.33 |
| Ascent and seven long callbacks, ms | 7583.16 | 7302.10 |
| 200 ticks with one script, ms | 79.77 | 78.36 |
| 200 ticks with eight scripts, ms | 80.79 | 77.48 |
| Elapsed time, s | 220.97 | 213.51 |
| CPU time, s | 1152.36 | 1177.22 |
| Voluntary context switches | 13,015,077 | 9,699,108 |

The new build used more CPU time and had fewer voluntary context
switches. Crust polls for ready work before it puts a thread to sleep.
In both builds, all 900 groups of 200 ticks exceeded the 16.67 ms frame
budget. The game must still reduce the effective warp rate during
powered flight.

## Task storage during powered flight

The [executor](../../src/native/jobs.crs) opens one Crust scope for each synchronous group of tasks. Crust keeps storage for reuse after a scope closes. The host waits for all submitted tasks before it releases the input and output buffers. This rule also applies if a submission fails. GPU transfers use a separate scope.

Each force calculation uses at most 16 tasks. Each task processes a range of active parts. The last range can have fewer than four parts. The simulation adds the results in launch order.

Use the [vehicle size check](../vehicle-physics.md#vehicle-size-check) to measure heap allocations. In a single-worker run, count calls to `malloc`, `calloc`, `realloc`, `aligned_alloc` and `posix_memalign` between the two clock readings for each operation.

At all six sizes, the ten assembly operations used 170 allocations. The 60 powered ticks, stage release, joint failures and first debris tick used zero allocations. The previous motion tasks used 80 allocations for temporary copies of the world on the first debris tick.

## Replay time for 200 ticks

The [scheduling benchmark](../../benchmarks/scheduling.crs) calls [simulateFlight](../../tests/harness/replay.crs) once for each group of 200 ticks. It includes the exhaust calculations for the last 144 ticks of each update. Each flight has 90 full updates.

The test reports the mean and longest update times. It counts updates that took more than 1/60 s. Each case has 450 full updates in five flights. The test supplies a fixed number of ticks. It excludes frame pacing. The interactive update also checks the time after each batch and updates the exhaust for each tick of powered flight.

## Worker notification in Crust 044a9c2

The first task in a queue requests a worker. When a worker takes a task, it can request another worker for the remaining tasks. The scheduler accounts for workers already on their way. Workers search the queues outside the lock for the idle list. After useful work, a worker polls its wait word before it sleeps.

The test used game revision `57d5514` on a Ryzen Threadripper PRO 7995WX. The [Crust flight driver](https://github.com/Hardcode84/9/blob/044a9c22d6bee9f19b7f9854c6cde05e46c3a833/benchmarks/tasks/flight.py) assigned the host to CPU 8 and seven workers to CPUs 9 through 15. These CPUs share one L3 cache. The driver ran both builds in order and then in reverse order without performance counters. Each cell gives two median flight times in milliseconds.

| Flight | d0e1090 | 044a9c2 | Time reduction |
| --- | ---: | ---: | ---: |
| Ascent only | 91.34, 91.18 | 71.56, 72.62 | 21% |
| Seven counters | 186.83, 186.21 | 104.74, 104.69 | 44% |
| Seven longer callbacks | 284.75, 284.85 | 238.23, 240.08 | 16% |

For 200 ticks with seven counters, the mean update time fell from 6.13–6.16 ms to 3.53–3.63 ms. All updates finished within 1/60 s. In a separate test, each thread had a different L3 cache. The mean fell from 13.67 to 7.73 ms.

Across all cases in one process, voluntary context switches fell from about 2.76 million to 0.51 million. Mean system CPU time fell from 5.95 to 1.04 s. Mean user CPU time rose from 13.48 to 18.03 s. Total CPU time fell by about 2%.

### Worker activity

Separate diagnostic builds counted operations per thread. The table gives mean counts per flight with seven counters. The probes counted one warm-up flight and five measured flights. The new worker notification counts exclude shutdown signals. A worker can receive a notification while it polls. Only a worker that entered the sleep state needs a kernel wake call.

| Operation | d0e1090 | 044a9c2 |
| --- | ---: | ---: |
| Notifications to idle workers | 92,340 | 48,984 |
| Notifications followed by no task before the next idle period | 50,183 | 18,000 |
| Kernel wake calls for workers | 92,340 | 13,583 |
| Kernel wake calls for the idle list lock | 82,383 | 12,283 |
| Inbox lock acquisitions | 2,023,970 | 0 |

All tasks in this replay entered the host queue. The new scheduler checks an empty inbox with an atomic read. The Vulkan upload path still uses an inbox for external completion.

### Cost of polling

A diagnostic build set `TS_POLL_LIMIT` to zero. The standard limit is 12,288 checks. The table gives median elapsed times in milliseconds on the same CPUs. Each column used a separate timing run.

| Flight | Standard limit | No polling |
| --- | ---: | ---: |
| Ascent only | 74 | 62 |
| Seven counters | 103 | 90 |
| Seven longer callbacks | 233 | 316 |

With seven counters, disabling polling reduced mean CPU time per flight from 462 to 149 ms. With longer callbacks, it reduced CPU time from 1,606 to 1,147 ms but increased elapsed time by 36%. Keep both loads in the comparison when changing the polling limit.

To repeat the revision comparison in the source tree, save each benchmark executable in `build` after you compile it with its Crust revision. Check the CPU layout first. Use eight physical cores that share one L3 cache.

```sh
lscpu -e=CPU,CORE,CACHE
taskset -c 8-15 python3 crust/benchmarks/tasks/flight.py build/bench-d0e1090 build/scheduling-bench
```

## Cost of worker notification in Crust d0e1090

The tests used game revision `7a0a2dc`, Crust `d0e1090` and a Ryzen Threadripper PRO 7995WX. The host ran on CPU 8. The seven workers ran on CPUs 9 through 15. All eight CPUs share one L3 cache. The probes used a separate executable for each measurement.

### Effect of the profiler

Use the elapsed time from the benchmark before you enable performance counters. The following test ran the same executable with seven counter scripts. It ran the four cases in order, then in reverse order. Each cell gives a median flight time in milliseconds.

| Events in `perf stat` | First run | Second run |
| --- | ---: | ---: |
| Run directly | 190 | 188 |
| Task clock, context switches, CPU migrations | 205 | 204 |
| Cycles, instructions, cache misses | 224 | 222 |
| Both sets | 221 | 223 |

In a separate test, `perf stat --null` gave 189 and 188 ms. With both event sets, the median delay from a wake request to a worker response increased from 3.02 to 5.37 µs. The fraction of notifications followed by no work increased from 54% to 61%. Use separate runs for timing and event counts. A fixed correction cannot account for the change in task distribution.

The following tests ran without `perf`. The first two columns use the same eight CPUs. The old pool width was seven. The new width was eight. The last column uses only CPU 8. Times are medians in milliseconds.

| Flight | 934992e | d0e1090 | d0e1090, host alone |
| --- | ---: | ---: | ---: |
| Ascent only | 167 | 90 | 41 |
| Seven counters | 210 | 189 | 57 |
| Seven longer callbacks | 339 | 285 | 815 |

### Work after each notification

The host recorded the worker and group for each notification. Each worker recorded its first task before it became idle again. Match the records in sequence for each worker. The table shows the last measured flight. A notification can reach a worker before the worker enters the kernel wait. The counts include these notifications.

| Flight | Notifications | First task in same group | First task in later group | No task |
| --- | ---: | ---: | ---: | ---: |
| Ascent only | 41,834 | 5,997 | 6,945 | 28,892 |
| Seven counters | 94,027 | 36,442 | 6,565 | 51,020 |
| Seven longer callbacks | 88,870 | 53,156 | 1,614 | 34,100 |

With seven counters, the kernel woke a waiting thread 82,488 times. In 45,891 of these cases the worker became idle again without a task. The first notification in each script group led to work in that group 7,372 times out of 7,500. For the fourth notification, the result was 1,588 out of 7,490. With longer callbacks, the fourth notification led to work in that group 7,444 times out of 7,500.

The median flight with seven counters took 189 ms without internal probes, 195 ms with counts and 205 ms with timestamps. In one timed flight, the host spent 28 ms acquiring `park_lock`, 62 ms changing the worker state and requesting a wake, and 27 ms releasing the lock. Of this total, 63 ms corresponded to notifications followed by no task. Changing the notification policy can change which worker gets the next task.

### Contention during submission

In `crust/lib/tasks/queues.crs`, the host holds `park_lock` during the wake call. Each worker needs the same lock for its final queue search before sleep. A contended unlock can cause a second wake call for the lock itself.

A separate probe counted operations per thread. The means include startup, one warm-up flight, five measured flights and shutdown. With seven counters, the pool made 92,370 worker wake calls per flight. It made another 82,461 wake calls for `park_lock`, of which 38,598 woke a waiter. It took 2.02 million inbox locks. Only 112 inbox lock wakes reached a waiter.

In this replay, only the host submitted work. A test build checked this condition and stopped if a task could not enter the host queue. Checking only that queue during the last search under `park_lock` reduced the median from 195 to 163 ms. The full scheduler must also find tasks from other workers and external completions.

### Effect of suppressing notifications

The test still submitted every task. The host ran ready tasks during the join. Active workers could still take tasks. The middle column kept all script notifications and omitted notifications for part forces and body motion. The last column also omitted script notifications. Times are medians in milliseconds.

| Flight | Standard | Omit physics notifications | Omit all three types |
| --- | ---: | ---: | ---: |
| Ascent only | 91 | 48 | 41 |
| Seven counters | 189 | 134 | 56 |
| Seven longer callbacks | 285 | 249 | 807 |

With seven counters, omitting only force notifications gave 151 ms. Omitting only motion notifications gave 173 ms. A separate run used one tick per call to include exhaust. Of 24,335 exhaust notifications, 12,941 led to no task. Keeping script and exhaust notifications and omitting the two physics notifications reduced the median from 253 to 202 ms.

The command, throttle and body count matched the reference at every tick for courses of 0° and 30°. The stage times and reported apsides also matched. These tests used the preset vehicle. Before changing the game, check large vehicles and groups with more detached bodies. A worker that gets no notification can stay asleep while the host executes the group.

## Host participation in Crust d0e1090

The following host participation tests used both sets of performance counters. For flight times without the counters, see [Effect of the profiler](#effect-of-the-profiler).

The pool width now includes the host. The host puts ready tasks on its own queue. Workers can take tasks from that queue. During `event_join`, the host can run ready tasks from the pool. At width one, the host runs all tasks. The game signals the external event for a GPU submission before it joins the upload group. Thus the host can run the uploads even at width one.

The tests used the benchmark from game revision `55e4201` on a Ryzen Threadripper PRO 7995WX. A diagnostic build assigned the host to CPU 8 and seven worker threads to CPUs 9 through 15. These CPUs share one L3 cache. The old width was seven. The new width was eight. Each cell gives the median flight time in milliseconds for each of two runs.

| Flight | Crust 934992e | Crust d0e1090 |
| --- | ---: | ---: |
| Ascent only | 255, 258 | 124, 122 |
| Ascent and seven counters | 279, 279 | 224, 222 |
| Ascent and seven longer callbacks | 427, 429 | 346, 346 |

A separate test added an eighth worker on CPU 16. The following table gives one median per case. The first two revisions used width eight. The last revision used width nine. Revision `163320d` changed the storage for dependencies and the return of memory to other threads. Revision `d0e1090` added host participation.

| Flight | 934992e | 163320d | d0e1090 |
| --- | ---: | ---: | ---: |
| Ascent only | 282 | 264 | 152 |
| Ascent and seven counters | 364 | 363 | 307 |
| Ascent and seven longer callbacks | 439 | 437 | 384 |

The next test used `d0e1090` with the host on CPU 8. Each additional worker used the next CPU in sequence. The table gives median flight times in milliseconds.

| Width | Ascent only | With counters | With longer callbacks |
| ---: | ---: | ---: | ---: |
| 1 | 41 | 56 | 817 |
| 2 | 65 | 78 | 525 |
| 4 | 93 | 111 | 415 |
| 8 | 124 | 224 | 346 |

For 200 ticks with seven counters, the mean update time fell from 9.37 to 6.98 ms on CPUs 8 through 15. Both revisions finished all 185 updates within 1/60 s. A second test used CPUs 8, 16, 24, 32, 40, 48, 56 and 64. Each CPU had a different L3 cache. In two runs, the old revision exceeded the interval 90 and 87 times. The new revision finished all updates within the interval. Its longest update took 16.17 ms.

### Remaining costs at width eight

A separate trace on CPUs 8 through 15 recorded each task callback. With one script, the host ran 23,660 of 41,839 tasks. The median time for a group with one script was 1.76 µs. With seven longer callbacks, script callbacks overlapped in all 7,500 groups. The mean peak number of concurrent callbacks per script group was 6.98.

With seven counters, the host ran 41,496 of 96,170 tasks. The flight took 234 ms. The host spent 144 ms in submission and 52 ms in the join. Within the groups, 86 ms elapsed between callbacks with no callback in progress. Of this time, 81 ms coincided with submission.

A second diagnostic build measured the calls inside `launchLanes`. In a flight of 243 ms with seven counters, the host spent 164 ms in submission. Queue insertion took 6 ms. Worker notification took 145 ms. This included 33 ms to check the idle list and acquire the lock, and 69 ms in 87,581 wake calls. Each task can still cause a wake request before the host starts the join. Check both callback loads when you change the notification policy.

## Earlier tests with Crust 2ae54cf and 934992e

The test used game revision `e269166`, the Crust C backend, GCC and a Ryzen Threadripper PRO 7995WX. Both Crust revisions used eight workers. The table gives the median time per flight in milliseconds. Each cell for unrestricted placement gives the median of three process medians. Each CPU set test used one process per configuration.

| CPU set | Scripts | Crust 2ae54cf | Crust 934992e |
| --- | ---: | ---: | ---: |
| All CPUs | 1 | 421 | 413 |
| All CPUs | 8 | 407 | 342 |
| 8–16 | 1 | 252 | 259 |
| 8–16 | 8 | 251 | 300 |
| 8,16,24,32,40,48,56,64,72 | 1 | 434 | 416 |
| 8,16,24,32,40,48,56,64,72 | 8 | 4,716 | 567 |

The CPU set tests used a diagnostic build that selected the script count at startup. The unrestricted tests used the benchmark executable. For comparison, the same replay before the task migration (game revision `4ff1015`) took 20 ms with one script and 155 ms with eight scripts in one unrestricted test. That build used SDL workers for additional scripts.

The operating system could move threads within each set. CPUs 8 through 15 share one L3 cache. The last set contains one CPU from each of nine L3 caches. Check the cache layout before you select CPUs on a different machine.

```sh
lscpu -e=CPU,CORE,CACHE
taskset -c 8-16 ./build/scheduling-bench --test
taskset -c 8,16,24,32,40,48,56,64,72 ./build/scheduling-bench --test
perf stat -e task-clock,context-switches,cpu-migrations,cycles,instructions ./build/scheduling-bench --test
```

With eight scripts and the last CPU set, the old revision took 519 to 5,943 ms per measured flight. The new revision took 557 to 643 ms. In a separate sample of two slow flights on CPUs 10,18,26,34,42,50,58,66,74, `perf` attributed 72% of user cycles to the atomic load, 9% to its linkage entry and 16% to the lock function. Of 1,015 host stacks in the lock function, 565 came from worker notification and 421 from inbox insertion.

The old lock in `crust/lib/tasks/storage.crs` repeatedly read the lock until it could acquire it. A delay on the thread that held the lock kept other CPUs busy. The new lock checks the state up to 16 times. It then uses a platform wait on a contended lock. This change reduced the long delays in the stress test. Ordinary flight times still vary. With eight scripts and unrestricted placement, the three process medians were 398 to 443 ms before the update and 337 to 487 ms after it.

## Cost of a task group

In this earlier test, `runBatch` opened a scope for each group. It submitted each task, closed the scope and waited for completion. In `crust/lib/tasks/queues.crs`, the host puts each task into an inbox and signals an idle worker if one is available. The worker searches the queues again before it sleeps. The host can also sleep in `event_join`.

The following measurements used Crust `934992e` and CPUs 8 through 16. A diagnostic build recorded the counter before and after each operation in `runBatch`. The table gives mean host times in milliseconds per flight after warm-up. Submission and wait times include work that workers did at the same time.

| Scripts | Work | Groups | Tasks | Submit | Wait |
| ---: | --- | ---: | ---: | ---: | ---: |
| 1 | Script callbacks | 7,039 | 7,039 | 7.0 | 76.8 |
| 1 | Part forces | 7,119 | 22,976 | 18.0 | 68.6 |
| 1 | Body motion | 3,617 | 11,824 | 9.1 | 43.4 |
| 8 | Script callbacks | 7,500 | 59,539 | 73.0 | 33.8 |
| 8 | Part forces | 7,502 | 23,359 | 39.5 | 52.3 |
| 8 | Body motion | 3,979 | 13,272 | 14.4 | 45.6 |

A separate run with unrestricted placement counted calls to the platform wait functions. With one script, the host called the event wait about 17,192 times per flight. Workers called the idle wait about 41,494 times. Some waits can return before the thread sleeps.

With one script, the host spent 189 ms in waits and 34 ms in submission during a 259 ms flight. It spent 2.4 ms opening and closing scopes. With eight scripts, the host spent 132 ms in waits and 127 ms in submission during a 300 ms flight. The observers kept the controller active after ascent guidance stopped. This changed the number of physics groups.

## Serial controls

Separate diagnostic builds used the same calculations and orbit checks. These changes apply only to the measurements below.

- With one script, 7,991 groups had one task each. Direct execution of these groups reduced the median from 259 to 164 ms. Direct execution of all groups took 34 ms.
- With eight scripts, direct execution of the physics groups took 203 ms. The scripts still ran in parallel. Direct execution of all groups took 43 ms.
- With Crust `2ae54cf` and one script, direct execution took 34.6 ms. Direct updates to the bodies in this serial control reduced the time to 21.0 ms. This control removed the world copies and the merge in `src/native/motion.crs`. A world occupied 37,688 bytes. Concurrent updates require exclusive access to each output.

## Time between tasks

The next tests used game revision `48426d7` and Crust `934992e`. Unless specified, the host ran on CPU 8. Each of the eight workers ran on a different CPU from 9 through 16. The diagnostic builds used fixed thread assignments. The game lets the operating system select CPUs.

One build recorded the start and end of each call to `lane.run`. It also recorded the time immediately before `ts_publish` in `ts_scope_publish`. For each group, count overlapping callback intervals only once. The table gives milliseconds for the last of three measured flights. The first six rows divide the group time into separate intervals.

| Interval | 1 script | 8 scripts |
| --- | ---: | ---: |
| Open the scope | 2.51 | 4.42 |
| End of open to first callback | 102.02 | 92.04 |
| At least one callback in progress | 21.11 | 41.34 |
| Gaps between callbacks | 3.81 | 62.28 |
| Last callback return to start of publication | 4.41 | 16.35 |
| Start of publication to return from the join | 96.00 | 100.35 |
| Outside the measured groups | 36.69 | 58.47 |
| **Complete flight** | **266.54** | **375.26** |

The intervals include any concurrent host work. Publication includes the event state change and can include a wake request. The median flight times with the probes were 267 and 375 ms. Without the probes they were 265 and 373 ms.

With one script, 17,775 groups contained 41,839 tasks. The host spent 190.57 ms in `event_join`. Only 20.78 ms of this time coincided with a callback. Each of the 7,039 script groups had one task. The median callback took 0.53 µs. The median group took 11.78 µs. Callbacks overlapped in 2,306 of 7,119 part force groups and 3,615 of 3,617 body motion groups.

With eight scripts, 18,981 groups contained 96,170 tasks. The host spent 167.02 ms in the join. Callbacks ran during 29.46 ms of this time. The 7,500 script groups used a mean of 3.28 distinct workers per group. The mean peak number of concurrent callbacks was 2.23.

## Worker notification

In `crust/lib/tasks/queues.crs`, `ts_enqueue` selects inboxes in turn. Each submission calls `ts_signal`. This function selects the last worker on the idle list. The worker can have a different inbox. The host holds `park_lock` during the wake system call. Workers need the same lock to join the idle list and search the queues before sleep.

A separate eight-script flight took 362 ms. The host spent 160 ms in `launchLanes`. Inbox insertion took 11 ms. Worker notification took 129 ms. This included 33 ms to check the idle list and acquire the lock, and 68 ms in 94,963 wake calls. A wake call can return without waking a thread. These times overlap the intervals in the previous table.

A separate placement test used seven workers and eight scripts. With CPUs 9 through 15, the median flight took 279 ms. Moving only the last worker to CPU 16 gave 365 and 366 ms in two runs. Moving it back gave 278 ms. Each run used five measured flights.

## Tests of changes to the wait policy

The diagnostic builds kept a separate task for each script and used the same callback order within each script. Before sleep, the host could check the completion event up to 4,096 times. Each idle worker could check its notification word up to 4,096 times. The worker used an atomic operation to enter the sleep state. The producer requested a kernel wake only for a worker in that state.

With one worker on CPU 9 and one script, the median of three flights was 240 ms. Polling on the host alone gave 183 ms. Polling on the worker alone gave 213 ms. Polling on both gave 64 ms and reduced context switches from 35,553 to 16 per flight.

The next test kept eight workers and all task submissions. It sent notifications after the host submitted the group. The limit applies to notification attempts per group. An active worker can still take a task. Each cell gives median elapsed time and mean CPU time in milliseconds. CPU time is the process task clock divided by six. It includes startup, one warm-up flight, five measured flights and shutdown.

| Policy | Seven counters | Seven longer callbacks |
| --- | ---: | ---: |
| One notification per submission, no polling | 375 / 1,126 | 438 / 1,648 |
| Poll both, up to 2 notifications | 130 / 382 | 546 / 1,351 |
| Poll both, up to 4 notifications | 188 / 897 | 428 / 1,816 |
| Poll both, up to 8 notifications | 206 / 1,127 | 327 / 2,054 |

Separate tests with the counters isolated the two changes. The standard policy took 368 ms. Polling alone took 242 ms. Two notifications after submission without polling took 274 ms. The combination took 114 ms.

For 200 ticks with eight scripts and the counters, the following tests used the same two policies. Each cell gives mean update time in milliseconds and the number of updates over 1/60 s out of 185.

| Worker CPUs | Standard | Poll both, up to 2 notifications |
| --- | ---: | ---: |
| 9 through 16 | 10.01 / 0 | 3.18 / 0 |
| 16 through 72, at intervals of 8 | 16.32 / 85 | 9.63 / 0 |

## Tests of changes to the game

One diagnostic build calculated the part forces for each body inside its motion task. It kept the common contact time and the order of parts within each body. This removed a separate wait for part forces. The median of five flights was 204 ms with one script and 267 ms with eight scripts. When the host also ran the first task after it submitted the other tasks, the times fell to 89 and 240 ms.

For this last test and the two-notification test with polling, the commands, throttle and body count matched the reference at every tick. The checks used courses of 0° and 30° with one and eight workers. The stage times and reported apsides also matched.

Keep the standard scheduler for now. A fixed limit of two notifications increased the time for longer callbacks by 25%. Eight notifications with polling increased CPU time for those callbacks by 25%. Test a policy that increases the number of workers when tasks remain in the queue. Check elapsed time and CPU time for both callback loads. Test force calculation inside body tasks separately. Check contact times and the order of the output vertices before a change to the game.

## Released stages

Use the [two-stage flight](../../tests/game/stage_clock.crs) with the separation orbit from `checkStageCoast`. For a one-day measurement, request 5,184,000 ticks after separation. Count calls to `advanceBatch` until the requested time elapses. Repeat with a maximum of 599 ticks per call.

| Build | One request | Requests of up to 599 ticks | Difference in lower stage position |
| --- | --- | --- | --- |
| `a4102df` | 8,640 batches in 8.99 ms | 8,655 batches in 8.64 ms | 0.62 µm |
| Independent orbits | 1 batch in 0.010 ms | 8,655 batches in 42.08 ms | 0 µm |

These measurements used the default pool before the flight clock checked for close passes. In that test, each short request starts two orbit tasks and waits for both results. With one worker, the 8,655 batches took 13.53 ms. Use the full interval to the next event when the caller only needs the final state. A caller that needs each intermediate state must include the cost of each task group.

For the preset ascent with one script and one worker, the median time for 7,500 ticks was 43.66 ms at `a4102df`. The world size increased from 39,832 to 50,360 bytes with one orbit per body. A trial with a full copy for each detached body took 55.90 ms. The final test took 40.30 ms. Each task receives the body and its parts. Keep the original part indices for the parent joints. Apply the results in body and part order after the tasks finish.

### Close passes during flight

The [encounter tasks](../../src/native/encounters.crs) read the same set of orbits. For two bodies, search the pair on the calling worker. For three or more bodies, give each task a different first body. Check only second bodies with a higher number. Each task writes to a separate result. Wait for all tasks before the flight clock can change the orbits. Read the results in body order. Keep the earliest entry and the earliest time for a new search.

In a single-worker test, place two separated stages 20 m apart on the same circular orbit above the atmosphere. Measure one forecast update and the first flight step. Force a new search on each of four calls. With acceleration bounds alone, the median time was 56 ms. With the additional bound on the rate of change of distance, the median time was 3 µs. The minimum distance was 20 m in both tests. These times apply to this formation only.
