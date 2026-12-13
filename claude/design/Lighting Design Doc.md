# Lighting Design Doc

Zurd game · Godot 4.7 (Forward+) · **Built 2026-12-13** (build plan:
`claude/plans/archive/2026-12-12-lighting-pass-plan.md`). The numbers are first tries, tuned on a
monitor; they are judged and retuned on the projector (§11). **Lighting presets** chosen on the
main menu were added 2026-12-13 (§12; plan `claude/plans/2026-12-13-lighting-presets-plan.md`).

## 1. Purpose

How the worlds are lit: the sky, the sun, the ambient light, the tonemapper, shadows, fog and
the cockpit. Lighting has to make the players' sculptures and clouds the most striking thing on
the walls, read well on projectors, and fit the frame budget of an integrated GPU.

## 2. Where It Stood Before (2026-12-12)

Every world took its lighting from `scenes/world/environment.tscn`, instanced by
`base_world.tscn`:

- **Sky:** `assets/_misc/citrus_orchard_road.hdr`, a photo of an orchard road, as a
  `PanoramaSkyMaterial` (energy 0.4; background energy 0.25).
- **Sun:** one `DirectionalLight3D` at the default energy (1.0), about 45° up, shadows on, the
  default shadow distance (100 m) and 4 splits.
- **Ambient:** energy 3.92. Most of the scene is lit by this flat light, so forms read weakly.
- **Tonemapper:** the default, Linear: anything brighter than 1.0 clips to flat white.
- No fog, glow, SSAO or GI.
- The cockpit interior is lit by the same sun, so it changes as the ship turns.

## 3. The Sky: Cloudless, Bright, Daytime Blue

**Decided:**

- **No clouds of its own.** The players make the clouds (Cloud-Formation Design Doc), so theirs
  are the only ones, and nothing competes with them.
- **Real daytime blue, fixed** (no time of day for now): a gradient from a paler horizon to a
  deeper, more saturated blue overhead. The clouds circle at 1000–1550 m, so players mostly see
  them against the upper sky, which must be deep enough for the white clouds to stand out.
- **A sun disc, and the sun light shines from it.** The sky shader draws the disc in the
  direction of the world's `DirectionalLight3D` (Godot hands sky shaders the light's direction),
  so turning the light moves the disc with it: they can't disagree.
- **The same blue in every world to start:** `zurd_world01`, `zurd_world02` and `zurd_world04`
  are all converted to it; they can drift apart later (§9.1).
- **Below the horizon:** the horizon colour carries on down, a little darker
  and greyer toward straight down. Never black: projectors show black as a dull grey (§8), and a
  dark band reads as a hole. The fog takes the same horizon colour (§7), so the world's far edge
  melts into the sky instead of ending at a line.
- **Made in code, not a photo:** a custom sky shader. The function that gives the sky's colour
  in a direction goes in a shared include, so the sky canopy (`sky_canopy.gdshader`, which takes
  its colour from the sky behind it) uses the same function and always matches.
  `sky_match.gdshaderinc` reads the panorama today and assumes energy 0.4 and no rotation; it is
  replaced by that shared function. Whether the canopy shows the sun disc too: it doesn't
  (the canopy patches rarely cover the sun; §10 q2 answered "just the sun disc").
  **As built:** `sky.gdshader` and `sky_gradient.gdshaderinc` (a pure function, colours passed
  in). The canopy takes the colours as instance uniforms, which `SkyCanopy` copies from the
  world's sky material onto its shells (and again when that material changes), so the shared
  `sky_canopy.tres` is never touched. Colours: zenith (0.08, 0.28, 0.85), horizon
  (0.6, 0.77, 0.96), below the horizon (0.48, 0.57, 0.68); the disc 1.2° across with a soft halo.
- **The sky lights the scene too.** Ambient light and reflections (the ocean, shiny surfaces)
  come from the sky, so the blue sky gives a cool fill on shaded sides.
