# Tests

Automated checks of the game's rules: sculpture masses, the ship's flight, launching, the object
catalog, controllers, graphics settings, loading and the project's files. They run headless in about 3½ minutes.
Run them before committing code changes; a failure means a rule changed, on purpose or not.

## Running

From the project folder, with the Godot 4.7.2 .NET **console** executable (it sits next to the
editor exe in the Godot download; it isn't on PATH):

```bash
"<Godot>/Godot_v4.7.2-stable_mono_win64_console.exe" --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd > "$TEMP/zurd_tests.txt" 2>&1; echo "exit $?"
```

- It runs in game mode, so it's safe while the editor is open.
- `--fixed-fps 60` runs game time as fast as the computer can, so a minute of play takes a few
  seconds.
- The run prints `PASS` or `FAIL` for each test, the failed checks with what was expected, and a
  summary ending in `RESULT: PASS` or `RESULT: FAIL`. The exit code is 0 when everything passed, 1
  otherwise.
- To run some tests only, add their path after `--`: `-- unit` (a folder), `-- test_object_parts`
  (a file), or several.
- Godot's own warnings and errors appear in the output too. Some tests trigger them on purpose,
  for example a scene that fails to load. Those tests declare the errors they expect, so an error
  only fails a test when it wasn't expected.
- A run stops itself after 10 minutes.

## Your files are safe

The tests never read or write `user://` files. Before anything loads, the runner points the
Controllers and Graphics autoloads at temporary files in the OS temp folder, and deletes that
folder afterwards. To make sure, the runner fingerprints `user://controller_config.json`,
`user://graphics_config.json`, `user://lidar_config.json` and `data/object_catalog.tres` before and
after the run. If one changed, the run fails, and the
file as it was before is kept in the OS temp folder under `zurd_tests_backup/`.

## What's covered

| Folder | Runs | Covers |
| --- | --- | --- |
| `unit/` | without the game world | object parts and sizes, break-off geometry, the object catalog (and that every rigid scene is in it and keeps the collider contract), the object tracker, controller profiles and the Controllers autoload, the graphics settings (presets, Custom, saving and loading, defaults, what reaches the screen, the F3 counter), scene loading, the main menu (with its Performance panel, Difficulty dropdown and Lighting dropdown), the lighting choice (Overcast by default, World default first, saved per computer, unknown choices refused, every preset complete, the sun's height keeping its compass direction), the difficulty levels (Normal neutral, Easy to Hard in order, the Threat's cap and gain; blends part-way between two levels and the numbers at an intensity), the Progression table (cloud sizes, levels, the Zurd intensity between them), the reflecting pool's mirror camera and outline edges, solid scenery (colliders, shared shapes, water left non-solid), the cloud sky (rise, gyre, spacing, tumble, puffs, wisps, ridges), the ocean (follows the camera snapped to its grid, the floor under it, the grid reaching the horizon, the waves handed to the shader, the Graphics Ocean setting), Zurd anger (feeding calms it), roles, temperament and the packs' spread, the Threat Level, launch stamina, the objective cards (each kind's rule, a combined object counting as its parts, the 80% share, recipes shrinking early and growing by bigger counts, the deck dealing every tier, a card growing with the easy count, a new deal never like the card it replaces), the shapes sculptures build (the shape files; the seven shapes; objects shared out over the strokes, laid end to end in lanes, outlines centred on each edge short of the corners, bold strokes as bars of lanes across and front to back that grow with the objects, centred, along their strokes with their tilt, off their spots by their offset, kept in place when already there), the fashion show's numbers (a model's volume from its triangles, an open mesh counting as its box; the carousel's one scale, even spacing in order, neighbours never touching), and that every scene and resource loads |
| `scene/` | in `zurd_world01.tscn` | sculpture masses (fuse, combine, merge, growth break-off, bites, break-off, detaching, the join flash, clouds and their rise into the sky, the cloud payoff), the ship's flight (strafing, the bank, the idle float), launching (clearance from the ship, no sticking at first) and the launch station (the pedestal, stepping, the lock, stamina), the ship HUD, the F9 and F10 cheats, the objective cards (a sculpture becoming a cloud only by meeting a card, which pays; a loose combined object counting as a sculpture; one sculpture meeting two cards paying both; every card reset when one is met, each unlike its old card, but not twice when a second cloud's cards were already swept away; a new card already met making its cloud; the cards growing with the easy count; the round counting the points; rings only while a ring card is up; the third ring hit making the cloud in the card's shape; hits kept when the ring card changes; the board without a round; tests seeing only the easy card unless they ask), sculpture targets and shapes (a target on a sculpture, in front of the sculpture toward the camera at its own size and its own spot in a disc over it, rocking but never past its sway, targets coming after every hit, what counts as a hit, joining at once, each hit's step part of the way, tilts kept, no combining while gliding, no break-off in a shape, a missed ring fusing where it lands and moving only on the next hit, a hit that makes a cloud letting the step finish first, misses (only fresh launches joining without the ring; streaks hiding the target for joins, then ending it), the target going below the minimum, merges, clouds, switched off), the world's layout (its parts, where spawned things go, the worlds built on it, the ocean world), and the Zurds (the starting cast and its packs, roles' homes, packs roaming to food and keeping apart, the neighbour pack, calm patrols, Shadows swooping back into view, their own heights, feeding and grazing, each Zurd's own anger and Hostility, hunting by role, one Zurd per target, the bubbles around Zurds and the ship, keeping clear of the terrain, calming down, swats by boldness, ramming, objects thrown to a Zurd, growth, colours, the Threat Level and Pursuit Zurds, ship attacks, stealing and grudges, the cloud chase (who chases, keeping up with the rising cloud, Zurds it sweeps up as it passes, the rest before chasing it again, the snap and tumble, letting go of the ship) and the calm after it (growing with the cloud's size), the difficulty: Normal changing nothing, Peaceful never Hostile, Easy and Hard turning them down and up), the round (Progression's sizes and each cloud stepping the Zurds up at once, part-way between levels, every Zurd taking the step; fixed choices; the clock ending it), the round's end (each cloud's stats as it forms: parts, launches, Zurd bites, its kind, its size as built, its volume growing with size cubed, the objective cards it met and their points; the fashion show over the paused game with the world hidden, every cloud at one scale, posing as built, bursting and staying a cloud, the finale with the round's points and back, stepping, leaving when nobody touches anything, the sky's clouds untouched, an empty show), the lighting (the base world's sky made in code, each world's own lighting with AgX and fog, the sky canopy taking the sky's colours and following a change, the cockpit's own light and layer, the reflection leaving the cockpit out, the fashion show on AgX; lighting presets: a preset lighting the world as it starts with the sun's compass direction kept and the cockpit light scaled, World default leaving the world's own, the sky canopy taking a preset's sky, SSAO going with the shadows), the cockpit's parts on its layer, the forecast board (three cards on the left wing with their names, recipes and percentages, level when the cockpit leans, a met card flashing and every card dropping away together, rising with new cards), and graphics settings reaching the world (the sun's shadows and their reach on Low, the pool's reflection, the sky canopy's shells, nodes added later, High giving each node its own values back) |

