# Sculptures drain of colour as they near a cloud

**Status: built 2026-12-08, then removed the same day** (the look was too drab): replaced by the jiggle in `2026-12-08-jiggle-colour-card-plan.md`.

Branch `eben/tinker` (local only).

## Goal

A sculpture shows how close it is to becoming a cloud by losing its colour, steadily from its first
fused object.
- **Drain:** each object's colour drains toward grey *and* washes toward white.
- **Pace:** it changes evenly with progress, from the first fuse onward.
- **Just before:** each object is pale and almost colourless, with a hint of its own colour left.
- **Becoming a cloud:** stays the jump it is today (the white burst).
- **Grown objects:** an object grown from copies of one asset gets the same drain as it gains
  copies, so it shows its progress too.

**Today:** objects shift 45% toward white and a little toward matte, saved for the last stretch
(`blend_curve` 1.5). Grown loose objects never change.

## Changes

### 1. The look (`assets/shaders/sculpture_mass.gdshader`)
- **New `max_drain` (0.8):** how far the object's colour has drained toward its own grey (its
  brightness) by the end. 0.8 keeps a fifth of the colour.
- **`max_whiten` 0.45 → 0.5:** that grey also washes toward white.
- **Order:** drain first, then whiten, so the result is a pale, faintly tinted version of the object
  rather than plain white.
- **`blend_curve` 1.5 → 1.0:** even change from the start.
- **Matte shift:** `max_soften` stays as it is.
- **Unchanged:** opaque, shadows, the eaten and merge flashes.

### 2. Grown objects (`scenes/sculpture/mass_manager.gd`)
- **When it applies:** a loose object with more than one part gets the sculpture look on its own,
  through its own copy of the material. Its progress is its parts ÷ the cloud threshold, the same
  measure a sculpture uses.
- **The material:** made the way a mass makes its look (`SculptureMass._apply_look`). The object's
  original colour, roughness and metal are copied in, so it drains from its own look. That code moves
  to a small shared helper both use.
- **When it's updated:** whenever a loose object's parts change:
  - combining
  - a Zurd biting a part off
  - a grown object breaking off a sculpture
  - after each cloud, when the threshold rises (`_refresh_masses` also refreshes grown loose
    objects, as it does sculptures)
- **Back to one part:** an object that gets back to a single part keeps the material at its small
  progress. It's almost its own look again, so there's no swap back.
- **Fusing in:** a grown object that fuses into a sculpture takes the sculpture's material, as every
  fused object does. Its colour then follows the sculpture's progress.

## Tests

- **Unit** (`tests/unit/`, new `test_colour_drain.gd`), on the shader's numbers through a small GDScript
  copy of its blend (`SculptureMass.get_drained_color(color, progress)`, which the shader matches
  line for line):
  - At 0 a colour is itself.
  - At 0.5 it's less saturated and lighter.
  - At 1 it's paler still but not grey: some hue is left.
  - Grey stays grey.
- **Scene** (`test_cloud_threshold.gd`):
  - A loose object grown to 3 parts with a threshold of 10 has the sculpture material, with
    `cloud_amount` 0.3.
  - Combining once more raises it.
  - After another cloud forms and the threshold rises, it drops.
  - A single loose object keeps its own material.

## Verification
1. Check the tree is clean (`git status`).
2. Run the full suite.
3. Commit locally, build and launch.
4. In game:
   - Build a sculpture: its colours should fade steadily as it grows, pale with a hint of colour
     near the end.
   - Spam one asset: the grown object should pale the same way.
5. Tune `max_drain`, `max_whiten` by eye.

## Risks
- **Readability:** near the end, sculptures of light-coloured objects will look alike. The burst at
  100% still makes the moment clear.
- **One material per grown object:** a new material copy for each grown loose object. They're few, and
  each mass already has one.

## Open questions
None: the answers (2026-12-08) were a mix of grey and white, a hint of colour left, gradual from the
start, and grown objects included.
