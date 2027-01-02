<!-- SPDX-License-Identifier: Apache-2.0 -->

# Engine clusters on a bottom face

## Feasibility test

The current editor places one engine at the center of the bottom face.
An off-center pick with eight copies selected gave one centered engine
in `previewPlacement`. A second use of the socket inserts a stack part.

A local Crust experiment used the game test harness at revision
`75479f0`. It supplied ring positions directly to the assembly code.
It kept the stock parts, clearance checks, staging and flight solver.
The editor controls and file changes below are proposals.

The test used a pod, a 4 m diameter tank of length 3 m and nine
1 m Kestrels. One engine was at the center. Eight were on a circle
of radius 1.50 m. Each engine had its own axial joint on the tank.

| Test | Result |
| --- | --- |
| Change joint positions and copy count only | All nine engines had ignition actions. Only one had fuel. Available thrust was 52 kN. |
| Give the nine engines one fuel supply | The craft lifted off and stayed in one piece. The burn prediction and the VAB both gave 468 kN. The tank lost 185.714 kg in the first second. |
| Add the ring first. Ignite the ring at launch and the center one second later. | Initial thrust was 416 kN. Total consumption after two seconds was 350.794 kg. |

To repeat the flight test, expand each ring row in `mountCopy`.
Offset the bottom joint by the ring radius along each copy direction.
Keep `sideLink` false. Place the engine center half an engine length
below the joint. Compare the original `connectSources` with a version
that gives the center engine priority in `linkEngines` and lets all
ring engines inherit the parent feed in `inheritsFeed`. With no center
engine, use one ring member as the feed reference. Check tank mass
after each second against total impulse divided by 2520 m/s.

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

## Proposed controls and data

- Keep the center socket for a single engine and for stack insertion.
  When an engine is selected, offer **Ring** at the bottom socket.
  Show a front view of that face in the assembly section display.
  This permits placement with the camera beside the craft.
- Use **X** and **Shift+X** for the copy count. Move the pointer in the
  face view to set the radius and angle. Snap to the rim and to the
  clearance of installed engines. Use **Q**, **E** and **T** for rotation.
  Show all copies before placement. Mark collisions in red.
- Add one row per ring. Each row has a parent, engine type, radius,
  copy count and angle. Add each ring independently. Keep the other
  rings in place during an edit. Apply the same pattern to every copy
  of the parent. Use `stackEndPoint` and `bottomRadius` for tapered
  and flush parts.
- Store the mount type separately from the copy count. A ring uses
  axial loads and leaves the center socket free. Save the radius in
  millimeters. Format I assigns every positive count to a wall mount.
  Use a new design format for the mount type and radius.
- Give all engines on one face the same feed group in either row
  order. Keep the supplies of separate side stacks independent.
  Rebuild the groups after separation. Keep individual engine indices
  for staging, scripts, gimbals, heat, damage and exhaust.
- Keep a lower stage on the center line. If the separator intersects
  the engines, reject the placement. For a wide stage below a cluster,
  a hollow interstage could connect the host rim to a lower socket
  below the longest nozzle. This needs a separate clearance test.

Before release, test the full edit, save, reload and launch sequence.
Include a pair of side tanks with one cluster per tank, a flush
adapter, mixed engine sizes, a blocked center socket and the loss of
one engine during a burn. Check stage assignments and fuel flow
after each edit and separation.
