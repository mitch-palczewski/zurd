# Lighting pass (plan, 2026-12-12)

## Goal

Build the Lighting Design Doc (`claude/design/Lighting Design Doc.md`, agreed 2026-12-12):

- a cloudless, bright daytime-blue sky made in code, with a sun disc the sun light shines from;
- the AgX tonemapper, with less ambient light and a stronger, slightly warm sun;
- a longer shadow range (shorter again on Low);
- distance fog with aerial perspective;
- the cockpit lit by a neutral light of its own;
- glow on the target rings only, as a Performance setting;
- each world's lighting in a `.tres` of its own;
- a screenshot tool to compare lighting before and after.

The sun and ambient numbers below are first tries: the look is tuned with the screenshot tool
(step 1) and judged on the projector later.

## Files to touch

**New**

- `scenes/tools/lighting_shots/lighting_shots.tscn` + `lighting_shots.gd`: the screenshot tool
  (step 1).
- `assets/shaders/sky.gdshader` (`shader_type sky`): the sky (gradient, below-horizon colour,
  sun disc).
- `assets/shaders/sky_gradient.gdshaderinc`: `sky_color(dir)` and its colour uniforms, shared by
  the sky and the sky canopy. Replaces `sky_match.gdshaderinc` (deleted).
- `assets/lighting/default.tres` (the base world's), `world01.tres`, `world02.tres`,
  `ocean.tres` (world04): `Environment` resources, each holding its own sky material. They start
  identical, as decided (§3, q21).
- `tests/scene/test_lighting.gd`: new checks (Tests).

**Changed**

- `scenes/world/environment.tscn`: the `WorldEnvironment` points at `default.tres`; the sun gets
  its energy, colour, shadow distance and a cull mask leaving out the cockpit layer.
- `scenes/world/zurd_world01.tscn`, `zurd_world02.tscn`, `zurd_world04.tscn`: *Editable Children*
  on `Environment`, the `WorldEnvironment` pointed at the world's `.tres`.
- `assets/shaders/sky_canopy.gdshader`, `assets/materials/scenery/sky_canopy.tres`: use the
  shared sky function in place of the panorama uniforms.
- `scenes/scenery/sky_canopy.gd`: gives its shells its own copy of the canopy material, with the
  world sky's colour uniforms copied onto it (so the saved `.tres` is never changed, in the
  editor or in the game).
- `scripts/autoload/graphics.gd`: Low shortens the sun's shadow distance; a new *Glow* setting
  (Off / On: Low off, Medium and High on) applied to every `WorldEnvironment` as it enters the
  tree, its own value kept in `_graphics_original` like the others.
- `scenes/ui/menus/main_menu.gd`: only if its Performance panel doesn't list `Graphics.SETTINGS`
  by itself (to check).
- `scenes/characters/player/interior/ship_interior.gd`: every built mesh and label goes on the
  cockpit layer only (they already cast no shadows).
- `scenes/characters/player/player_ship.tscn`: a `CockpitLight` (`DirectionalLight3D`, neutral
  white, no shadows, cull mask = cockpit layer) under `Cockpit/Interior`.
- `scenes/scenery/planar_reflection.gd`: the default `cull_mask` also leaves out the cockpit
  layer (no scene saves its own value).
- `project.godot`: render layer 19 named *Cockpit*.
- `scenes/sculpture/sculpture_target.tscn`, `cloud_target.tscn` (and their scripts if the
  colour is set in code, as `sculpture_target.gd` does): the rings made brighter than the glow
  threshold.
- `tests/scene/test_graphics_in_world.gd`, `tests/unit/test_graphics.gd`,
  `tests/scene/test_ship_interior.gd`: extended (Tests).
- Docs: `CLAUDE.md` (a Lighting entry under key systems, the *Glow* setting in Graphics, render
  layer 19 under conventions, the new tool in the repo layout), `claude/ONBOARDING.md` where it
  describes the environment, the design doc's status line.

## Steps

Each step is a commit of its own, after the tests pass.

0. **Clean tree.** `git status` shows the uncommitted cloud-chase work. Before step 1, ask
   whether to commit it first (recommended), build on top, or stop.

