# Ocean world plan

Status: **approved and built** (2026-11-26); see "As built" at the end. First answers are in "Answers (round 1)" at
the end; they override the sections above where they differ.

## Goal

A new world, `zurd_world04`, that is open ocean in every direction with medium, rolling waves:
- the sea reaches the horizon wherever the ship flies (no edge, no tiling seams);
- the waves move and look like a real swell, not a flat plane with ripples;
- the ship, Zurds and objects can't go under it;
- it fits the existing worlds: `base_world.tscn` plus one scenery scene, the same environment,
  and it respects the Graphics settings so it stays cheap on the integrated GPU.

## How "infinite" works

Nothing is infinitely big; the sea **follows the camera**.

1. **Mesh:** `Ocean` (`@tool`, `scenes/scenery/ocean.gd`) builds one mesh in code: a dense square
   grid in the middle (about 400 m across, a vertex every ~1 m) surrounded by rings whose vertex
   spacing doubles each ring, out to the camera's far plane (12 km). Near water gets detail,
   far water costs almost nothing. Built once, in `_ready`.
2. **Following:** every frame the mesh moves to the active camera's X/Z, **snapped** to the
   coarsest ring's spacing so vertices don't slide over the waves (which would make them shimmer).
   Y stays at sea level.
3. **Waves in world space:** the shader displaces vertices by the *world* position, so moving the
   mesh never moves the waves. Wherever the ship goes, it sees the same endless sea.
4. **Horizon:** wave height fades out with distance from the camera (far rings can't show
   small waves anyway), and the colour fades into the sky colour near the far plane using
   `sky_match.gdshaderinc` (as the sky canopy does), so the edge is never visible.
5. **Collision:** one `StaticBody3D` with a `WorldBoundaryShape3D` (a true infinite plane in
   Jolt) on layer 1 (Environment), so the ship's floor ray, the Zurds' ground checks and objects
   all treat the sea as ground. No following needed.

## The waves ("medium")

`assets/shaders/ocean.gdshader`, a sum of **Gerstner waves** (crests sharpen, troughs flatten,
which is what makes a swell read as water and not a sine sheet):
- 4 swell waves from roughly one direction (spread ±30°), wavelengths 15–60 m, together about
  **2 m crest to trough**, steepness kept low so no loops form;
