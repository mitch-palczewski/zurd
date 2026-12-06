# A fuller ship interior, with indicators on the dashboard

Branch `mitch/iteration-01`. Temporary art: fleshing out the cockpit until a modelled interior
exists. Touches the Ship-Controls Design Doc (the cockpit) and the round's HUD
([2026-12-05-progression-mode-plan.md](2026-12-05-progression-mode-plan.md)).

Status: built 2026-12-05, not yet committed (see *Built* below). Approved 2026-12-05 (answers: 1 a, 2 stamina, round and the global Threat, 3 move it in, 4 a hunting lodge mixed with a spaceship).

## Today

- **The interior** (`PlayerShip/Cockpit/Interior`, which leans into turns) is:
  - one flipped beige cylinder ring below and behind the camera (`ShipBottom`, which pulses red while
    launching is locked out)
  - the object pedestal on the right (`StationPreview`)
- **Indicators are 2D overlays:**
  - the compass and sculpture markers (`ShipHud`)
  - the round line (`RoundHud`), which at 1280×720 runs into the Zurd testing HUD
  - the launch stamina meter only appears in the testing HUD

## Goal

- **The cockpit reads as a spaceship's, dressed as a hunting lodge:** a dashboard along the bottom of the view, framing it, with
  room for the pedestal. Primitives (boxes, cylinders, tori) with simple materials, built as its own
  scene so a modelled interior can replace it later.
- **Indicators move inside,** as glowing displays set into the dashboard (question 2):
  - **Launch stamina:** a bar that fills with each launch and swat and drains back; red and pulsing
    while launching is locked out. This replaces the red floor pulse; the dashboard's trim pulses
    instead.
  - **The round:** time left, clouds made, next cloud's size, the Zurds' level, with the clock
    pulsing red in the last minute. This replaces the 2D line at the top (question 3), which fixes
    the overlap.
  - **Threat:** five pips lit for the Threat Level (question 2).
- **Stays 2D:** the compass, the sculpture markers (they point at the edges of the view) and the
  game-over panel.

## Look (proposed, question 1: option a)

```
     ___________________________________________________________
    |                                                           |
    |                          (world)                          |
    |                                                           |
    |\                                                         /|
    | \___                                                ___/  |
    |     \__[ 9:41  clouds 2  next 15  Easy ]__  [pedestal] /    |
    |_______[STAMINA ▮▮▮▮▯▯▯▯]___[THREAT ● ● ○ ○ ○]_______________|
```

- **a. Bridge dashboard (recommended):**
  - a curved console across the bottom of the view, dark blue-grey metal with thin cyan glowing
    trim along its edge
  - the displays set into it: stamina on the left, the round in the middle, threat on the right
  - short angled struts rising from the corners, as if the view were a canopy
  - a dark floor with a faint grid below
  - the pedestal sits in a recess at the right end
- **b. Full canopy:** a plus struts arching up the sides and across the top, framing the whole
  view like a fighter's canopy. More spaceship, but the struts cover more of the world, and on the
  projected walls they'd fall on the side walls.
- **c. Trophy room:** a round room with display plinths and a railing, nearer the game's
  "trans-dimensional trophy room" idea than a spaceship.

## The style (answer 4: a hunting lodge mixed with a spaceship)

The shapes stay a spaceship's bridge (option a); the materials and details come from a hunting
lodge, which also suits the game's trophy room:
- **Dashboard:** warm dark wood (walnut), with a tufted-leather look on its front face
  (oxblood), and a brass rail along its top edge where today's design had a cyan trim. The rail
  pulses red while launching is locked out.
- **Displays:** brass-rimmed instrument faces, dark green like a billiard table, with amber glowing
  text and bars, like old valve gauges. Red for warnings (the last minute, the lockout, high
  Threat).
- **Struts:** wood, capped in brass, with brass rivets.
- **Floor:** dark planks with a rug under the dashboard.
- **A few lodge touches,** kept out of the view's middle: a small brass plaque on the dashboard
  ("Zurd Expedition"), and a pair of stylised antlers on a plaque on one strut, made of thin
  cylinders.
- **Lighting:** an amber glow from the displays (a dim omni light), so the cockpit reads in a dark
  sky. It casts no shadows.

## Changes

