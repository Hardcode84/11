# Vehicle design files

The [assembly bay](player-guide.md#save-files) uses one file per design. The file name gives the design name. A file contains the assembly instructions, launch direction, script paths and stage assignments. The game reads part definitions and script source from separate files. Flight position, velocity, fuel levels and script memory stay in the flight session.

## Format E

Read the file as a sequence of bytes. The maximum length is 3,072 bytes. Do not add a line break at the end. Read the last byte first to get the number of assembly rows. In the table, a quoted character gives its ASCII value. Each sum gives one byte.

| Field in file order | Size | Value |
|---|---|---|
| Version | 1 | `'E'` |
| Launch direction | 1 | `'G' + degrees / 15`, from −90° to +90° in steps of 15° |
| Mounts | 5 per row | Part ID length plus 32, `'A' + parent row`, `'0' + copy count`, `'A' + slot`, `'0' + level`. Row numbers start at zero. |
| Part IDs | 1 to 47 per row | Read each ID in row order. Use the lengths from the mounts. |
| Script count | 1 | `'0' + count`, from 0 to 8 |
| Script paths | 1 plus path length per script | Read the length byte and subtract 32. Read that many bytes as a path relative to `controllers/`. The maximum path length is 223 bytes. |
| Custom stages | 2 per action | For custom staging, read two decimal digits per action in row order. For automatic staging, skip this field. |
| Stage mode | 1 | `'A'` for automatic or `'C'` for custom |
| Row count | 1 | `'A' + count`, from 1 to 16 |

The [rover](../designs/Rover.ship) ends in `0AD`. It has zero scripts, automatic staging and three rows. The last mount, `+B4D0`, specifies an 11-byte ID, parent row 1, four copies, slot 3 and level 0. The ID is `stock.wheel`. The four wheels attach to the payload.

The [decoder](../src/storage/vehicle.crs) also reads the original numeric files and versions A through D. The game writes version E for all new saves.