- **Cost:** a sky shader that doesn't use `TIME` is drawn into the ambient and reflection maps
  only when it changes, so it costs about the same as today's panorama.
- **The orchard HDR is kept** in `assets/_misc/`, unused by the sky.

## 4. Tonemapping and Exposure

### 4.1 What a tonemapper does

The renderer works out light in high dynamic range: a white surface in full sun, with the
ambient and a highlight on top, can come out at 2 or 3 times "white". A screen or projector
shows only 0 to 1. The tonemapper turns the first into the second.

- **Linear (today):** values above 1 are cut off. Bright areas go flat white and lose their
  shape. Each colour channel clips on its own, so a bright colour changes hue on the way up:
  orange goes yellow, then white.
- **Filmic / ACES:** an S-curve like film. Highlights are pressed down gradually, so a bright
  cloud keeps its shading. Mid-tones get a little darker with more contrast. ACES is punchier
  and shifts colours more than Filmic.
- **AgX** (in Godot since 4.4): also film-like, but it handles very bright, saturated colours
  best. They fade toward white the way real film does instead of turning into a different
  colour. It looks more neutral and needs more exposure than Filmic.

### 4.2 Decided: AgX

AgX first, because this game is full of exactly what it handles best: bright white clouds, the
cloud burst, saturated colour signals (red Hostile Zurds, yellow and cyan targets) and the
super-saturated cloud payoff. **Filmic is the fallback** if AgX looks too grey or flat on the
projector; AgX's own contrast setting is tried before giving up on it. The final call is made
later, on the projector.

**As built:** AgX at exposure 1.15 and `tonemap_agx_contrast` 1.4 (the default 1.25 left the
blue looking grey). The fashion show's stage moved from Filmic to AgX too, at exposure 1.8 and the
default contrast, which keeps it about as bright as before (measured from captures) while its
clouds keep their shading instead of going flat white.

### 4.3 Exposure

`tonemap_exposure` multiplies the whole image before the curve: it is the master brightness
knob. AgX makes the picture darker at the same light levels, so:

1. Set the sun and ambient for the **balance** between lit and shaded sides (§5).
2. Then raise the exposure for the overall **brightness**, rather than turning every light up.

### 4.4 What it changes in this game

- **Clouds:** the lit side keeps its shading instead of clipping. The main reason to switch.
- **Every colour in the 3D world shifts a little,** unshaded ones too: the target rings, the
  pool outline, the Zurds' colour overlays, the cloud ridges, the cockpit's gauges. **Decided:
  accept the shift**; nothing is retuned to get back the old look.
