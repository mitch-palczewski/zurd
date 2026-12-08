# Progress overlay: inspect a cloud

**Status: built 2026-12-08.**

Branch `eben/tinker` (local only). Builds on the progress overlay (plans `2026-12-08-progress-grid`,
`2026-12-08-form-fitting-halo`). The model is item inspection in Fallout 4 and the Resident Evil
remakes: the item comes up big in the middle, everything else falls back out of focus, and you turn
it in your hands.

## Goal

**Opening an inspection:** on the Select menu, **X** on the 8BitDo opens one for the selected
(hovered) cloud:
1. The cloud grows and drifts from its slot into the middle of the screen, drawn larger and in more
   detail.
2. The grid of other clouds (and the data card, question 3) blurs out of focus, with the same blur as
   the backdrop and the pause screen.
3. The stick left / right turns the cloud by hand, as long as it's held. It doesn't turn by itself
   while inspected (question 2).

**Closing it:** **A** plays the same animation in reverse: the cloud shrinks and drifts back into
its slot, the blur clears, and the grid is as it was, with the same cloud selected and turning.

## Buttons

No new input actions. Inspecting reuses the ship's actions, read only while the overlay is open (the
game is paused then, so nothing launches or swats):

| What | Action | 8BitDo | Keyboard |
|---|---|---|---|
| Inspect | `launch_station_fire` | X | Space / K |
| Back to the grid | `ship_swat_ahead` | A | E |
| Turn the cloud | `ship_turn_left` / `ship_turn_right` (held) | stick / d-pad left, right | A / D |

- **Arcade kit:** because these are existing actions, the arcade kit gets inspecting automatically,
  on whatever buttons it learned for launch and swat.
- **While inspecting:**
  - Moving the selection is off.
  - Select still closes the whole overlay straight away (question 5).
  - The pause button still does nothing, as today.

## How

All in `scenes/ui/progress_overlay/progress_overlay.gd` unless noted.

- **The inspect view:**
  - It's one more `SubViewportContainer` and `SubViewport`, built once, above a new blur layer and
    hidden until used.
  - It has its own camera, light and environment, matching the slots' (question 6).
  - It draws at its full on-screen size with 4Ã— MSAA. That makes the cloud sharper and more detailed
    than in its small slot: the same model, more pixels.
- **Opening:**
  - The cloud's model moves from its slot into the inspect view.
  - The view starts at the slot's exact rect, so the swap can't be seen.
  - It then tweens, over `inspect_time` (0.45 s, ease in-out), to a square in the middle of the screen
    `inspect_size` (0.8) of the screen's height.
  - Meanwhile the new blur layer fades in over the grid and card.
  - The glow halo goes with the cloud (question 4).
  - The model keeps the angle it had, so it doesn't jump.
- **Turning:**
  - Held left / right turns it at `inspect_turn_speed` (1.8 rad/s).
  - It eases in and out over `inspect_turn_ease` (0.15 s), so it feels weighty rather than stepped.
- **Closing:** the same tween backwards to the slot's rect. Then the model goes back into its slot,
  and the blur fades out.
  - The angle you turned it to is kept, and it carries on turning slowly from there.
- **Mouse:** the mouse isn't used for inspecting, because the menu is for the controller. Hover
  still selects while not inspecting.
- **Blur:**
  - The blur layer is a `ColorRect` with `blur.gdshader`, the same shader the backdrop uses.
  - Its strength fades in and out by tweening `blur_amount` from 0 to the shader's value.
  - Only the grid and card behind it get the extra blur. The backdrop is already blurred.

## Tests (`tests/scene/test_progress_overlay.gd`)

- **Inspecting:**
  - With clouds and one selected, the inspect action opens the inspection (`is_inspecting`).
  - The selected cloud's model is now in the inspect view.
  - After `inspect_time`, the view is bigger than a slot and centred on the screen.
  - The blur layer is visible.
