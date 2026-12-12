# A simpler ship interior

Branch `mitch/iteration-01`. Follows [2026-12-05-ship-interior-plan.md](2026-12-05-ship-interior-plan.md)
(its *Revised 2026-12-06* look). Status: approved 2026-12-08 (answers: 1 a, 2 remove the struts,
3 keep all six TEMP stamps, 4 keep the shelf as a lower box, 5 just the gauge faces).

## Decided while building

- **Flat-topped boxes,** upright like today's front face; the top no longer slopes back (a box
  can't, and a tilted box leans its front face out). The console covers a little less of the view.
- **The wings sit a step lower** than the centre (`wing_drop`, 3 cm) and run on under it, so the
  seams have no gap behind them and no two tops share a plane (they'd flicker).
- **The shelf shares the right wing's facing** (a lower box at its inner end), so the pedestal
  moves back about 10 cm to stand on it: `StationPreview` in `player_ship.tscn` goes from
  (0.82, -0.7, -0.74) to about (0.91, -0.7, -0.77), still at 48° to the right.
- **The gauges sit on the centre box,** a little nearer the middle (the stamina gauge would
  otherwise hang past its end).

## Built 2026-12-08

- As above, plus *Decided while building*. `ship_interior.gd` went from 424 to about 330 lines (the
  curve helpers `_sweep`, `_cap`, `_tube`, `_quad`, `_triangle`, `_polar`, `_add_beam` are gone).
- Checked by screenshot at 1280×720 in `zurd_world01`: the gauges read, the pedestal stands on the
  shelf, the seams show no gaps. At the start heading the left wing's front faces away from the
  sun and reads near-black; it lightens as the ship turns.
- Not checked on the wall rig mock-up.

## Today

`ShipInterior` (`scenes/characters/player/interior/ship_interior.gd`, 424 lines) builds the cockpit
from swept geometry around the camera:
- a curved console from -100° to 100° (a front face, a sloping top and a back, swept every 2.5°), cut
  for a lower shelf (36°–60°) with its own front, top and two end caps
- a round tube rail along every front edge (8 sides, every 2.5°)
- three gauges (bezel box, face box, labels, cells / pips)
- two slim struts at the corners
- six "TEMP" stamps along the front

About half the script is mesh-building helpers (`_sweep`, `_cap`, `_tube`, `_quad`, `_triangle`)
that exist only for the curves.

## Goal

Same job, far less geometry and code: a few flat boxes, still placeholder grey checker, still
framing the bottom of the view with the three gauges and the pedestal's shelf.

## Proposal

```
    \                                                     /
     \  left wing     [STAMINA] [ 9:41 ] [THREAT]   shelf/ right wing
      \______________________ centre ______________[ped]____/
```

- **Console: three flat boxes** in place of the curve: a centre panel straight ahead, and a wing
  on each side turned toward the camera (about ±50°), each a box whose top slopes back like
  today's. Same front height (-0.63) and distance (1.0 m), so the view is framed as it is now.
- **Shelf: one lower box** on the right where the pedestal stands (see *Decided while building*).
- **Rail: thin square bars** along each box's front top edge, merged into the one `Rail` mesh
  (`LaunchStamina.lockout_mesh` still points at it and pulses it red).
- **Gauges:** unchanged (they're already boxes and labels), placed on the flat panels.
- **Struts:** removed (question 2).
- **TEMP stamps:** one per box instead of six (question 3).
- **Code:** `_sweep`, `_cap`, `_tube`, `_quad`, `_triangle` and `_polar`'s curve use go; the arc
  exports (`dash_from`, `dash_to`, `shelf_from`, `shelf_to`, `dash_radius`, `dash_depth`) become a
  few box sizes and angles. Readings (`_update_stamina`, `_update_round`, `_update_threat`) and the
  public members the tests use (`rail`, `stamina_cells`, `threat_pips`, `clock_label`,
  `round_label`, `get_stamina_lit`, `get_threat_lit`) stay as they are.

## Files

- `scenes/characters/player/interior/ship_interior.gd` (the rewrite of `_build` and helpers)
- `scenes/characters/player/player_ship.tscn` (the pedestal's position)
- `CLAUDE.md` (Player → Cockpit interior: "a curved console" → the boxes)
- `tests/scene/test_ship_interior.gd`: no change expected (it checks the rail, gauges and
  readings, not the shape); if a gauge's name or path moves, it's updated in the same change.

## Verification

- Run the test suite; `test_ship_interior` and `test_cloud_targets` (which reads the round gauge)
  must pass.
- Screenshots of the cockpit before and after at 1280×720 (and 16:9 wide) to check the console
  still covers about the same bottom strip and the pedestal sits on the shelf.

## Risks

- Flat panels show corners where the curve was smooth; at 90° FOV the wings' outer ends sit near
  the view's edges, so a corner may show there. Tuned from the screenshots.

## Open questions

1. **How simple?** (a) three flat boxes as above (recommended), (b) one straight slab across
   the bottom (simplest; its ends come closer to the camera at the sides and look bigger), or
   (c) keep the curve but with far fewer segments (e.g. every 20°) and drop only the tube rail and
   extras.
2. **Struts:** remove them (recommended), or keep them as they are (they're already plain boxes)?
3. **TEMP stamps:** one per panel (recommended), keep six, or none?
4. **The pedestal's shelf:** keep it as a lower box (recommended), or let the pedestal stand on
   the console top and drop the shelf?
5. **Gauges:** keep bezel + face (two boxes each), or just a face?
