# Jiggling near a cloud, colour while inspecting, a frosted data card

Branch `eben/tinker` (local only). Status: **approved 2026-12-08** (answers below), building.

## Goal

Three changes the user asked for on 2026-12-08:

1. **No colour drain; a jiggle instead.** Remove the colour drain (plan `2026-12-08-colour-drain`)
   entirely. Instead, as a sculpture nears becoming a cloud, some of its objects start quickly
   swelling and shrinking, as if those parts were vibrating.
2. **Colour while inspecting.** On the progress overlay, when a cloud is inspected (X), its objects
   get back all their own colours before it drifts to the middle. When it goes back to its slot (A),
   it turns back into a white cloud.
3. **A frosted data card.** The card is no longer a black box. It is a white panel at low
   opacity with rounded corners, sized to its text, and the text is black.

## 1. The jiggle

### Taking out the colour drain

- **`sculpture_mass.gdshader`:**
  - Remove `max_drain`, `max_whiten`, `max_soften`, `blend_curve` and the cloud blend.
  - Fused objects keep their own colour and surface right up to the cloud. The red eat flash and
    the merge flash stay.
- **Before the drain plan, there was already a gentle late fade** toward white (`max_whiten` 0.45).
  "Delete it entirely" is taken to mean this goes too. Question 1 below asks.
- **`mass_manager.gd`:** remove the grown look:
  - `GROWN_LOOK_META`, `BLEND_MATERIAL`, `_grown_bodies`, `_update_grown_look`
    and `get_grown_progress`, and their calls.
  - A grown loose object looks like itself until it becomes a cloud.
- **`sculpture_mass.gd`:** remove `get_drained_color`. `apply_blend_look` goes back to being
  `_apply_look` alone. The blend material is still needed for the flash.
- **Tests:**
  - Delete `tests/unit/test_colour_drain.gd`.
  - Remove `test_a_grown_object_drains_of_colour_toward_a_cloud`.
- **Docs:** update the docs that mention the drain:
  - `CLAUDE.md`
  - the Sculpture-Mass and Cloud-Formation design docs
  - a note at the top of the colour-drain plan saying it was replaced by this plan

### Adding the jiggle

- **New `SculptureJiggle`** (`scenes/sculpture/sculpture_jiggle.gd`): a node in `game_systems.tscn`
  that holds the tunables and moves the meshes. It's kept out of `MassManager` because it's only a
  look.
- **When it runs:**
  - Every frame, for each sculpture that isn't a cloud and whose `cloud_progress` is at least
    `jiggle_start`, it picks some of the objects.
  - Each picked object's **visuals** (the `MassPiece`'s meshes, never its colliders) swell and
    shrink quickly, so physics, contacts and Zurd bites are unaffected.
- **How the movement grows:**
  - Fast: `jiggle_rate` Hz, with a little randomness per object so the objects don't move in step.
  - Small at first: up to `jiggle_amount` scale. The amount grows from `jiggle_start` to 100%.
  - More objects join as progress rises: from `jiggle_share_min` to `jiggle_share_max`.
- **Which objects:**
  - Taken at random.
  - Every `jiggle_swap_time` seconds one of them stops and another starts, so the shaking moves
    around the sculpture. Question 4 below asks.
- **Grown loose objects:**
  - An object grown from copies of one asset jiggles the same way by its parts ÷ threshold.
  - It's a single object, so the whole thing jiggles.
- **When it stops:**
  - When the cloud forms, all of it stops and the meshes get their exact scale back before
    `SculptureFx` puffs them up. The jiggle never fights the puff or the growth spring.
  - The jiggle sets a scale on top of each mesh's own scale, which is kept as meta. `SculptureFx`
    keeps scaling the piece node, and the jiggle scales only the mesh nodes under it.
- **The F10 cheat** makes its cloud at once, so no jiggle shows there.

#### Starting values (guesses until seen)

| Setting | Value |
|---|---|
| `jiggle_start` | 0.7 |
| `jiggle_rate` | 9 Hz |
| `jiggle_amount` | 0.06 → 0.15 |
| `jiggle_share_min` → `jiggle_share_max` | 15% → 50% |
| `swap_time` | 0.25 s (from the answers) |

## 2. Colour while inspecting

- **`CloudRecord`:** each mesh entry also keeps the object's **own materials** (each surface's
  override, else the mesh's), taken from the `MassPiece` when the cloud forms:
  - Fused objects keep their `surface_material_override`s under the blend/cloud `material_override`.
  - A mesh with none keeps the mesh's own.
- **`ProgressOverlay` builds the model as now** (white cloud look, puffs and ridges).
  - **On `inspect()`:** before the drift starts, every object mesh gets its own materials back
    (`material_override` cleared). The puffs and ridges are hidden, so it reads as the real objects.
  - **On the way back (A):** it turns white again before it drifts back to its slot. The cloud look,
    puffs and ridges return.
  - **Closing with Select while inspecting** resets it to white too, so it opens white next time.
  - Question 5 asks whether the colour should snap or fade at each change.
