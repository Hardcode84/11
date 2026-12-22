# Flight task measurements

Use `make bench-scheduling` on Linux x86-64. Use the supplied ascent controller. The command builds a separate executable. It runs the same test with the default pool and with the host alone.

Each flight uses the preset vehicle and 7,500 ticks. The first test uses one script. The second test adds seven scripts. Each additional script increments a private counter at each tick. The last test replaces the seven counters with longer callbacks. Each callback does 1,500 iterations of `v = (v + 2 / v) / 2` in double precision per tick.

The test checks the number of bodies, the tick count, the mount condition, both apsides and the state of each observer. It discards one flight and measures five more flights for each case. The clock starts after ignition and stops before the orbit checks. For complete flights, the test reports the minimum, median and maximum times.

All tests exclude drawing, Vulkan, file access, compilation and script initialization. The complete flight test calls `simulateFlight` once per flight. The final 144 ticks occur after engine cutoff. Thus this test produces no exhaust tasks. In a separate test with one tick per call, the same flight with one script required 7,045 exhaust groups and 24,401 exhaust tasks.

## Maximum warp

At 200× and 60 frames per second, each frame requires 200 ticks. The warp test calls `simulateFlight` once for each full update. It includes the exhaust calculations for the last 144 ticks of each update. It completes the final 100 ticks for the orbit checks. It excludes this short update from the measurements.

The test reports the mean and longest update times. It counts updates that took more than 1/60 s. Each case has 185 full updates. The test supplies a fixed number of ticks. It excludes frame pacing and changes to the time backlog.

## Host participation in Crust d0e1090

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

At 200× with seven counters, the mean update time fell from 9.37 to 6.98 ms on CPUs 8 through 15. Both revisions finished all 185 updates within 1/60 s. A second test used CPUs 8, 16, 24, 32, 40, 48, 56 and 64. Each CPU had a different L3 cache. In two runs, the old revision exceeded the interval 90 and 87 times. The new revision finished all updates within the interval. Its longest update took 16.17 ms.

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

At maximum warp with eight scripts and the counters, the following tests used the same two policies. Each cell gives mean update time in milliseconds and the number of updates over 1/60 s out of 185.

| Worker CPUs | Standard | Poll both, up to 2 notifications |
| --- | ---: | ---: |
| 9 through 16 | 10.01 / 0 | 3.18 / 0 |
| 16 through 72, at intervals of 8 | 16.32 / 85 | 9.63 / 0 |

## Tests of changes to the game

One diagnostic build calculated the part forces for each body inside its motion task. It kept the common contact time and the order of parts within each body. This removed a separate wait for part forces. The median of five flights was 204 ms with one script and 267 ms with eight scripts. When the host also ran the first task after it submitted the other tasks, the times fell to 89 and 240 ms.

For this last test and the two-notification test with polling, the commands, throttle and body count matched the reference at every tick. The checks used courses of 0° and 30° with one and eight workers. The stage times and reported apsides also matched.

Keep the standard scheduler for now. A fixed limit of two notifications increased the time for longer callbacks by 25%. Eight notifications with polling increased CPU time for those callbacks by 25%. Test a policy that increases the number of workers when tasks remain in the queue. Check elapsed time and CPU time for both callback loads. Test force calculation inside body tasks separately. Check contact times and the order of the output vertices before a change to the game.