- normals worked out from the same waves, plus two scrolling noise normal layers for small chop
  (reusing `noise.gdshaderinc` or the pool's ripple texture);
- **colour:** deep blue-teal in the troughs, lighter and slightly see-through-looking at crests
  (subsurface-style tint from wave height and sun angle), Fresnel so looking across the water
  shows more sky reflection than looking down;
- **foam:** soft white on the sharpest crests only, from the Gerstner steepness;
- the sky reflection comes from the environment (roughness ~0.05); no `PlanarReflection`
  (it would cost ~5 ms all the time, since the ocean is always on screen).

Every number is a uniform with a hint range on `assets/materials/scenery/ocean.tres`, so the
waves can be tuned in the Inspector. Wave height, length, speed and direction are grouped as
one "swell" set plus a scale for the whole thing.

## Files

| File | Change |
|---|---|
| `scenes/scenery/ocean.tscn` / `ocean.gd` (new) | `Ocean` root (`@tool`, builds the ring mesh, follows the camera, holds `sea_level` exports), `Surface` mesh, `Floor` `StaticBody3D` + `WorldBoundaryShape3D` on layer 1 |
| `assets/shaders/ocean.gdshader` (new) | Gerstner waves, chop, colour, foam, horizon fade |
| `assets/materials/scenery/ocean.tres` (new) | the tuned material |
| `scenes/world/zurd_world04.tscn` (new) | `base_world.tscn` + `ocean.tscn`; ship starts well above the waves |
| `scenes/ui/menus/main_menu.tscn` | a menu entry for the ocean world (image: reuse an existing one until there's a screenshot) |
| `scenes/world/environment.tscn` | **no change** (shared by every world); if the ocean needs fog or a different sky, world04 overrides it locally |
| `tests/unit/test_ocean.gd` (new) | the checks below |
| `CLAUDE.md` | layout table / World section: the ocean world and how the sea follows the camera |

## Steps

1. Shader + material on a plain `PlaneMesh` in a scratch scene, tune "medium" by eye.
2. `Ocean` script: ring mesh, camera follow with snapping, horizon fade, collision plane.
3. `zurd_world04.tscn` and the menu entry; fly around: no seams, no shimmer, no visible edge.
4. Graphics hook (see question 7) and a GPU-time check against today's worlds.
5. Tests, CLAUDE.md, run the suite.

## Tests (rules, not tuning)

- The mesh follows a camera moved far away (e.g. 50 km), and its position is snapped to the
  grid spacing.
- The mesh reaches at least the given far distance.
- The collision floor is a `WorldBoundaryShape3D` on layer 1 at `sea_level`.
- If question 3 is "yes": `Ocean.get_wave_height(x, z, time)` (the GDScript copy of the waves)
  matches a known value, and a body resting on the sea at a crest sits higher than at a trough.

## Risks

- **Shimmer / swimming** if the snapping is wrong; checked by flying slowly over the water.
- **Cost:** the near grid is ~160k vertices. Vertex work is cheap next to the sky canopy, but it
  will be measured with the F3 counter on the dev machine.
- **Waves vs collision:** with a flat collision plane, an object resting on the sea sits at one
  height while the waves move through it (it will look partly sunk at crests). See question 3.
- **Jolt and `WorldBoundaryShape3D`:** supported, but checked early in step 2.

## Open questions

### Scale and look
1. **How big is "medium"?** My default: about 2 m crest to trough, 15–60 m between crests, a
   calm, steady swell. For comparison the ship's ground clearance is 4 m. Bigger (5–8 m, more
   dramatic) or smaller?
2. **Style:** fairly realistic water (deep blue-teal, foam on crests), or stylised to match the
   purple outlines and checkerboards of world02 (e.g. flat-shaded facets, a fixed palette)?

### Gameplay
3. **Should things ride the waves?** (a) Waves are visual only; the floor is flat at sea level
   (my default for this step, cheapest). (b) Objects and Zurds near the surface bob on the waves
   (needs a GDScript copy of the wave maths, kept in sync with the shader). (c) The ship's floor
   follows the waves too.
4. **Where's the floor?** A flat plane at mean sea level means crests rise ~1 m through anything
   resting on it. Put it at crest height instead (nothing ever looks sunk, but things hover
   above troughs)?
5. **Ship start height:** world02/03 start at 332 m. Lower (say 30 m) so the waves are close and
   readable at start?
6. **Anything besides water?** Pure ocean only, or also islands/landmarks, Sentinel landmarks
   (`zurd_landmarks`; with none, Sentinels have nowhere to go), and a `grazing_center` for the
   Grazer packs?

### Performance and placement
7. **Graphics settings:** should the presets reach the ocean (e.g. Low: a smaller near grid and
   no chop layer), as they do the sky canopy, or leave it fixed for now?
8. **Name and menu:** `zurd_world04` ("Ocean") as a main-menu entry, or a sandbox scene
   (`sandbox/test_ocean.tscn`) until it's proven?
9. **Reuse later?** Should `ocean.tscn` be built so it can be dropped into other worlds (e.g.
   replacing world01's flat water plane), or only for this world?

## Answers (round 1, 2026-11-26)

1. Medium = about 2 m crest to trough, 15–60 m between crests. **Settled.**
2. Fairly realistic. **Settled.**
3. Asked for more detail on riding the waves; explained below, follow-up questions 10–12.
4. Realistic = the floor at **mean sea level**, which is the middle between crest and trough
   (Gerstner troughs are a little flatter than crests, so mean level sits a touch above the exact
   midpoint; the difference is a few centimetres at this wave size). **Settled: floor at mean sea
   level.**
5. Ship starts at **30 m**. **Settled.**
6. Only water for now; landmarks may come later. With no `zurd_landmarks`, Sentinels have
   nowhere to go: see question 13.
7. Yes: the Graphics presets reach the ocean (Low: smaller near grid, no chop layer; Medium and
   High: full). Done the same way as the sky canopy (`SceneTree.node_added`, original values kept
   as meta). **Settled.**
8. New main-menu world `zurd_world04`. **Settled.**
9. Reusable if it costs nothing extra. `ocean.tscn` is self-contained (mesh, material, collision
   plane, `sea_level`), so it can be dropped into any world; nothing about it is tied to world04.
   Existing worlds are **not** changed in this plan (world01's flat water plane stays). **Settled.**

### How riding the waves works (question 3)

The waves are drawn by the GPU. Physics runs on the CPU and can't read what the GPU drew, so
anything that should ride the waves needs the **same wave maths in GDScript**:
`Ocean.get_wave_height(x, z)`. To keep the two in sync, the wave settings live on the `Ocean`
script only and it hands them to the shader as uniforms, along with its own clock (the shader
doesn't use `TIME`), so there is one source of truth.

What that costs:
- **Per lookup:** 4 waves × a few `sin`/`cos`. Gerstner waves also slide the water sideways, so
  finding the height under a point takes 2–3 refining steps: roughly 15–30 µs in GDScript.
- **Who looks up:** only bodies within a few metres of sea level (one cheap height check first).
  Launched objects are gravity-free, so they only reach the sea if launched at it; most frames
  that's a handful. Even 100 objects lying on the sea would be about 2–3 ms per physics frame,
  which is the worst case and worth a budget (question 12).
- **Building it:** the GDScript copy plus the clock hand-over is the main complexity, a few dozen
  lines. The gameplay on top of it is the bigger part.

What each option means in play:
- **(a) Visual only** (no lookups, zero cost): the flat floor at mean sea level stops things.
  Something resting on the sea has the swell pass through it: half-sunk at crests, hovering over
  troughs. With 2 m waves seen from 30 m up this is hard to notice.
- **(b) Objects float:** an object below the wave surface gets pushed up to it and gently follows
  it up and down (a buoyancy force, with damping so it doesn't bounce). Zurds keep 8 m above the
  ground, so ±1 m waves barely matter to them; they'd just use the wave height as their ground.
- **(c) Ship follows the waves too:** when the ship flies at its lowest (4 m above the sea), its
  floor rises and falls with the swell, so the view bobs gently. Only up and down: the projected
  view still never pitches or rolls. On a wall-sized projection, constant bobbing may be
  unpleasant, so this would want a strength setting.

**Recommendation:** (a) for this plan, but with the wave settings kept on the `Ocean` script and
handed to the shader (one source of truth, almost no extra work). That leaves (b)/(c) a small,
separate step later if objects on the sea look wrong in play.

## Follow-up questions

10. Riding the waves: (a) visual only now, (b) objects float, or (c) objects and the ship? I
    recommend (a) now with the settings ready for (b) later.
11. If (b): should a floating object also drift with the swell (pushed slowly along the wave
    direction), or just bob in place?
12. If (b): a cap on how many objects float at once (e.g. the 50 nearest the camera; the rest
    stay on the flat floor)?
13. Sentinels with no landmarks: leave them with no home for now (they'd idle at their spawn),
    set `sentinel_count` to 0 in world04, or place a few invisible `Marker3D` landmarks on the
    sea as stand-ins?
14. Grazer packs roam a disc around `grazing_center` (`grazing_radius`). Keep the defaults
    (centred on the world origin, where the ship starts), or tune them for open sea?

## Answers (round 2, 2026-11-26)

- 3 / 10. **(a) Visual only.** The floor is the flat `WorldBoundaryShape3D` at mean sea level; no
  wave lookups in GDScript. The wave settings still live on the `Ocean` script and are handed to
  the shader with its own clock, so (b)/(c) can be added later. The test list drops the
  `get_wave_height` checks; instead it checks the material's wave uniforms match the script's.
- 11, 12. Dropped (only needed for (b)).
- 14. Grazer packs keep the `ZurdDirector` defaults. **Settled.**
- 13. **(a)** `sentinel_count` = 0 in world04 (the `ZurdDirector` inside `GameSystems`, marked *Editable Children* in `zurd_world04.tscn`). Revisit when landmarks are added. **Settled.**

No open questions left.

## As built (2026-11-26)

Differences from the plan above:
- **The floor follows the camera too.** Jolt's `WorldBoundaryShape3D` is finite (Project Settings
  `physics/jolt_physics_3d/limits/world_boundary_shape_size`, 2 km by default), so the floor
  plane moves under the camera every frame instead of being "a true infinite plane". Bodies more
  than about 1 km from the camera have no floor under them; nothing there falls (launched objects
  are gravity-free and Zurds fly), so this was left as is. The project setting is unchanged.
- **The grid is stretched in the shader.** The surface is a plain `PlaneMesh` (2 × 2, built by the
  engine, so no build cost); `ocean.gdshader` spaces its vertices evenly in the middle and ever
  further apart out to `reach` (11 km). The grid's corners pull in onto that circle, and the last
  stretch bends up to just below eye level so the sea meets the horizon from any height.
- **Surface and floor are made in code** (internal children), so they're never saved with a scene.
- **Graphics:** a new *Ocean* setting (Simple / Full): Low is Simple (grid spacing doubled, fewer
  cells beyond the middle, no chop); Medium and High are Full. A saved config from before has no
  Ocean value and so gets the default preset's (Full); a computer saved on Low shows Custom until
  Low is picked again.
- **Foam** shows only where the four waves nearly line up (`foam_start` 0.8 of the sharpest
  crest), at 60% white; the first try (0.55) put white streaks everywhere.
- **Tests:** `tests/unit/test_ocean.gd` (follows the camera snapped, floor, grid reach, wave
  numbers handed to the shader, the Graphics setting) and a world04 check in
  `tests/scene/test_world_layout.gd`. `check_near` now also takes `Vector4`.

**Measured cost** (dev machine, Radeon integrated graphics, 1900 × 1060, no frame limit; the
timings are noisy, ±2 ms): the Full sea costs about 5–9 ms per frame, mostly per pixel (it covers
half the screen); chop is about 2 ms of that, sun shadows on the water 2–3 ms, grid density 1–2
ms. On Low (67% resolution, Simple) the sea costs about 3 ms.
