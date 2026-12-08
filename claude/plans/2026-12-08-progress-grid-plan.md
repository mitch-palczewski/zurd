# Progress overlay: blurred backdrop, a 4-wide grid, a growing selection and a halo

**Status: built 2026-12-08** (with F9 removed, as asked at the go-ahead).

Branch `eben/tinker` (local only). Changes the progress overlay from plan
`2026-12-06-progress-screen` (Select / Tab).

## Goal

1. **Backdrop:** the game behind the overlay is out of focus exactly as on the pause screen
   (`blur.gdshader`, same settings), with its colours kept. No more desaturating or dimming.
2. **Grid:** the clouds sit in a grid 4 across, at the top right of the space beside the data card.
   - They read left to right.
   - When a row is full, a new row starts below it.
   - The rows stay still; only the selection moves.
3. **Selection grows:** the selected cloud keeps turning, and it also eases up to a slightly bigger
   size than the others. It shrinks back when the selection moves on.
4. **Halo:** a glowing frame around the selected cloud's slot. It swells slightly in size and back at
   the speed of the PAUSED text (`PauseScreen.pulse_period`, 2.5 s). Its opacity stays the same. It
   cycles through a few of the payoff's vivid colours.

## Changes

All in `scenes/ui/progress_overlay/progress_overlay.gd` unless noted.

### 1. Backdrop
- **Still kept:** the overlay still takes a still and stops drawing the world while open, which keeps
  it cheap.
  - The still is drawn plain.
  - A full-screen rect with `blur.gdshader` sits on top of it and blurs whatever is behind it, as on
    the pause screen.
  - Headless (no still), it blurs the live screen.
- **Blur settings:** the blur uses the pause screen's shader, so both screens always match.
  `blur_amount` and `spread` stay the shader's defaults (3 and 12).
- **Delete** `assets/shaders/desaturate.gdshader` (nothing else uses it).

### 2. Grid
- **Settings:** `visible_count` is replaced by `columns` (4) and `visible_rows` (3).
- **Layout:**
  - A `GridContainer` of `columns × visible_rows` slots, anchored to the top right of the space left
    of the data card. The card stays where it is, on the right.
  - Cloud 1 is top left of the grid, and the clouds read left to right, row by row.
  - Slots that hold no cloud yet are left empty, so the grid keeps its place.
- **Moving the selection:** only the selection moves (the grid shifts only past 12 clouds, below).
  - Turn left / right steps one cloud and carries on into the next or previous row. It stops at the
    first and last cloud.
  - `ship_forward` / `ship_reverse` (stick or d-pad up/down, W / S) step a row up or down. They
    stop at the top or bottom.
- **More than 12 clouds:** moving the selection down past the third row shifts the grid up one row
  (and back down past the top row). That is the only time the rows move.
- **When it opens:** the last cloud made is selected, as today.
- **Mouse:** hovering over a cloud selects it, as today.

### 3. Selection grows
- **Room to grow:** each model is fitted a little smaller than today, so it can grow inside its slot
  without being clipped.
- **New setting:** `selected_scale` (1.2).
- **Easing:** the selected model eases to `selected_scale` over `grow_time` (0.15 s); the one left
  behind eases back to 1.
- **Redraws:** a slot whose cloud is still changing size keeps redrawing until it settles. Then it's
  drawn once, as today.

### 4. Halo
- **The frame:** a `ColorRect` with a new shader, `assets/shaders/halo.gdshader`.
  - It draws a glowing border that follows the slot's square edges and fades softly outward.
  - It sits on the selected slot, a little bigger than it, so it frames the cloud.
- **Pulse:**
  - Only the size changes: the frame swells by `halo_swell` (a few percent) and back.
  - The swell uses the PAUSED text's cosine and period. The overlay reads `pulse_period` from its
    `pause_screen`, so the two stay in step if one is tuned.
  - The opacity never changes.
- **Colours:**
  - `halo_colors` holds pool purple, canopy gold, a saturated sky blue and the burst white. I'll pick
    the exact values from the world by eye.
  - It blends smoothly from one colour to the next over each pulse.
- **Moving the selection:** the frame jumps to the new selected slot.
- **No clouds:** no frame.