1. **New `scenes/characters/player/interior/ship_interior.tscn`** (+ `ship_interior.gd`), instanced
   under `Cockpit/Interior` in place of `ShipBottom`:
   - the dashboard, struts, floor and trim
   - the displays: `Label3D`s for text (unshaded, no depth fade) and mesh bars and pips
   - `ship_interior.gd` updates them each frame:
     - stamina from the ship's `LaunchStamina`
     - the round from the world's `RoundKeeper`
     - the Threat Level from the `ZurdDirector`

   With no keeper (a world without a round), the round display shows "free flight".
2. **`scenes/characters/player/player_ship.tscn`:**
   - `ShipBottom` goes; the interior scene comes in
   - the pedestal is moved to sit in the dashboard's recess
   - `LaunchStamina.lockout_mesh` points at the dashboard's trim
3. **`scenes/ui/hud/round_hud.gd`:** the status line goes; the game-over panel stays. The keeper
   still makes the HUD.
4. **Tests:**
   - the interior is there, under the leaning `Interior`
   - the stamina bar follows the meter and turns red while locked out
   - the round display shows the keeper's time, clouds, size and level
   - the threat pips follow the Threat Level
   - the 2D status line is gone, the game-over panel kept

   The existing lockout test keeps passing on the trim.
5. **Docs:** `CLAUDE.md` (Player: the cockpit; the round HUD) and a note in the Ship-Controls
   Design Doc.

## Built

- **Tuned from screenshots:**
  - the console's materials needed their faces wound for Godot's front faces, or they lit black
  - the gauge faces are unlit, so the lamp doesn't wash out the readings
  - the antler trophy stands on the console's left end, not on a strut
  - the struts are slimmer and further out (±64° to ±59°), near the edges of a 16:9 view
- **The pedestal** is brass now (`launch_preview.tscn`'s material), on the shelf at 48° right.
- **The Threat gauge** finds the director through a new group, `zurd_director`, and the round gauge
  finds the keeper through `round_keeper`.
- **Not checked on the wall rig mock-up** (`sandbox/test_wall_rig.tscn`); only at 1280×720.

## Revised 2026-12-06: placeholder look

Kept the shape and the gauges, dropped the lodge style: it's placeholder geometry until a modelled
interior replaces it.
- **Grey everywhere:** the console, struts and gauge frames use `checkerboard.gdshader` in two greys
  (0.1 m squares), with "TEMP" stamped along the console's front. The rail and the pedestal are plain
  grey.
- **Readings are white on near-black,** red for warnings as before.
- **Gone:** the studs, the plaque, the antlers, the strut caps and the lamp.
- **The stamina gauge is titled STAMINA** (was LAUNCH).
- **The round gauge shows the clock, clouds made and the next size,** not the Zurds' level, which the
  Threat gauge stands for. The interior writes this line itself; the keeper's `get_round_text` still
  has the level, for whoever wants it.

## Risks

- **The projected walls:** the dashboard covers the bottom of the view. It's kept low (about the
  bottom 20% at 16:9, as the beige ring is today) and checked on the wall rig mock-up
  (`sandbox/test_wall_rig.tscn`).
- **Readability:** the text displays are lit, so they read in a dark sky. Their size is set for a
  projected wall, so they may look large on a monitor.
- **Leaning:** everything is under `Interior`, so it leans in turns with the rest.
- **Cost:** a few dozen primitive meshes and some `Label3D`s. Nothing casts shadows, to keep the
  shadow pass free.

## Verification

- Tests above; full suite `RESULT: PASS`.
- Windowed screenshots before and after: idle, mid-launch with the stamina bar up, locked out, in a
  turn (lean), and at Threat 2 and 5. Also one on the wall rig.

## Questions (answered 2026-12-05)

1. **The look:** a (bridge dashboard, recommended), b (full canopy) or c (trophy room)? Or describe
   another.
2. **Which indicators go inside:** stamina, the round and Threat pips, as proposed? Add or remove any
   (for example Hostile Zurds nearby, or how full the nearest sculpture is toward a cloud)? The
   Threat Level is hidden from players today, so showing it is a design change.
3. **The round line:** move it onto the dashboard (proposed), or keep it at the top too?
4. **Colours:** dark blue-grey with cyan glow and red warnings (proposed), or keep today's warm beige
   and build on it?