- **Not affected:** the 2D HUD and menus (not tonemapped), and the cloud payoff's pulse
  (`SculptureFx` uses the environment's adjustments, which apply after the tonemapper).
- **The sky canopy still matches the sky**, because both go through the same tonemapper.
- **Cost:** none to speak of: a tonemapper always runs; only the curve changes.

### 4.5 Glow

**Decided 2026-12-13: no glow.** The plan was the target rings only, with a high threshold.
Building it showed that it can't work with AgX: a ring has to be brighter than a sunlit cloud to
pass the threshold, and at that brightness AgX fades its yellow (or cyan) to pale cream (probe
renders, 2026-12-13). The rings' unshaded materials also ignore emission. The other choices were
a fake halo sprite per ring, or real glow at a lower threshold that would make clouds and the sun
glow too; the team chose neither. So there is no glow, and no *Glow* setting.

## 5. Sun and Ambient Balance

**Decided: the sun plus the sky's ambient, no fill light for now.**

- Lower the ambient from 3.92 to about 1–1.5, and raise the sun until objects have a clear lit
  side and shaded side. **As built:** ambient 1 from the sky, the sun at energy 2 in
  (1, 0.96, 0.9).
- A slightly warm sun against the sky's cool ambient: contrast in colour, not only in
  brightness, which reads better on projectors.
- **A fill light later, if needed:** a second sun without shadows, from roughly opposite the
  main one. What it would give: shaded sides with a direction (one face lighter than the next,
  so a shape still reads in shade, where ambient alone looks flat), the brightness and colour of
  shade set apart from the sky's, and a rim of light on silhouettes against the sky. It costs
  very little (no shadows). Add it if the screenshots (§9.2) show shade that looks flat or too
  dark.

## 6. Shadow Range

The ship flies at up to about 50 m/s and the camera sees 12 km, but the sun's shadows end at the
default 100 m, so they appear only just ahead of the ship.

- Set `directional_shadow_max_distance` to about 300 m (to tune), keeping 4 splits, and tune
  the split offsets so the near split stays sharp for the cockpit-to-sculpture range.
- **Decided: Low also shortens it** (to about 150 m, to tune), alongside its 2 splits. Fewer
  objects are drawn into the shadow map, and the smaller area keeps Low's 2048 px map sharper.
  The saving is small (shadows measured at 2 ms or less), but it's free. `Graphics` keeps each
  light's own value in `_graphics_original`, like the shadow settings it already handles, so
  High gives it back.
- The clouds at 1000 m and above get no shadows on the ground; that's fine.

## 7. Distance Fog with Aerial Perspective

Plain depth fog (not volumetric fog, which is too expensive) so far scenery fades into the sky
colour. It gives depth over the 11 km ocean and the grove, and costs almost nothing.

- `fog_aerial_perspective` high, so far things take on the colour of the sky behind them;
  `fog_sky_affect` part-way, so the horizon blends.
- The fog's colour is the sky's horizon colour (§3).
- **Decided: far clouds fade a little.** **As built** without height fog: an even, thin
  exponential fog (density 0.0001, aerial perspective 0.8, sky affect 0.5) is enough. It takes
  about a quarter off a cloud 3 km away and leaves near ones crisp. Height fog stays an option
  for ground haze.
- The canopy matched the sky under the fog in the screenshots, so it keeps its fog.
- **The grove:** the fog applies to the mega trees and everything else
  normally, kept separate from the trees' own fade into the sky (`sky_fade.gdshader`). The two
  do different jobs (the trees' fade is by height on the trunk, the fog by distance from the
  camera) and simply add up. The one thing to watch is the sky canopy: it already takes the
  sky's colour, so fog on top may tint it twice; if it stops matching the sky in the
  screenshots, its shader opts out of fog (`fog_disabled`).

## 8. The Cockpit Lit on Its Own

The dashboard is always on screen. Lit by the world's sun, it swings between sun and shadow
whenever the ship turns.

- `ShipInterior` (built in code) puts its parts on **render layer 19, named *Cockpit*** (decided).
  **As built:** every visual under the cockpit's `Interior`, the object pedestal and the objects
  it shows included (caught as they're added), and in the game only, so no saved scene stores
  the layer.
- The world's sun leaves that layer out (`light_cull_mask`).
- A cockpit light, child of the cockpit so it turns with the ship, lights only that layer: a
  directional light with no shadows, **neutral white** (decided; not tinted per world, for now).
  **As built:** `CockpitLight` under `Cockpit/Interior`, energy 1.5, shining down and forward
  at 55°, set to *light only*, so the sky shader's sun disc keeps following the world's sun (the
  sky draws its disc from the first directional light that lights the sky).
- The cockpit's parts don't cast shadows.
- The ambient light from the sky still reaches it, so it still sits in each world's light.
- `PlanarReflection`'s mirror camera leaves out the same layer.

## 9. Each World Its Own Lighting; Comparing by Screenshots

### 9.1 Per-world lighting

`zurd_world01` (terrain), `zurd_world02` (grove and pool) and `zurd_world04` (ocean) each get
their own lighting:

- **`base_world.tscn` keeps its `Environment` node** (a sun and a `WorldEnvironment`) with the
  default lighting, so every world, the sandbox scenes and the tests (`test_world_layout` checks
  both nodes) still have light without doing anything.
- **Each world's lighting is one `Environment` resource saved as a `.tres`** under
  `assets/lighting/` (`default.tres`, `world01.tres`, `world02.tres`, `ocean.tres` for
  `zurd_world04`; identical to start). It holds the sky (its shader's colours), ambient,
  tonemapper, exposure and fog: nearly everything.
- **A world that wants its own** marks the base's `Environment` node *Editable Children* (as
  `sandbox/test_sculpture_mass.tscn` does for `GameSystems`), points the `WorldEnvironment` at
  its `.tres`, and turns or tints the sun. Those two overrides are all it stores.
- Shared settings that every world needs (the sun's cull mask leaving out the cockpit layer,
  the shadow distance) stay on the base's sun, so no world has to repeat them.
- `SculptureFx` already gives the world its own copy of whatever environment it has, so the
  payoff works in any world. The fashion show has its own stage and lights.

### 9.2 Screenshot comparisons

A small tool captures the same views in each world as PNGs, so every lighting change can be
compared before and after, side by side or as a pixel diff. **Decided: a committed tool**, in
`scenes/tools/lighting_shots/`, since the whole team will use it for every lighting change.

- **As built:** the *Lighting Shots* entry in the main menu, F6, or the command line
  (`<godot> --path . res://scenes/tools/lighting_shots/lighting_shots.tscn -- --quit
  --out=<folder> --worlds=zurd_world01,…`; it needs a window, not `--headless`). Eight views per
  world from the ship's start: horizon, ground, up, toward and away from the sun, the cockpit, a
  ring of the first eight catalog objects, and a cloud. Shots go to
  `user://lighting_shots/<date-time>/` with `settings.txt` (the Performance settings in use).
- To make shots repeat: no Zurds, no round, time-driven shader movement frozen, the ship still.
  The fixed views repeat pixel for pixel, except where `zurd_world01`'s seabed caustics move.
  The cloud is random catalog objects at a random spot in the sky, and the pedestal's object is
  random, so cloud and cockpit shots are compared side by side.
- The "before" shots (the orchard sky, 2026-12-12) are in `user://lighting_shots/2026-12-12_before/`
  on the dev machine.
- Every change is also checked on the dev machine's integrated GPU with the frame counter (F3),
  and on the projected walls (or `sandbox/test_wall_rig.tscn`).

## 10. Questions

### Answered (2026-12-12)

1. Sky colour: real daytime blue to start (§3).
2. Sun: just the sun disc, with the sun light shining from it (§3).
3. Time of day: fixed for now (§3).
4. Below the horizon: the horizon colour carrying on down (§3; q18).
5. Tonemapper: AgX first, Filmic the fallback (§4.2); judged on the projector later.
6. Fill light: ambient only for now; what a fill would give is in §5.
7. Glow: yes (§4.5; q17).
8. Colours: accept the tonemapper's shift (§4.4).
9. Low shortens the shadow distance too (§6).
10. Far clouds fade a little in the fog (§7).
11. Fog in the grove: applies normally (§7; q19).
12. The cockpit light is neutral for now (§8).
13. The cockpit's render layer is 19, *Cockpit* (§8).
14. How a world sets its lighting: a default in the base world, one `.tres` per world (§9.1; q20).
15. The screenshot tool is committed (§9.2).
16. The orchard HDR is kept (§3).

17. Glow: the target rings only; on in Medium and High, off in Low (§4.5). Changed
    2026-12-13: no glow at all (§4.5).
18. Below the horizon: yes, as §3.
19. Fog in the grove: yes, as §7.
20. Per-world lighting: yes, as §9.1.
21. The same blue in all three worlds to start, all three converted (§3).

Nothing is open.

## 11. Still to Do

- **Judge it on the projector** (§4.2): AgX or Filmic, the exposure, the blue, the sun and the
  fog, on the walls. Retune per world in `assets/lighting/` and on the sun.
- **Check the frame time** with F3 on the integrated GPU against the measured costs in
  `CLAUDE.md` (fog and AgX should be about free, the sky about the same as the panorama).
- A fill light (§5) if shade looks flat; per-world sun directions and colours once the worlds
  should differ.

## 12. Lighting Presets (2026-12-13)

### 12.1 Why

Tuning the midday look on 2026-12-13 kept ending in "washed out" or "not what I want". Trials on
`zurd_world01` showed the environment can give quite different moods, and that the objects (what
the game is about) read best with light from a clear direction and a muted world around them. The
favourite was an overcast, misty look inspired by Tarkovsky's *Stalker*. Rather than pick one, the
main menu offers a few, each a mood inspired by a reference, not a copy of it.

### 12.2 How it works

- **A preset** is a `LightingPreset` resource (`scripts/lighting/lighting_preset.gd`) in
  `data/lighting/`: a display name, an `Environment` in a file of its own under `assets/lighting/`
  (sky, ambient, tonemapper, fog, SSAO; tune it in the editor like the worlds' files), the sun's
  colour, energy, height above the horizon, shadows (on, opacity, blur), and a scale for the
  cockpit light.
- **The choice** is the `Lighting` autoload's: *World default* (each world's own lighting, §9.1)
  or a preset, **Overcast by default**, saved per computer in `user://lighting_config.json`. The
  main menu's *Lighting* dropdown sits right above the world buttons.
- **Applying it:** `WorldLighting`, the script on `environment.tscn`'s root, puts the preset on the
  world as that node enters the tree, before its children, in the game only. Anything that reads
  the lighting as it enters or gets ready sees the preset's: the Graphics settings, and the sky
  canopy's colours (§3). The sun keeps the world's compass direction and takes the preset's
  height. The editor always shows the world's own lighting.
- **SSAO** (contact shading, used by Overcast and Gloom) goes with the Graphics *Shadows*
  setting: on with High, off with Low or Off, so the Low preset doesn't pay for it.
- **Lighting Shots** takes `--lighting=<id>` (`world_default` or a preset id) without changing
  the saved choice, and writes the lighting into `settings.txt`.

### 12.3 The presets (starting values, monitor-tuned)

| Preset | Inspired by | Sky | Ambient | Tonemapper | Fog | Sun | Shadows |
|---|---|---|---|---|---|---|---|
| **Overcast** | *Stalker* | grey-green overcast, pale horizon, dark ground | from the sky, 0.9 | Linear | 0.0004, misty | warm-neutral 0.35, 60° | soft, 50%; SSAO |
| **Arcade** | 1980s arcade rail shooters | deep teal-green to a bright lime horizon | flat purple, 0.5 (purple shade) | Linear | 0.00008, lime | warm-white 0.9, 70° | hard, full |
| **Toy box** | Katamari Damacy | pastel blue, near-white horizon | flat near-white, 0.48 | Linear | 0.00025, pastel | white 0.6, 60° | soft, 45% |
| **Gloom** | Dark Souls | dark slate, grey horizon | from the sky, 0.8 | AgX (exposure 2, contrast 1.4) | 0.0006, cold grey | pale cold 0.7, 25° | 85%; SSAO; cockpit light 60% |

No preset shows a sun disc. Linear keeps the objects' colours exact, so the light is kept low
enough that lit objects don't blow out to white. Gloom is dim but readable (brightness about 100
of 255), since projectors muddy dark scenes.

### 12.4 Still to do

- Judge each preset on the projector, in all three worlds (the ocean's water keeps its own colours).
- Measure SSAO's frame time with F3.
- The distant clouds of Space Harrier, for the Arcade look (later).
- Object materials with more definition (rim light, banded shading), which no environment can give.