- **Turning:**
  - Holding right turns the model one way, holding left the other.
  - Not holding either, it stays still.
- **Back:**
  - The back action reverses it.
  - After `inspect_time`, the model is back in its slot, the blur layer is hidden, the selection
    hasn't changed and the cloud turns again on its own.
- **Moving is off:** while inspecting, left / right don't move the selection.
- **Nothing selected:** with no clouds, the inspect action does nothing.
- **Select closes everything:** Select while inspecting closes the overlay. Opening it again shows
  the grid, not the inspection.

## Verification

1. Check the tree is clean (`git status`).
2. Run the full suite.
3. Commit locally, build and launch.
4. In game: press F10 a few times, Select, move to a cloud and press X. Check:
   - It drifts and grows to the middle.
   - The grid blurs.
   - The stick turns it.
   - A sends it back into its slot.
5. Tune `inspect_time`, `inspect_size` and `inspect_turn_speed` by eye.

## Risks

- **Cost:** one big 3D view at 4Ã— MSAA while inspecting. It's the same size as one slot was in the old
  row, only larger, and only one cloud. That's small.
- **Detail is resolution only:** the cloud is the same model. "More detailed" here means drawn bigger
  and sharper, with the puffs and ridges visible. No extra modelling.

## Answered (2026-12-08)

1. More detail means larger and sharper; nothing new beside it.
2. Stick up / down tilts it toward and away from you (`ship_forward` / `ship_reverse`, held, eased
   like the turn, held within Â±80Â°), and it doesn't turn by itself while inspected.
3. The data card stays sharp beside the cloud: the blur and the darkening go over the grid and the
   backdrop only, and the card is drawn above them.
4. The halo is dropped while inspecting and comes back once the cloud is back in its slot.
5. Select while inspecting closes the whole menu at once.
6. The screen behind the cloud darkens, fading in and out slowly and smoothly like a dimmer switch:
   a black layer under the cloud and card, eased to `dim_strength` (0.55) over `dim_time` (1.5 s, a
   smoothstep curve, slower than the drift so it settles after it). A closes it the same way.
7. Y zooms in and B zooms out while held (`ship_rise` / `ship_sink`; Shift / Ctrl on the keyboard),
   between `zoom_min` (0.6) and `zoom_max` (1.8). Zoom and tilt ease back to normal as A returns the
   cloud; its turn is kept.

**How it's drawn, settled while building:** the inspect view covers the whole screen (a transparent
3D view, so a zoomed cloud is never cut off by a square), and starts scaled down to exactly the slot's
rect, so the swap can't be seen. It then grows to full size while the cloud grows toward
`inspect_scale` of the slot look. The tests add: up / down tilt, Y / B zoom within its limits, the
darkening fading in gradually (part way after the drift, full after `dim_time`), and the halo gone
while inspecting.

## Tuning after playtest (2026-12-08)

- **Slower:** the drift into the middle takes 0.7 s (was 0.45). The zoom is slower (0.6 doublings per
  second, was 1.2) and eases up to speed and to a stop over `zoom_ease` (0.35 s), like the turning.
- **Centred beside the card:** the cloud settles in the middle of the space between the screen's left
  edge and the data card (`get_inspect_center`), not the middle of the screen.
- **Bigger, sized to fit:** `inspect_scale` is replaced by `inspect_max_fill` (0.95). When a cloud is
  inspected, its objects' boxes are seen through the inspect camera. That sets a size where, at full
  zoom, its outline fills 95% of that space's width or height, whichever it reaches first.
  - `zoom_max` drops from 1.8 to 1.5, so the size at rest is bigger too.
  - Checked with screenshots at 1920×1080: full zoom ran from the left margin to just short of the
    card.
- **Tilt goes all the way round** (asked 2026-12-08): up / down tilt the cloud full circle for as
  long as they're held. `inspect_max_tilt` is removed. When A puts the cloud back, the tilt eases back
  the short way (wrapped to ±180°).
