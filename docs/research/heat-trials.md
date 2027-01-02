<!-- SPDX-License-Identifier: Apache-2.0 -->

# Flight heating trials

[Research record](README.md) · Results apply to the test conditions in this report.

## Flight checks

Run `make audit-entry` for the [return flights](../../benchmarks/entry.crs).
For the parallel run, use `./build/entry-bench --test`. The test starts
at the top of the atmosphere on Lyra. It uses retrograde hold and opens
the parachute below 500 m when deployment is safe. The table gives
the initial periapsis before drag. The clock runs at 60 ticks per second.
The table gives the results with eight workers.

| Speed (km/s) | Periapsis (km) | Shield | Result |
| ---: | ---: | --- | --- |
| 2.08 | 20 | No | The pod base reached 1,033.4 K and landed at tick 32,417. |
| 2.95 | 20 | No | The log recorded a warning. The pod failed at 34.400 s. |
| 2.95 | 20 | Yes | The shield reached 1,266.2 K. The pod stayed at 290 K and landed at tick 15,835. |
| 2.95 | 51 | Yes | The shield reached 822.0 K and 882.7 K on two successive passes. It cooled to 290 K between passes. |

The two shielded flights above used a reusable plate. The following
tests stop at shield failure or when the speed falls below 400 m/s.
The periapsis is the initial altitude before drag.

| Module | Speed (km/s) | Periapsis (km) | Initial coating (kg) | Remaining (kg) | Peak (K) | Result |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Pod | 2.95 | 20 | 20 | 0 | 1,180.3 | Intact |
| Pod | 3.60 | 20 | 60 | 1.67 | 949.9 | Intact |
| Pod | 4.20 | 0 | 60 | 0 | 1,250 | Failed |
| Pod | 4.20 | 0 | 140 | 64.71 | 1,049.9 | Intact |
| Probe | 4.20 | 0 | 35 | 18.73 | 1,250 | Failed |
| Cabin | 4.20 | 0 | 135 | 3.10 | 949.8 | Intact |
| Bridge | 4.20 | 0 | 240 | 54.74 | 949.8 | Intact |

The probe turned over. Airflow heated the uncoated back to the limit.
All seven front regions still had coating. At 38 s, the back received
229.6 kW of the 231.6 kW input. With initial roll angles of 0, 22.5,
45, 67.5 and 90 degrees, the back failed between 39.22 s and 41.38 s.

The 2.95 km/s coated pod test also saved the vehicle with less than 0.1 kg
left. After a reload, the next 120 ticks gave the same final mass and
one depletion event. The temperature difference was below 0.01 K.

The fast exposed pod failed on the same tick after a reload at 30 s
and a switch to 2× physical warp. During the fast shielded return,
the angle from retrograde stayed below 0.4 degrees above 1 km/s.
SAS corrects the attitude and angular velocity after a disturbance.
The torque limits of the actuators apply. A larger aerodynamic
moment can turn the vehicle.

The [game tests](../../tests/game/heat.crs) compare 600 physical ticks
after engine cutoff with a single coast of the same duration. The
permitted difference is 0.001 K. The tests also check separation of
a hot engine, failure of a parachute and a reload after failure.
Run `make audit-loom` for the [full return from Loom](mission-audit.md#loom-round-trip).

### Cost of the surface cuts

For a 2 m pod with 140 kg of coating at 4.2 km/s, measure ticks 1,201
through 2,700. Use eight workers. Alternate ten runs with four strips
and ten with a disc and six sectors. Keep the uncoated back in both
tests. The median tick time increased from 157 to 166 µs. The 95th
percentile was 203 µs for both layouts. These times exclude rendering.

An earlier trial used all visible pixels for the radial cuts. Its 95th
percentile was 266 µs. With eight samples per span, the pod retained
64.71 kg instead of 66.04 kg. Both tests kept the pod intact. In the
probe test, the change in mass affected the attitude. With all pixels,
the probe survived at 22.5 and 45 degrees of initial roll. Use several
initial attitudes to test a vehicle near its control limit.

### Stellar tests

Run `make experiment-star-heat` for the [stellar replays](star-heat.md).
The [game tests](../../tests/game/stellar.crs) check the high warp stop,
breakup, reload, a background flight and a planet eclipse with deployed
solar panels.