- **Lighting:** the slot's light and environment stay as they are. If the true colours look too
  dark or flat there, the inspect view's light gets a little brighter. Checked by screenshot.

## 3. The frosted data card

- **Style** (the card's `StyleBoxFlat`):
  - Background: white at `card_opacity` (0.35).
  - Rounded corners: `card_corner_radius` (18 px at 1080p, scaled with the screen).
  - A soft edge (`anti_aliasing`).
  - Padding a little wider than now.
  - No border.
- **Text:** black (`font_color`), the same VCR OSD Mono and size.
- **Size:**
  - The card keeps its column on the right and its top margin.
  - Its height now hugs the text instead of filling the screen's height.
  - It never grows past the screen; a very long inventory is cut short (as now).
- **What it sits over:** the backdrop is already blurred, so the low-opacity white reads as frosted
  glass. Question 7 asks whether to also blur what's directly behind the card.
- The "No clouds yet" label stays as it is: white text, centred, with no card behind it.
  Question 8 asks.

## Files

- **Item 1:**
  - `assets/shaders/sculpture_mass.gdshader`
  - `scenes/sculpture/sculpture_mass.gd`
  - `scenes/sculpture/mass_manager.gd`
  - new `scenes/sculpture/sculpture_jiggle.gd`
  - `scenes/world/game_systems.tscn`
- **Item 2:**
  - `scripts/progress/cloud_record.gd`
  - `scenes/ui/progress_overlay/progress_overlay.gd`
- **Item 3:** `progress_overlay.gd`
- **Tests:**
  - delete `tests/unit/test_colour_drain.gd`
  - edit `tests/scene/test_cloud_threshold.gd`
  - new `tests/scene/test_sculpture_jiggle.gd`
  - edit `tests/scene/test_progress_overlay.gd`
- **Docs:**
  - `CLAUDE.md`
  - the two design docs
  - this plan, its plan-log copy and index row

## Tests (rules, not tuning)

- **Jiggle:**
  - A sculpture below `jiggle_start` doesn't jiggle.
  - Above it, some of its meshes' scales move away from their base while its colliders don't.
  - When it becomes a cloud, every mesh is back at its base scale (then the puff).
  - A grown loose object above the start jiggles.
- **No drain:** a fused object's blend material has no drain settings left, and a sculpture at 90%
  shows the object's own colour.
- **Inspect colour:**
  - A slot's model wears the cloud look.
  - Once `inspect()` runs, its meshes wear their own materials and the puffs and ridges are hidden.
  - Once it's back in the slot, it wears the cloud look again.
  - Closing with Select while inspecting leaves it white.
- **Card:**
  - Its text colour is black.
  - Its background is white with opacity below 0.5, and its corners are rounded.
  - Its height is less than the screen's when the inventory is short.

The full suite must pass.

## Verification

1. Run `git status` and confirm the tree is clean. Run the full suite.
2. Take windowed screenshots of the card and of a cloud inspected in colour.
3. Commit, build and launch.
4. In the game:
   - Build a sculpture and watch it jiggle past 70%.
   - Press F10 and open Select.
   - Inspect a cloud, then go back.

## Risks

- **A scale jiggle may knock other effects.** `SculptureFx` scales the piece node (growth spring,
  cloud puff) while the jiggle scales the mesh nodes under it, so they multiply rather than overwrite.
- **Older clouds:** clouds made before this build only exist in a running game, and the log isn't
  saved, so every record has its materials.
- **Colour in the slot's lighting:** dark objects may look muddy under the overlay's single light.
  The screenshots check it.

## Questions

1. Remove **all** colour change before the cloud, so objects keep their full colour until the
   white burst? Or go back to the older gentle late fade toward white (before today's drain)?
2. Should the jiggle start at 70% of the way to a cloud, or earlier or later?
3. Should it get stronger and spread to more objects as the cloud nears (as planned), or stay
   the same once it starts?
4. Should the jiggling objects change every so often so it moves around the sculpture (as
   planned), or stay the same objects until the cloud?
5. Inspect colour: should the colour **snap** back at the start of the drift and snap to white at
   the start of the return (as planned), or **fade** over the drift?
6. Inspect colour: should the puffs and ridges hide while it's in colour (as planned), so you see
   the plain objects?
7. Should the card blur what's behind it (a true frosted glass) on top of the white, or just be
   the low-opacity white over the already-blurred screen?
8. Should the "No clouds yet" message also go black on a frosted panel, or stay white text on its
   own?

## Answers (2026-12-08)

1. Full colour right up to the burst: all colour change before the cloud goes, the older late fade too.
2. Start at 70%.
3. Stronger and spreading as the cloud nears.
4. Objects take turns in quick succession, several at a time, balanced: a fresh one starts as another
   stops, every `jiggle_swap_time` (0.25 s), so the count stays even.
5. Fade: the colour fades in over the drift to the middle and out over the drift back
   (`colour_fade` follows the inspect ease).
6. Puffs and ridges hide while it's in colour (they fade with it).
7. Try a blur behind the card too (its own copy of `blur.gdshader` under the panel).
8. "No clouds yet" stays white text on its own, centred on the screen.
