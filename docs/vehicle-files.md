# Vehicle design files

The [assembly bay](player-guide.md#save-files) uses one file per design. The file name gives the design name. A file contains the assembly instructions, launch direction, script paths and stage assignments. The game reads part definitions and script source from separate files. Flight position, velocity, fuel levels and script memory stay in the flight session.

## Format G

Read the file as a sequence of bytes. The maximum length is 4,608 bytes. Do not add a line break at the end. Read the last byte first to get the number of assembly rows. In the table, a quoted character gives its ASCII value. Each sum gives one byte.

| Field in file order | Size | Value |
|---|---|---|
| Version | 1 | `'G'` |
| Launch direction | 1 | `'G' + degrees / 15`, from −90° to +90° in steps of 15° |
| Mounts | 5 per row | Part ID length plus 32, `'A' + parent row`, `'0' + copy count`, `'A' + slot`, `'0' + level`. Row numbers start at zero. |
| Part IDs | 1 to 47 per row | Read each ID in row order. Use the lengths from the mounts. |
| Script count | 1 | `'0' + count`, from 0 to 8 |
| Script paths | 1 plus path length per script | Read the length byte and subtract 32. Read that many bytes as a path relative to `controllers/`. The maximum path length is 223 bytes. |
| Custom stages | 2 per action | For custom staging, read two decimal digits per action in row order. For automatic staging, skip this field. |
| Stage mode | 1 | `'A'` for automatic or `'C'` for custom |
| Row count | 1 | `'A' + count`, from 1 to 48 |

Row zero is the crew pod. Its parent byte gives the assembly root. For example, `D` sets the root to row 3. The root must identify a row in the file. The root controls the direction of a stack edit. It has no effect on the flight joints.

Each other row gives the index of its parent. The parent must come before the row. A copy count of zero specifies a socket. The part type selects the socket. For example, a parachute uses the top of the pod and a tank uses the bottom. Each socket takes one row. A positive count specifies the number of copies on the side of each parent. The total number of parts after expansion must be 48 or less.

For a fuel tank with a copy count of zero, level 4 specifies the upper socket of a side tank. Level 0 specifies a lower socket or the outer face of a side decoupler. The slot is zero in both cases. A tank or booster with a positive copy count attaches directly to the cylinder wall. The level selects the height and the slot selects the angle. A fixed booster has one ignition action. Only a separate decoupler adds a release action to the stock booster assembly.

The [rover](../designs/Rover.ship) ends in `0AD`. It has zero scripts, automatic staging and three rows. The last mount, `+B4D0`, specifies an 11-byte ID, parent row 1, four copies, slot 3 and level 0. The ID is `stock.wheel`. The four wheels attach to the payload.

The [decoder](../src/storage/vehicle.crs) also reads the original numeric files and versions A through F. These files can have up to 16 rows. Before version F, the pod was the assembly root and the order of the center parts specified their connections. The game writes version G for all new saves.
