# Progress overlay: a halo that hugs the cloud, and a bigger hover growth

**Status: built 2026-12-08.**

Branch `eben/tinker` (local only). Follows plan `2026-12-08-progress-grid` (built, `43bbd01`).

## Goal

1. **A halo that hugs the cloud:** the selected cloud's halo follows its outline as a soft glow,
   instead of a lit square frame around its slot.
   - It keeps what it has today: the colours (purple, gold, sky blue, white, one per pulse), the
     swell at the PAUSED text's speed, and the steady opacity.
   - Because the cloud turns, the glow changes shape with it every frame.
2. **Bigger hover growth:** the selected (hovered) cloud grows a little more: `selected_scale` goes
   from 1.2 to 1.4.

## How

- **Where the glow comes from:** each slot already draws its cloud into its own picture, which has a
  see-through background.
  - The glow is a 2D shader, `assets/shaders/cloud_glow.gdshader`, put on the selected slot only.
  - It reads that picture's see-through parts. Where a pixel is empty but the cloud is near, it
    draws the halo colour, fading with distance (a ring of taps around each pixel, as the blur does).
  - The cloud itself is drawn unchanged on top.
- **The swell:** the glow's width (`halo_width`, in pixels at 1080p, scaled with the screen) grows by
  `halo_swell` at the top of each pulse and shrinks back. The swell is bigger than today's 5%, about
  40% of the width, so it reads on a thin glow.
- **Room:** the clouds already sit at 0.8 of their slot. At 1.4 the selected cloud fills about the
  whole height, and the glow would be clipped at the slot's edge where the cloud touches it.
  - So `model_fit` goes from 0.8 to 0.67, which puts the selected cloud at about 0.94.
  - That leaves room for the glow.
- **Code:** in `progress_overlay.gd`:
  - The square halo (`ColorRect`, `halo.gdshader`, `halo_padding`) is removed and the file deleted.
  - Each slot gets the glow material, switched on only for the selected slot.
  - `get_halo()` is replaced by `get_halo_slot()` (the slot glowing now), plus `get_halo_width()`
    and `get_halo_color()` for the tests.

## Tests (`tests/scene/test_progress_overlay.gd`, the halo test reworked)

- **It's on the cloud:** the glow is on the selected slot only, and follows the selection.
- **The pulse:** its width shrinks half a pause pulse later and is back a whole pulse later.
- **Steady:** its opacity never changes.
- **Colour:** its colour moves on.
- **No clouds:** nothing glows.
- **The growing test still holds:** the selected cloud is bigger than the others.

## Verification

1. Check the tree is clean (`git status`).
2. Run the full suite.
3. Commit locally, build and launch.
4. In game, press F10 a few times, then Select. Check:
   - The glow hugs each cloud's shape as it turns.
   - The selected one is a bit bigger than before.
5. Tune `halo_width`, `halo_swell` and `selected_scale` by eye.

## Risks

- **Cost:** the glow reads the picture at about 16 points per pixel, on one slot only. That's small.
- **Thin parts:** the ridges and small puffs get a glow too. That should read as part of the cloud's
  outline.

## Answered (2026-12-08)

1. A soft glow.
2. Hover growth 1.4Ã—.

Nothing open.