1. **Screenshot tool, then the "before" shots.** `lighting_shots.tscn` runs windowed (F6 or the
   command line; the headless dummy renderer draws no pixels). For each of the three worlds, it
   loads the world with no Zurds (`spawn_at_start` off), no round and the fashion show off; it
   freezes time-driven shader movement (canopy `morph_speed` and `drift`, ocean clock, pool
   ripples) and hides the cockpit's moving readings. Then it puts the camera at a few fixed views
   and saves PNGs to a folder given on the command line (default `user://lighting_shots/<date-time>/`):
   - the ground near the start;
   - a sculpture built from a fixed list of catalog objects at a fixed spot;
   - a cloud;
   - the horizon;
   - looking up;
   - the cockpit.

   The cloud is formed with `form_cloud_near` and shot after it reaches the sky, from a fixed
   offset relative to it. Its ring and tumble are random, so cloud shots are compared side by
   side, not pixel-diffed. Capture the "before" set.

2. **Sky.** Write `sky_gradient.gdshaderinc` and `sky.gdshader`:
   - **gradient:** horizon colour to zenith colour with a curve setting;
   - **below the horizon:** the horizon colour, darkening a little toward straight down;
   - **sun disc:** drawn along `LIGHT0_DIRECTION`, with its own size and softness uniforms (not
     the light's `light_angular_distance`, which would also turn on costly soft shadows);
   - **no `TIME`,** so the ambient and reflection maps update only when it changes.

   Create the four `.tres` files with it, then switch the canopy to the shared function, copying
   the colours from the world's sky material. Ambient and reflections come from the sky.

3. **Tonemapper, light balance, fog.** In every `.tres`:
   - **tonemapper:** AgX, then tune exposure;
   - **ambient:** about 1–1.5 (from 3.92);
   - **fog:** depth fog with high aerial perspective, partial sky affect, the fog colour = the
     horizon colour, and height fog that thins with height but leaves far clouds a little faded.

   On the sun: energy up and a slightly warm colour. Point the three worlds at their `.tres`
   files. Take shots after each change and compare. If the canopy turns a different colour from
   the sky under the fog, give its shader `fog_disabled`.

4. **Shadows.** Set the sun's `directional_shadow_max_distance` to about 300 m with 4 splits, and
   tune the split offsets. Low uses about 150 m in `Graphics`, and High gives the sun its own
   value back.

5. **Cockpit.** Name layer 19 *Cockpit* and put `ShipInterior`'s parts on it. Add the
   `CockpitLight`. The world's sun and the reflection camera leave the layer out.

6. **Glow.** In every `.tres`: glow on, with a high HDR threshold. Make the two target rings
   brighter than the threshold, and check that clouds, the sun disc and ocean glints stay under
   it. Then add the *Glow* setting to `Graphics`.

7. **Docs.** Update `CLAUDE.md`, `ONBOARDING.md` and the design doc's status. Take the "after"
   shots of every world for review.

## Starting values (to tune in steps 3–6)

| What | Today | First try |
|---|---|---|
| Tonemapper | Linear | AgX, exposure about 1.0–1.6 |
| Ambient energy (source: sky) | 3.92 | 1.0–1.5 |
| Sun energy / colour | 1.0 / white | about 1.5–2 / slightly warm |
| Shadow distance (High / Low) | 100 m / 100 m | 300 m / 150 m |
| Fog | off | depth fog, aerial perspective about 0.7, sky affect about 0.5, height fog |
| Glow | off | on, high HDR threshold; only the rings above it |

## Tests

They check rules, not tuning (`tests/README.md`).

- **`test_lighting.gd` (new, scene):**
  - Each of `zurd_world01`, `02` and `04` uses its own `Environment` from `assets/lighting/`, and
    the base world uses `default.tres`.
  - Every one of them uses the AgX tonemapper and takes its ambient light from the sky.
  - The world's sun leaves out the cockpit layer.
  - The `CockpitLight` lights only the cockpit layer and casts no shadows.
  - The reflection camera's mask leaves out the cockpit layer.
  - In `zurd_world02`, the sky canopy's sky colours match the world sky's, and the saved
    `sky_canopy.tres` is unchanged.
- **`test_ship_interior.gd`:** every mesh and label `ShipInterior` builds is on the cockpit layer
  only.
- **`test_graphics.gd` (unit):** Low has glow off, Medium and High on; a saved config without the
  glow key loads the preset's value.
- **`test_graphics_in_world.gd`:**
  - Low shortens the sun's shadow distance, and High gives its own back.
  - Glow off turns the `WorldEnvironment`'s glow off, and High gives it back, also after
    `SculptureFx` has swapped in its own copy of the environment.
- **`test_world_layout.gd`:** unchanged and still passing (the `Environment` nodes stay where
  they are).

## Risks

- **AgX looks darker and greyer.** Exposure brings back the brightness. If it still looks flat,
  try AgX's contrast setting (if the 4.7 Inspector offers it) before falling back to Filmic.
- **Glow on unshaded rings.** The target rings use unshaded `StandardMaterial3D`s, which may
  ignore emission. If they do, use an HDR albedo colour above 1, or a small unshaded shader that
  outputs above 1; step 6 finds which works. Any pixel above the threshold glows, so the
  threshold must clear the brightest cloud lit side, the ocean's sun glints and the pool's
  reflection.
- **The canopy in the editor.** `SkyCanopy` is `@tool`, and finding the world's sky from inside
  the edited scene may not work the same way in the editor as in the game. Fallback: the shared
  include's own defaults, which equal `default.tres`'s colours.
- **Editable Children on `Environment`** in three worlds: a world keeps its overrides by node
  path, so renaming the base's sun or `WorldEnvironment` later would drop them.
  `test_world_layout` already pins those paths.
- **Fog on custom shaders.** Every spatial shader without `fog_disabled` gets fog: the clouds,
  ridges, puffs, ocean and canopy. Far clouds fading a little is wanted; anything else that looks
  wrong in the shots gets looked at one by one.
- **The pixel-diffed shots** need everything frozen. Anything still moving (puffs, wisps,
  breathing) makes noise in the diff, so cloud shots are compared side by side.
- **Cost:** check the frame time with F3 on the integrated GPU before and after (fog and AgX
  about free, glow 1–2 ms, the sky about the same as the panorama).

## Decisions (approved 2026-12-12)

The plan was approved as written, with "yes" to the open questions:

1. **`zurd_world03.tscn`** gets the default lighting from the base world, with no `.tres` of its
   own.
2. **The fashion show** switches its stage's `Environment` from Filmic to AgX, so clouds look
   the same on the show as in the sky (step 3; `scenes/ui/fashion_show/fashion_show.tscn`).
   Its exposure is retuned so the show stays as bright as it is now.
3. **The screenshot tool** is listed in the main menu with the other tools, and also runs with
   F6 and from the command line (step 1; `scenes/ui/menus/main_menu.gd` or `.tscn`).
4. **Shots stay out of the repo** for now, in `user://lighting_shots/`. Claude's choice: a set of
   PNGs per world is tens of MB in git history for every lighting change. A reference set can be
   committed later if the team wants one.

## Amendment: as built (2026-12-13)

Steps 1–5 and 7 were built, each committed on its own after the full suite passed. What changed
from the plan:

- **Step 6 (glow) was dropped.** With AgX a ring bright enough to pass a high glow threshold
  turns pale cream, and the rings' unshaded materials ignore emission (probe renders). Asked
  again, the team chose no glow: no glow in the `.tres` files, no *Glow* setting, the rings
  unchanged. Lighting Design Doc §4.5.
- **AgX contrast:** `tonemap_agx_contrast` 1.4 (the default 1.25 looked grey); exposure 1.15.
  The fashion show's stage: AgX at exposure 1.8, default contrast, measured to stay about as
  bright as with Filmic.
- **Fog:** no height fog; an even thin fog (density 0.0001) fades far clouds a little. The
  canopy kept its fog: it still matched the sky.
- **The sky canopy** gets the sky's colours as instance uniforms copied by `SkyCanopy` (not an
  own copy of the material), so the shared `sky_canopy.tres` is never changed and tuning it in
  the Inspector still shows at once.
- **The cockpit layer** covers everything under `Cockpit/Interior`, the pedestal's objects
  included, in the game only. `CockpitLight` is *light only*, so it never becomes the sky's sun.
- **The shots tool** frames a ring of the first eight catalog objects (frozen, not a sculpture)
  for the "objects" view, and hides the cockpit outside its own shot.
- **Tests added:** `tests/scene/test_lighting.gd` (the base world's lighting and sky, each world's
  own `.tres` with AgX and fog, the canopy taking the sky's colours and following a change, the
  cockpit's light and layer, the reflection leaving the cockpit out, the fashion show on AgX);
  `test_ship_interior.gd` (everything in the cockpit on its layer, parts added later too);
  `test_graphics_in_world.gd` (Low shortens the sun's shadow distance, High gives it back).
- **Commit attribution:** the step commits end with `Co-Authored-By: Claude Opus 5.5` instead
  of the `Claude Opus 4.8` line `CLAUDE.md` asks for.
