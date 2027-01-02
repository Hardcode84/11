<!-- SPDX-License-Identifier: Apache-2.0 -->

# Vehicle design files

The [assembly bay](player-guide.md#save-files) uses one file per design. The file name gives the design name. A file contains the assembly instructions, script paths, script parameters and stage assignments. The game reads part definitions and script source from separate files. Flight position, velocity, fuel levels and script memory stay in the flight session.

## Format L

Read the file as a sequence of bytes. Read the last four bytes first to get the number of assembly rows. Read four-byte integers in little-endian order. Only parameter values are signed. Do not add a line break at the end. In the table, a quoted character gives its ASCII value. Each sum gives one byte.

| Field in file order | Size | Value |
|---|---|---|
| Version | 1 | `'L'` |
| Reserved | 1 | Zero |
| Mounts | 13 per row | Part ID length plus 32, parent row (4 bytes), `'0' + copy count`, `'A' + slot`, `'0' + level`, mixture, ring radius (4 bytes). Row numbers start at zero. |
| Part IDs | 1 to 48 per row | Read each ID in row order. Use the lengths from the mounts. |
| Script count | 1 | `'0' + count`, from 0 to 8 |
| Scripts | Variable | For each script, read the path and its parameter changes together. |
| Custom stages | 4 per action | For custom staging, read the stage number of each action in row order. Zero means no stage. For automatic staging, skip this field. |
| Stage mode | 1 | `'A'` for automatic or `'C'` for custom |
| Row count | 4 | Number of assembly rows, including the pod |

For each script, subtract 32 from the first byte to get the path length.
Read that many bytes as a path relative to `controllers/` (maximum 223 bytes).
Read a four-byte count of parameter changes. For each change, read
a field ID and one type byte. Read each ID or option as a one-byte
length and 1 to 31 ASCII characters. Use each ID once per script.
Omit fields that have the default value.

| Type byte | Type | Data after the type byte |
|---|---|---|
| 0 | i32 | A zero byte and a signed four-byte integer |
| 1 | f32 | One byte for decimal places (0 to 9) and a signed four-byte integer. Divide the integer by 10 to the power of the decimal places. |
| 2 | bool | A zero byte and a four-byte integer (0 or 1) |
| 3 | enum | Option name with length |

Use mixture byte 0 for automatic fill. To set a liquid tank manually,
add 1 to the fuel percentage by mass. Byte 1 gives pure oxidizer.
Byte 101 gives pure fuel. Use 0 for all parts without liquid tanks.

For a configurable part, write the family ID, an `@` and the option
values in order. Use integer thousandths and separate the values
with periods. For example, `stock.tank@2000.3000.6000` specifies a
2 m upper diameter, a 3 m lower diameter and a 6 m length. The
47-byte limit includes the option values. For a flush part, append
`~` to the full ID, for example `stock.tank@2000.3000.6000~`. This
last byte increases the maximum length to 48 bytes. Use the ID without
`~` for the straight profile. A registered alias also identifies one
size with its default profile. The game rejects a file if it cannot
find the specified size or profile.

If the final option has `omitZero` set to one and its value is zero,
omit that option and its period. For example, `stock.separator@2000`
selects a 2 m solid separator. Use `stock.separator@2000.1000` for
the 2 m frame.

Row zero is the crew pod. Its parent field gives the assembly root. For example, `03 00 00 00` sets the root to row 3. The root must identify a row in the file. The root controls the direction of a stack edit. It has no effect on the flight joints.

Each other row gives the index of its parent. The parent must come before the row. A copy count of zero specifies a socket. The part type selects the socket. For example, a parachute uses the top of the pod and a tank uses the bottom. Each socket takes one row. A positive count specifies the number of copies per parent. The row count and the part count after expansion must each fit in a positive signed 32-bit integer. The computer must have sufficient memory for all copies.

A positive ring radius specifies an engine group on the bottom face.
Measure the radius in millimeters from the center of that face to
the engine axis. Use level zero and a copy count of 1, 2, 3, 4, 6 or 8.
The slot sets the angle of the first engine in steps of 15°.
Use a separate row for each ring. The center socket stays available.
Use radius zero for all other mounts.

For a tank, adapter or flat solid booster with a copy count of zero, level 4 specifies an upper socket on a side stack. The parent must have an open top. Level 0 specifies a lower socket or the outer face of a side decoupler. The slot is zero in both cases. A nose cone uses level 0 and a copy count of zero. Its slot sets the angle about the upper socket. A tank, booster or liquid engine with a positive copy count and zero ring radius attaches directly to the cylinder wall. The level selects the height and the slot selects the angle. A fixed booster has one ignition action. Only a separate decoupler adds a release action to the stock booster assembly.

For a direct side attachment, levels 5 through 9 put the center of the
part at 10%, 30%, 50%, 70% or 90% of the parent height. Measure from
the bottom of the parent. Levels 0 through 4 keep the full mount
between the ends of the parent. If the mount is as long as the parent
or longer, these five levels all give the center position. Use levels
0 through 4 for side decouplers and other surface equipment.

Use one row for each port. An axial port on the pod top uses slot 0 and level 0. An axial port below a stack part uses slot 1 and level 0. A radial port on a cylinder uses the usual side mount fields.

To connect two ports, make the first port the parent of a second port of the same type. Set the copy count to zero. The second row inherits the copies of its parent. Use slot 0 and level 4 above the pod, slot 1 and level 0 below the stack, or slot 0 and level 0 for a radial pair. Attach a cylinder or pod to the second port with copy count 0, slot 0 and the same level as the second port.

A design has one name. A mission save records the flight numbers and the original part indices for each section after separation. Part indices refer to the expanded assembly, including all copies.

## Earlier formats

The game rejects format K. Its script settings use display labels without field IDs or types.

Format J uses 13 bytes per mount. The second byte gives the course as
`'G' + degrees / 15`. Each script record contains only the path length
and the path.

Format I uses nine bytes per mount. It omits the ring radius. All mounts in earlier formats have radius zero.

Format H uses eight bytes per mount. It omits the mixture byte. The game selects automatic fill for all tanks in earlier formats.

In format G, each mount uses five bytes. The parent field uses one byte with the value `'A' + parent row`. Each stage number uses two decimal digits. The last byte gives `'A' + row count`. Format G permits up to 48 rows.

The [rover](../designs/Rover.ship) ends in `0AD`. It has zero scripts, automatic staging and three rows. The last mount, `+B4D0`, specifies an 11-byte ID, parent row 1, four copies, slot 3 and level 0. The ID is `stock.wheel`. The four wheels attach to the payload.

The decoder also reads the original numeric files and versions A through F. These files can have up to 16 rows. Before version F, the pod was the assembly root and the order of the center parts specified their connections. The game writes version L for all new saves. Versions A to J store a vehicle course.
For a custom course, set the heading in the ascent script after you load the design.
Subtract the old course from 90° and add 360° if the result is negative.