### 5. F10: a random cloud for the log (dev cheat)
- **The action:** a new input action, `dev_record_cloud`, on **F10** (`project.godot`), handled by
  `DevCheats` (`scenes/world/dev_cheats.gd`).
- **F9 is removed** (asked 2026-12-08, with the go-ahead): the `dev_form_cloud` action,
  `DevCheats.form_cloud`, `MassManager.form_cloud_near` and `CloudLog.DEV_CLOUD_META` go. Tests that
  used `form_cloud_near` as a quick way to make a cloud call `SculptureMass.force_cloud()` instead.
  `test_dev_cheats.gd` is rewritten for F10.
- **What it makes:** each press makes a fresh sculpture 120 m ahead of the ship and turns it into a
  cloud at once.
  - It uses a random 3–12 catalog objects, some of them grown from a few copies, so the cards show
    varied sizes and inventories.
  - The whole cloud payoff plays.
- **It's recorded:** these go in the `CloudLog`, so they show in the progress
  overlay.
- **Code:** in `mass_manager.gd`, `_make_cheat_sculpture` takes an object count and a chance of
  growing each object. A new `form_random_cloud(at)` calls it.
- **Exported builds:** like F9 did, it ships in exported builds. Add it to the Known gaps line in
  `CLAUDE.md`.

### Docs
- Repo `CLAUDE.md`, Progress overlay paragraph, inputs line (F10) and Known gaps.
- Private `.claude/CLAUDE.md`, Dev cheats section: F10.
- This plan, with a plan-log copy and an index row.

## Tests (`tests/scene/test_progress_overlay.gd`)

- **The backdrop:** its blur rect uses the pause screen's blur shader, and nothing uses a
  desaturating shader.
- **The grid** (replaces the row test), with fake records:
  - The last cloud is selected.
  - Up and down move by 4, and stop at the ends.
  - Right from the last cloud of a row goes to the first of the next row.
  - Each cloud's slot stays the same while the selection moves within the 3 rows.
  - With 14 records, moving below the third row shifts the grid up one row, keeping the selection
    in view.
  - The others still don't turn.
- **Growing:** after a moment the selected model is bigger than an unselected one. After moving on,
  the old one is back to its normal size.
- **The halo:**
  - It sits on the selected slot and follows the selection.
  - Its size swells and shrinks over a `pulse_period`.
  - Its opacity stays the same.
  - Its colour changes over time.
  - It isn't shown with no clouds.
- **F10** (in `test_progress_overlay.gd`): `form_random_cloud` makes a cloud that is recorded in the
  `CloudLog`, with at least 3 objects. `test_dev_cheats.gd`: F10 is bound, there is no F9 action, and a press makes a cloud ahead.

Tests check rules, not tuning: no exact sizes or colours.

## Verification
1. Check the tree is clean (`git status`).
2. Run the full suite.
3. Commit locally, build and launch.
4. In game, press F10 a few times and press Select. Check:
   - Press F10 a few times. Each press makes a cloud that shows in the menu.
   - The world is blurred, not grey.
   - The clouds sit in a grid of 4 at the top right, beside the card.
   - The selected cloud is bigger and turning, inside a coloured frame swelling at PAUSED's pace.
5. Tune `selected_scale`, the frame's size and the colours by eye.

## Risks
- **More slots:** 12 slots instead of 5 means 12 SubViewports. Only the selected one (and any still
  changing size) redraws every frame, so the cost is mainly memory, small at these sizes.
- **Smaller clouds:** the slots get smaller than today's row, because there are 4 across, then 3
  rows. Each cloud still fills its slot.

## Answered (2026-12-08)

1. The clouds run left to right; the grid starts at the top right of the screen.
2. 3 rows on screen.
3. The rows stay still; only the selection moves.
4. (b) A few vivid payoff colours: pool purple, canopy gold, sky blue, burst white.
5. The halo follows the frame's square edges.
6. It swells slightly in size. The opacity is not affected, and only the speed follows the PAUSED text.

7. (b) Past 12 clouds, the grid shifts up a row when the selection moves below the third row.
8. The data card stays where it is, on the right.

Nothing open.