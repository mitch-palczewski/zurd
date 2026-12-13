# Lighting Presets Plan

**Date:** 2026-12-13
**Status:** Approved 2026-12-13 (answers below)
**Design:** `claude/design/Lighting Design Doc.md` (a new section will be added when this is built)

## Goal

A *Lighting* dropdown on the main menu, next to the round choices above the world buttons, that
picks the lighting for whichever world is started next. Four looks to start, each a mood inspired
by a reference rather than a copy of it:

| Preset (working name) | Inspired by | The idea |
|---|---|---|
| **Overcast** | Tarkovsky's *Stalker* | Soft light from a grey-green overcast sky, tops lit and undersides in shade, muted colour, mist in the distance. The trial on world01 that you liked (2026-12-13). |
| **Arcade** | 1980s arcade rail shooters (Space Harrier) | Bright, saturated, crisp: a deep blue sky to a bright horizon, a hard white sun high up, sharp shadows, no haze. |
| **Toy box** | Katamari Damacy | Bright and even, pastel sky, flat near-white ambient, faint soft shadows. The "Katamari at 150" trial. |
| **Gloom** | Dark Souls | Dim, cold and grey: a dark slate sky, a low pale sun, deep shadows, heavy-ish fog, contact shading. |

The objects must keep their colour and shape in every preset, and stay crisp at launch range (they stop about 120 m out).

Out of scope, for later:
- The distant clouds you like in Space Harrier.
- Material changes to the objects (rim light, banded shading: option 1 from the 2026-12-13 discussion).
- World geometry or terrain colours (a checker floor, for example).

## How it works

- **A preset** is a `LightingPreset` resource (`scripts/lighting/lighting_preset.gd`, plain data). It holds:
  - a display name;
  - an `Environment` (sky, ambient, tonemapper, fog, SSAO), kept in its own file `assets/lighting/<preset>.tres` so it can be tuned in the editor like the worlds' files;
  - the sun: colour, energy, height above the horizon in degrees, shadow opacity and blur, and whether it casts shadows.
  
  The presets live in `data/lighting/` (`overcast.tres`, `arcade.tres`, `toy_box.tres`, `gloom.tres`).
- **The choice** is made in the main menu and saved per computer, like the other menu choices (question 4). Each world keeps its own lighting as a choice too, *World default* (question 2).
- **Applying it:** a small script on `environment.tscn`'s root (`scenes/world/world_lighting.gd`) runs when a world starts, in the game only:
  - it sets the `WorldEnvironment`'s environment to the preset's;
  - it sets the sun's colour, energy, shadows and height;
  - it keeps the world's compass direction for the sun, so each world's sun still rises over the same side.
  
  The sky canopy already copies its colours from the world sky. The script runs before the canopy is built, so the canopy picks up the preset's sky without changes (to be checked by a test). With *World default* it does nothing, and the editor always shows the world's own lighting.
- **Lighting Shots** gets a `--lighting=<preset>` option and writes the preset into `settings.txt`, so each preset can be shot in every world and compared.

## Starting values

These are starting points from today's trials, to tune on the projector. Brightness means the average of the horizon shot, out of 255.

**Overcast**
- Sky: zenith (0.56, 0.6, 0.58), horizon (0.74, 0.76, 0.7), ground (0.24, 0.26, 0.21), no sun disc.
- Ambient from the sky, 0.9. Linear tonemapper.
- Fog 0.0004 in the horizon colour, no aerial perspective. SSAO on.
- Sun (1, 0.97, 0.9), energy 0.35, 60° up, shadow opacity 0.5, blur 3.
- Brightness about 145.

**Arcade**
- Sky: zenith (0.05, 0.22, 0.85), horizon (0.65, 0.88, 1.0), no sun disc.
- Flat ambient (0.85, 0.9, 1.0) at 0.45. Linear tonemapper.
- Almost no fog. SSAO off.
- Sun white, energy 0.8, 70° up, shadow opacity 1, blur 0 (hard).
- Brightness about 150, with no object pixels blown out.

**Toy box**
- Sky: zenith (0.4, 0.68, 1.0), horizon (0.82, 0.93, 1.0), energy 0.8, no sun disc.
- Flat ambient (0.9, 0.93, 1.0) at 0.48. Linear tonemapper.
- Fog 0.00025 in the horizon colour. SSAO off.
- Sun (1, 1, 0.97), energy 0.6, 60° up, shadow opacity 0.45, blur 2.
- Brightness about 152.

**Gloom**
- Sky: zenith (0.12, 0.13, 0.15), horizon (0.36, 0.37, 0.38), ground (0.08, 0.08, 0.08).
- Ambient from the sky, 0.6. AgX tonemapper (contrast about 1.4), so highlights roll off softly in the dark.
- Fog 0.0006 in a cold grey (about 7% at launch range). SSAO on.
- Sun (0.85, 0.88, 0.95), energy 0.5, 25° up, shadow opacity 0.85.
- Brightness about 95–110, to check on the projector (question 7).

## Files to touch

