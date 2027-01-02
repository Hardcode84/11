<!-- SPDX-License-Identifier: Apache-2.0 -->

# Cache locality during ascent

[Research record](README.md) · Results apply to the test conditions in this report.

This experiment used Crust `d981a09`. The two [test patches](../../experiments/locality/)
require a fixed CPU layout. Use them only for the test below.
Crust now selects an idle worker from CPU cache data. See the
[measurements with Crust ba8945b](task-scheduling.md#crust-ba8945b).

## CPU placement

The test used Linux on a Threadripper PRO 7995WX with one NUMA node,
12 L3 caches and 8 physical cores per L3 cache. Each core has two
hardware threads. The game used Crust `d981a09` and LLVM at `-O3`.

The [ascent replay](../../benchmarks/replay.crs) runs 18,000 ticks with
one script. Each process runs one warm-up flight and five timed flights.
Each flight must reach the specified orbit. The timer excludes the
orbit checks and all rendering. Each row gives the median of four
process medians. CPU time and context switches cover all six flights
and process startup. Use `perf stat` for these two measurements.

| CPU mask | Participants with host | Ascent, s | CPU time, s | Context switches, millions |
| --- | ---: | ---: | ---: | ---: |
| 8 cores on one L3 | 8 | 8.091 | 242 | 2.12 |
| Both hardware threads of those 8 cores | 16 | 8.389 | 256 | 2.11 |
| 4 cores on each of two L3 caches | 8 | 10.539 | 276 | 2.35 |
| 8 cores on each of two L3 caches | 16 | 9.116 | 264 | 2.25 |

The four processes ran together on separate sets of cores. Rotate the
four masks through CPU groups 0–15, 16–31, 32–47 and 48–63. Add 96 to
a CPU number to get its sibling on this machine. Linux can move threads
within each mask. Other tests shared the machine. Use the fixed placement
test below to compare the scheduler changes.

## Which worker should wake up?

Crust puts an idle worker at the head of a list. A producer usually
wakes the worker at the head. A successful steal can cause the next
wake. [The first change](../../experiments/locality/wake.txt) selects the
first idle worker that shares the producer's L3 cache. If there is no
match or no producer, it selects the head. The change uses the same
lock and wake counter as the control.

[The second change](../../experiments/locality/steal.txt) also changes
the order in which a worker checks other queues. It checks all eight
slots in the local group before the other eight. It retains the random
start within each group. Both changes leave the task graph intact.

Each test used 16 participants. Pin the host and the first seven
workers to one L3 cache. Pin the other eight workers to the next L3
cache. Run two processes at a time. Use the following pairs in order
on CPUs 64–79 and 80–95.

1. Control and local wake.
2. Both changes and control.
3. Local wake and both changes.

| Measurement | Control | Local wake | Local wake and local search |
| --- | ---: | ---: | ---: |
| Median ascent on CPUs 64–79, s | 9.685 | 7.083 | 7.406 |
| Median ascent on CPUs 80–95, s | 9.872 | 7.161 | 6.980 |
| Powered tick with 1,000 parts, µs | 689 | 577 | 580 |
| First tick with 1,000 fragments, ms | 4.71 | 4.20 | 4.20 |
| 300 ticks during a pad crash, ms | 208 | 166 | 166 |

The [vehicle tests](../../benchmarks/vehicle.crs) used CPUs 64–79.
The table gives medians of six runs. Reverse the order of the three
builds after each run. All pad crashes produced 11 bodies and 64 debris
impacts. No tick exceeded 16.67 ms during these crashes.

### Check the cause

In a separate run, the eight workers on the second L3 cache used
61.5% of the total thread CPU time with the control. With local wake,
they used 0.12%. The test sampled the Linux `schedstat` CPU time of
each thread every 250 ms. This measurement includes scheduler work.
It cannot give the number of tasks that ran on each core.

For a negative control, alternate cores from the two L3 caches in
thread order. Each group of eight now includes four cores from each
cache. With this order the median ascent time decreased by only 1.7%,
from 9.483 s to 9.323 s. An index in the worker array gives no reliable
information about physical placement without a CPU assignment.

A separate [compute test](../../crust/benchmarks/tasks/worker.crs)
checked use of the other eight cores under load. Use 16 participants,
4,096 batches of 128 tasks and 16,384 iterations per task. Pin the
threads to CPUs 64–79. Use six runs per build and reverse the order
after each run. The median elapsed time increased from 731 to 742 ms
with local wake. The second group used 50.3% of the CPU time with
local wake. This test checks capacity under sustained load. It gives
no upper bound for the wait of an individual task.

## Comparison with oneTBB

The [oneTBB arena controls](https://www.intel.com/content/www/us/en/docs/onetbb/developer-guide-api-reference/2023-2/guiding-task-scheduler-execution.html)
include NUMA node, core type, threads per core and concurrency. The
single NUMA node on this machine includes all 12 L3 caches. A NUMA
node selection cannot specify one of them.

The [affinity partitioner](https://www.intel.com/content/www/us/en/docs/onetbb/developer-guide-api-reference/2021-11/bandwidth-and-cache-affinity.html)
can reuse the [arena slot for a range](https://github.com/uxlfoundation/oneTBB/blob/v2023.3.0/include/oneapi/tbb/partitioner.h#L535-L563)
across calls. This requires a persistent partitioner and a repeated
division of the work. An arena slot gives no CPU placement guarantee.
The [steal operation](https://github.com/uxlfoundation/oneTBB/blob/v2023.3.0/src/tbb/arena.h#L527-L546)
selects a random victim. The Crust experiment changes which worker
wakes before the search starts.

The table gives the median time per empty group in µs. Use the
[Crust batch client](../../crust/benchmarks/tasks/burst.crs) and the
[oneTBB task group client](../../crust/benchmarks/tasks/group.cpp).
Both submit one task per item and wait for the group. The test used
[oneTBB 2023.3.0](https://github.com/uxlfoundation/oneTBB/releases/tag/v2023.3.0)
and the unmodified Crust runtime. Neither client uses a loop partitioner.

| Placement | Crust, 8 tasks | oneTBB, 8 tasks | Crust, 128 tasks | oneTBB, 128 tasks |
| --- | ---: | ---: | ---: | ---: |
| 8 cores on one L3 | 0.843 | 0.390 | 10.92 | 5.24 |
| Both hardware threads of those 8 cores | 0.827 | 0.475 | 15.86 | 6.16 |
| 4 cores on each of two L3 caches | 0.876 | 0.835 | 24.88 | 11.32 |
| 8 cores on each of two L3 caches | 1.608 | 0.773 | 26.26 | 9.81 |

For this comparison only, extend both clients to width 16. In the
Crust client change the mode stride from 32 to 64 and the maximum
argument count from 96 to 192. Use mode 2. In the C++ client change
the maximum argument count to 64. Use 524,288 tasks per process in
both clients. Compile Crust with the game LLVM adapter and C++ with
GCC 13.3 at `-O3`. Use the four CPU masks above with base CPU 64.
Alternate the order of the clients over six runs. Divide process time,
including startup, by the number of groups.

The empty group cost on eight cores that share one cache was about
half as high with oneTBB. Both libraries took longer for 128 tasks
across two caches. This comparison excludes flight computation,
dependencies between tasks, suspension and GPU completion. It gives
no estimate of the flight time with oneTBB.

## Repeat the flight test

Use a separate checkout of game revision `a35ece2` with Crust `d981a09`. Check the
CPU groups with `lscpu -e=CPU,CORE,CACHE` and the allowed CPUs with
`taskset -pc $$`. Select two groups of eight physical cores. The commands
below assume that CPUs 64–71 share one L3 and CPUs 72–79 share another.
The [pinning tool](../../crust/benchmarks/tasks/affinity.py) assigns one
CPU to each thread after startup. Run the vehicle test with the same
command and `./build/vehicle-bench` in place of `./build/ascent-bench`.

```sh
make build/ascent-bench build/vehicle-bench
PYTHONPATH=crust/benchmarks/tasks taskset -c 64-79 python3 -c \
  'from affinity import run_pinned; run_pinned(["./build/ascent-bench", "--test"], list(range(64, 80)), timeout=180)'
```

Record the control results. Apply the first patch and repeat the
build and test commands. Then apply the second patch and repeat.
The patches change the Crust submodule in the test checkout.

```sh
patch -p1 -d crust < experiments/locality/wake.txt
# Build and test the change to worker selection.
patch -p1 -d crust < experiments/locality/steal.txt
# Build and test both changes.
```

## Decision at the end of the experiment

Keep 16 participants available. Test local wake in Crust before a change
to work stealing or range assignment. Use the actual cache groups and
the permitted CPUs. On [Linux](https://docs.kernel.org/6.1/admin-guide/abi-testing.html),
read the cache level and `shared_cpu_list` for each permitted CPU. On
[Windows](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-system_cpu_set_information),
use the processor group, core index and last-level cache index.

The experiment requires a fixed assignment. If the OS can move a worker
between caches, a fixed worker group can become incorrect. A production
test must include changes to CPU affinity, a restricted set of cores,
work from outside the pool and shutdown with idle workers. Check the
time under the park lock as the number of workers increases. The test
patch searches the idle list under that lock.
