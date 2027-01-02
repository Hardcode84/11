<!-- SPDX-License-Identifier: Apache-2.0 -->

# Engine clusters on a bottom face

Run `make test` for the [cluster tests](../tests/game/clusters.crs).
Compare the tank mass loss with the sum of each engine impulse divided by its exhaust speed.
Check the fuel supply after a mission reload and after loss of the center engine.

## Clearance

For a ring with N equal engines, measure the radius R from the center
of the bottom face to an engine axis. For N greater than one, the
distance between adjacent axes is `2 R sin(π / N)`. The current editor
requires the sum of the two engine radii plus 0.08 m between axes.
Check each pair across different rings at its actual angle.

| Base diameter | Layout with 1 m engines | Result in the assembly test |
| --- | --- | --- |
| 2 m | Two at R = 0.50 m | Rejected. The spacing is 0.08 m too small. |
| 2 m | Two at R = 0.54 m | Accepted. Each engine extends 0.04 m past the edge. |
| 3 m | Four at R = 1.00 m | Accepted. Six at this radius failed. |
| 4 m | Two at R = 0.54 m and four at R = 1.50 m | Accepted with a 45° offset. Rejected with aligned axes. |
| 4 m | One at the center and eight at R = 1.50 m | Accepted. |

Keep the full engine footprint on the face by default. To permit
two 1 m engines on a 2 m tank, allow an edge extension of up to half
the clearance. Keep the clearance between engines. Show the extension
in the preview. The current overlap check skips the direct parent,
so the editor must check the face boundary separately.

## Assembly and flight

Use the [assembly controls](player-guide.md#fit-an-engine-cluster)
to select a base, a radius and an angle. Each ring has one
[design row](vehicle-files.md#format-j). Each copy of the base gets
the same pattern. Use the lower face center and radius of a flush or
tapered part. The assembly check includes all copies of the group.

Each engine has an axial joint on the base. Liquid engines on the same
face share a fuel supply. Use the center engine as the feed reference
if available. Otherwise, use a ring member. Side stacks with their own
engines keep separate supplies. Each engine has a separate part index
for ignition, scripts, gimbals, heat, damage and exhaust.

The center socket can hold an engine and then a separator. In the
design file, the separator follows the center engine in the stack.
In flight, the separator joint connects directly to the base. The
collar starts 0.15 m below the longest engine. The assembly check
reserves space around the engines for the frame. The separator carries
the frame loads and aerodynamic forces. Use the separator mass and
collision shape for the assembly. The struts have no separate collision
shapes. The frame opens when the separator joint breaks.