- **New:**
  - `scripts/lighting/lighting_preset.gd`
  - `data/lighting/*.tres` (4 presets)
  - `assets/lighting/{overcast,arcade,toy_box,gloom}.tres`
  - `scenes/world/world_lighting.gd`
  - the lighting autoload, if that's the answer to question 4
- **Changed:**
  - `scenes/world/environment.tscn` (the script on its root)
  - `scenes/ui/menus/main_menu.gd` (the dropdown)
  - `scripts/autoload/graphics.gd` (SSAO off on Low, if question 5 says so)
  - `scenes/tools/lighting_shots/lighting_shots.gd` (`--lighting`)
  - `project.godot` (only for a new autoload)
- **Put back:** `assets/lighting/world01.tres` and the sun override in `scenes/world/zurd_world01.tscn` return to the last commit, since the Overcast trial moves into its preset (question 10).
- **Tests:**
  - **unit:** the choice saves and loads, and a bad saved value falls back to the default with a warning; every preset loads with an environment and a sun.
  - **scene:** starting world01 with a preset gives the `WorldEnvironment` the preset's environment and the sun its colour, energy, shadows and height, with the world's compass direction kept; *World default* changes nothing; world02's sky canopy takes the preset's sky colours.
  - `test_lighting.gd`: the "each world uses AgX" rule stays for the worlds' own files, and presets get their own rules (sky ambient or a flat colour, fog on, objects not blown out is a tuning check and stays out).
- **Docs:** a Lighting Design Doc section on presets; CLAUDE.md (Lighting bullet, the main menu, the new folder or autoload); `tests/README.md`.

## Steps

1. The preset resource, the four presets and their environments.
2. Choosing and saving: the autoload, or an addition to an existing one, plus unit tests.
3. Applying it in the world (`world_lighting.gd`), plus scene tests.
4. The menu dropdown.
5. Lighting Shots `--lighting`, then shots of every preset in all three worlds for you to judge.
6. Tuning from your feedback, docs, and the full test run.

## Risks

- **The sky canopy's colours:** if the canopy were built before the preset is applied, it would keep the world's colours. A test covers this, and the canopy already follows the sky material's `changed` signal as a fallback.
- **SSAO** costs frame time on integrated graphics (not measured yet). Overcast and Gloom use it. Measure with F3; question 5 covers the Low preset.
- **Gloom on the projector:** dark scenes lose detail on projectors more than on monitors.
- **The editor drops default values** when it re-saves a `.tres`, as with exposure 1.0 today. Code must not count on a line being present.
- **Ocean world:** the sea has its own colours. Presets change its light and sky, not its water colour, so some presets may suit it less.

## Verification

- The full test suite passes.
- Lighting Shots of each preset in world01, world02 and the ocean, with brightness and blown-out pixels measured on the objects.
- An F3 frame-time check with SSAO on.
- You judge each look on the projector.

## Answers (2026-12-13)

1. Mood names: Overcast, Arcade, Toy box, Gloom.
2. *World default* stays, listed first.
3. The default on a new computer is **Overcast**.
4. A new `Lighting` autoload with `user://lighting_config.json`.
5. The Low graphics preset turns SSAO off.
6. The sun's height comes from the preset; each world keeps its compass direction.
7. Gloom is dim but readable (brightness about 100).
8. Arcade as described: bright, saturated, hard shadows.
9. The cockpit light is dimmer in Gloom only.
10. world01 goes back to its committed lighting.
11. The fashion show keeps its own stage lighting.
12. The testing-HUD removal was committed (42e4b57) before building started.

## Questions (as asked)

**Names and choices**
1. In the menu, use mood names (Overcast, Arcade, Toy box, Gloom) rather than the games' names? I recommend mood names, since a shipped menu shouldn't carry other games' titles. Other names are welcome.
2. Keep *World default* (each world's own tuned lighting) as a choice? I recommend yes, listed first.
3. Which choice is the default on a new computer: Overcast (the one you like), or *World default*?

**How it's saved and run**
4. Where should the choice live? I recommend a small new `Lighting` autoload with its own `user://lighting_config.json`, like `Graphics` and `Difficulty`. The other way is adding it to `Difficulty`'s settings (`game_config.json`), which are about rounds.
5. Should the Low graphics preset turn SSAO off, like it cuts shadows? I recommend yes.
6. Should the sun's height come from the preset (Overcast and Toy box 60°, Arcade 70°, Gloom 25°), keeping each world's compass direction? I recommend yes.

**Looks**
7. Gloom: dim but readable (brightness about 100), or properly dark? A projector makes dark scenes muddier.
8. Arcade: is bright, saturated, hard-shadowed what you like about Space Harrier's lighting, apart from the clouds for later? Anything else, such as strong colour in the shadows?
9. Should the cockpit's own light change with the preset (dimmer in Gloom, for example), or stay neutral in all of them? I recommend dimmer in Gloom only.

**Housekeeping**
10. Put world01's trial back to the committed lighting once Overcast holds those values? I recommend yes.
11. The fashion show keeps its own stage lighting whatever the preset? I recommend yes.
12. The working tree has uncommitted changes from the testing-HUD removal (CLAUDE.md, the director, the round keeper, tests). Should those be committed or set aside before I start? I won't touch them either way.