Not covered, on purpose:

- **Visuals and effects** (shaders, SculptureFx, the preview's animation).
- **The lidar C# code.** It needs the .NET build. It was tested with scratch C# harnesses.
- **The GLB importer.** It only runs in the editor. To check it by hand:
  1. Copy the project to a scratch folder. The copy shares the project's name, and so its
     `user://` folder: first add `config/use_custom_user_dir=true` and
     `config/custom_user_dir_name="zurd_test_copy"` under `[application]` in the copy's
     `project.godot`.
  2. Put test models in each `assets/models/` folder of the copy.
  3. Run `<Godot> --headless --path <copy> --import`.
  4. Inspect the scenes, meshes and materials it made.

## Adding a test

A test file is `tests/unit/test_<topic>.gd` or `tests/scene/test_<topic>.gd`, and starts with:

```gdscript
extends "res://tests/test_case.gd"
```

It extends the base class by path, so a new file runs without the editor registering a class.
Every method named `test_...` is a test, run in order. A test can `await`. Optional hooks:
`before_all`, `after_all`, `before_each`, `after_each`. A test fails when:

- a check fails;
- it logs an error it didn't allow;
- it makes no checks;
- it doesn't finish (stuck for 2 minutes of game time and 20 real seconds).

`test_case.gd` has the tools:

- **Checks:** `check(condition, what)`, `check_equal(actual, expected, what)`,
  `check_near(actual, expected, tolerance, what)`. `what` says the rule in plain words; it's what a
  failure prints.
- **Waiting:** `wait_frames`, `wait_physics`, `wait_seconds` (game time), and
  `wait_until(condition, seconds)`, which also allows that long in real time, for loading on other
  threads. `wait_until_freed(obj, seconds)` waits for an object to be freed (a condition that held
  the object itself would log an error once it's gone).
- **Signals:** `watch(signal)` records each emission's arguments; `listen(signal, callable)`
  connects for the rest of the test.
- **Input:** `tap(action)` presses an action for one frame; `hold` and `release` keep it down.
- **The world:** `load_world(with_terrain, with_zurds)` loads the game world for the test (without
  Zurds unless `with_zurds`), and frees it after. `get_zurd_director` finds the director. `get_ship`, `get_mass_manager`, `spawn_object` and `spawn_beside` place
  objects the way the launcher does.
- **Errors and files:** `allow_error(text)` for code that should report an error, `was_logged(text)`,
  and `temp_path(name)` for files a test writes.

Rules that keep the tests cheap to keep:

- **Test rules, not tuning.** Read expected values from the nodes' exports (`max_forward_speed`,
  `hits_to_fuse`), so changing a number in the Inspector never breaks a test. A test may set an
  export to make a case quick (a low cloud threshold); the world is reloaded for every test.
- **Drive the game through its own entry points:** input actions, EventBus signals, the bodies'
  contact signals, public methods.
- **No exact frame timings.** Use tolerances, and wait until something happens.
- **A flaky test gets fixed or deleted**, never rerun until it passes.
- When a change alters a tested rule on purpose, update the test in the same change.
