# Flight task measurements

Use `make bench-scheduling` on Linux x86-64. Use the supplied ascent controller. The command builds a separate executable. It runs the same test with the default pool and with one worker.

Each test uses the preset vehicle and 7,500 ticks. The first test uses one script. The second test adds seven scripts. Each additional script increments a private counter at each tick. The clock starts after ignition and stops before the orbit checks. The test checks the number of bodies, the tick count, the mount condition, both apsides and the state of each observer. It discards one warm-up flight and reports the minimum, median and maximum times for five more flights.

The test calls `simulateFlight` once per flight. It excludes drawing, Vulkan, file access, compilation and script initialization. The final 144 ticks occur after engine cutoff. Thus this test produces no exhaust tasks. In a separate test with one tick per call, the same flight with one script required 7,045 exhaust groups and 24,401 exhaust tasks.

## Effect of the Crust update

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

In `src/native/jobs.crs`, `runBatch` opens a scope, submits each task, closes the scope and waits for completion. In `crust/lib/tasks/queues.crs`, the host puts each task into an inbox and signals an idle worker if one is available. The worker searches the queues again before it sleeps. The host can also sleep in `event_join`.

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

## Controls and next experiment

Separate diagnostic builds used the same calculations and orbit checks. These changes apply only to the measurements below.

- With one script, 7,991 groups had one task each. Direct execution of these groups reduced the median from 259 to 164 ms. Direct execution of all groups took 34 ms.
- With eight scripts, direct execution of the physics groups took 203 ms. The scripts still ran in parallel. Direct execution of all groups took 43 ms.
- With Crust `2ae54cf` and one script, direct execution took 34.6 ms. Direct updates to the bodies in this serial control reduced the time to 21.0 ms. This control removed the world copies and the merge in `src/native/motion.crs`. A world occupied 37,688 bytes. Concurrent updates require exclusive access to each output.

First test direct execution when a group has only one task. Then test larger groups of parts and combine force calculation with body motion where all bodies can use the full step. Keep the common contact time, part order, callback order and control checks. Compare each change with the same CPU sets. Check the flight traces before you accept a timing improvement.
