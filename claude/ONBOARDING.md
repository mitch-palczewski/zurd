# Onboarding: the zurd tech stack

Welcome to **zurd**. This guide gets a new contributor — even one who has never touched
Godot — from zero to running the game and understanding how it's put together. For the
game's story, commit-message rules, and collision-layer tables, read [../README.md](../README.md)
first; this document covers the *tech stack* and *how to work in it*.

---

## What's new (pulled 2026-11-29)

47 commits landed on `main` between 2026-11-01 and 2026-11-20 (`eef8d9e..1e891dc`, all by
Mitch). If you last pulled before November, these are the changes that matter:

- **New way of working with Claude** (see [../CLAUDE.md](../CLAUDE.md), *Workflow*): no
  major code change without a reviewed plan in `claude/plans/YYYY-MM-DD-<topic>-plan.md`;
  start each build from a clean `git status`; run the tests before committing code. Design
  docs moved to `claude/design/` (living specs, cited by section in code comments); finished
  plans move to `claude/plans/archive/`.
- **Automated tests** (`tests/`, 21 test files): one headless command runs them all in about
  half a minute. See [First run](#first-run-step-by-step) step 8.
- **Ship controls rebuilt** ("fish in water" flight): W/S forward/back, A/D turn, Shift/Ctrl
  rise/sink. The old pitch/yaw/boost actions are gone. A **launch station** (J/K/L) lets you
  pick an object on a cockpit pedestal before launching it.
- **Controllers per device:** the new `Controllers` autoload gives each gamepad or arcade kit
  its own profile; the new **Controller setup** screen learns the arcade kit's layout.
- **Object catalog** (`data/object_catalog.tres`): the list of launchable objects, with
  groups. A new launchable model needs an entry (*Sync with rigid scenes*).
- **GLB importer is now the project default** (`[importer_defaults]` in `project.godot`).
  The folder under `assets/models/` decides what gets generated: `objects/` → a rigid scene
  with an exact convex-hull collider, `scenery/` → a static scene, anything else (e.g.
  `characters/`) → meshes and materials only. Models outside `assets/models/` are left alone.
- **Zurds overhauled, now at iteration 2.1:** three roles (Shadow, Grazer, Sentinel), each Zurd
  with its own anger and temperament, Grazer packs, feeding, growth, swats that depend on
  boldness, and a cloud chase. A `ZurdDirector` spawns the cast. See the Zurds section below.
- **Sculptures combine and become clouds:** matching objects combine into one bigger object
  instead of fusing; a finished sculpture turns into a cloud that rises into a slow gyre in
  the sky (`CloudSky`).
- **Worlds restructured:** `base_world.tscn` is split into `Environment`, `GameSystems`,
  `Input` and `Actors`. The toroidal (wrapping) world was removed. Worlds are now
  `zurd_world01` (main: procedural terrain), `zurd_world02` (in progress: scenery, a reflecting
  pool, mega trees and a sky canopy) and `zurd_world03` (a copy of world02's layout with a half
  pipe and a bigger grove).
- **Performance settings:** the new `Graphics` autoload and a *Performance* panel in the main
  menu (presets Low/Medium/High, resolution, shadows, reflections, sky canopy, AA, frame
  limit). F3 shows a frame-rate counter.
- **Lidar calibration** got a sensor check, touch-and-hold targets and a wall choice (all C#).
  Touches still don't reach gameplay.
- **Smaller changes:** the main menu has images and a Controllers section; the window now
  opens at 1900×1060; physics layers have names in Project Settings; `.editorconfig` now sets
  tabs; `sandbox/test_wall_rig.tscn` mocks up the three projected walls.

---

## What you're building

A multiplayer immersive game where guests steer a trans-dimensional trophy room through a
vast expanse of space. Players deploy objects from the room's cache of curiosities to build
islands of matter and defend them from an infestation of roving *Zurd* skulls that gobble up
objects — and, if the ship is poorly defended, the ship itself. You defend by swatting the
Zurds like flies.

---

## The tech stack, explained

### Godot Engine 4.7 — .NET edition
Godot is an open-source game engine. It is both the **editor** (where you build scenes and
write scripts) and the **runtime** (pressing Play runs the game inside the editor). This
project runs on **Godot 4.7.2-stable** (the `project.godot` `config/features` tag is `4.7`).
Use the **.NET / Mono** download, *not* the standard build.

**Why the .NET build?** Most code is GDScript, but the project now also has **C#** (see
below), so the .NET/Mono editor is required — and you must **build** the C# project before
running (the `[dotnet] project/assembly_name="zurd"` setting names that assembly).

### GDScript — gameplay
The language for all **gameplay** code. It's Python-like, tab-indented, and tightly
integrated with the engine. Files end in `.gd`. This codebase uses **typed** variables and
return types (e.g. `func spawn() -> Node3D:`) and `class_name` declarations — follow that
style.

### C# — lidar hardware only
C# (`.cs`) is used **only** for the **lidar** touch-input system (`scripts/lidar/`,
`scenes/tools/lidar_setup/`), because the RPLIDAR driver is a .NET library
(`RpLidar.NET`, vendored and patched under `thirdparty/`). This is the installation's
physical input: a lidar scans a wall/floor and turns touches into pointer + swat events.
C# files are PascalCase (a Godot node's class must be `partial` and match its file name,
e.g. `LidarSetup.cs` → `class LidarSetup`) and live in `namespace Zurd.Lidar`. If you're
only doing gameplay work, you can ignore this subsystem — but you still need the .NET SDK
so the project compiles.

### Scenes, scripts, and resources
- **Scene (`.tscn`)** — a tree of nodes; the fundamental building block. Scenes can be
  nested (instanced) inside other scenes.
- **Script (`.gd` or `.cs`)** — attached to a node to give it behaviour.
- **Resource (`.tres`, `.gdshader`, `.glb`, `.res`, …)** — reusable data assets (materials,
  shaders, 3D models, shared meshes).
- **`.import` / `.uid` files** (including `.cs.uid`) — engine bookkeeping generated on
  import/build. Don't hand-edit them.
- **`zurd.sln` / `zurd.csproj`** — the C# solution/project Godot generates and MSBuild
  builds. The one NuGet dependency is `System.IO.Ports` (serial, for the lidar).

### Autoloads (singletons)
Scripts registered as **autoloads** are global — accessible from anywhere by name without
instancing a scene. This project registers three (in `project.godot`):

| Name | Script | Responsibility |
|---|---|---|
| `EventBus` | `scripts/autoload/event_bus.gd` | Central signal bus. Signals: `spawn_requested(Node3D)`, `object_eaten(actor, obj, mass)`, lidar/input `swat_requested(uv)` and `pointer_moved(uv)`, and the sculpture-mass events `object_hit`, `object_fused`, `masses_merged`, `objects_broken_off`, `cloud_progress_changed`, `cloud_formed`. |
| `SceneChanger` | `scripts/autoload/scene_changer.gd` | Synchronous and threaded/async scene loading + transitions. A failed async load fires `load_failed`, so the loading screen closes and the menu works again. |
| `ObjectTracker` | `scripts/autoload/object_tracker.gd` | Tracks every Zurd target — loose launched `RigidBody3D`s **and** fused `MassPiece`s — and auto-cleans freed ones. API: `register_object`/`unregister_object`, `is_trackable`, `get_random_object`, `get_closest_object`, and an `object_registered` signal. |
| `Controllers` | `scripts/autoload/controllers.gd` | Gives each connected controller a `ControllerProfile` (Standard gamepad, Arcade kit, or Off) and binds its buttons and axes to that controller only. Remembers choices and learned layouts in `user://controller_config.json`. API: `get_devices`, `set_profile`, `save_learned_profile`, `reset_profile`, and a `devices_changed` signal. |
| `Graphics` | `scripts/autoload/graphics.gd` | Performance settings: a preset (Low, Medium, High) and settings (3D resolution, shadows, reflections, sky canopy, anti-aliasing, frame limit), chosen in the main menu's *Performance* panel and saved in `user://graphics_config.json`. Applies them to the screen and to every light, reflection and sky canopy as it loads. F3 (`toggle_fps`) shows a frame-rate counter. API: `set_preset`, `set_setting`, `get_setting`, `get_preset`, `set_show_fps`, and a `settings_changed` signal. |

### Forward+ renderer & Jolt physics
**Forward+** is the high-end desktop rendering backend (vs. Mobile / Compatibility), chosen
for richer lighting. The 3D physics engine is **Jolt Physics**
(`project.godot` → `[physics] 3d/physics_engine="Jolt Physics"`), switched in to reduce
objects snagging on collider edges.

---

## Dependencies to run on localhost

Assets and scripts are committed directly to the repo. The only package pulled on demand is
the `System.IO.Ports` NuGet dependency, which Godot restores automatically the first time it
builds the C# project (needs internet once). You need to install these applications:

| Dependency | Why you need it | Notes |
|---|---|---|
| **Godot Engine 4.7.2-stable — .NET/Mono build** | The editor *is* the runtime; "running on localhost" = pressing Play in the editor | Match the project's version (4.7.2-stable). Download the **.NET (mono)** variant. |
| **.NET 10 SDK** | **Required** — the C# lidar code won't compile without it (and Godot can't build the project assembly) | The mono editor wants the .NET runtime **10.0.12** (bundled with SDK `10.0.x`). Install with `winget install Microsoft.DotNet.SDK.10 --source winget`, then restart the editor and any terminals so they pick up the PATH. Without it the GDScript game still runs, but the lidar scripts fail to build |
| **VS Code** (or another IDE) | Editing scripts + git/GitHub integration | Optional extensions (see README): *godot-tools*, *Godot Files*, *C# Tools for Godot* |
| **Git** + a **GitHub account with access** to the repo | Clone, commit, push | See [Committing your work](#committing-your-work) |
| *(hardware, optional)* **RPLIDAR unit** | Only to run the physical touch input; the game plays fine with mouse/keyboard | Configure it via the **Lidar Setup** scene (see below) |

---

## First run, step by step

1. **Clone** the repo:
   ```
   git clone https://github.com/mitch-palczewski/zurd.git
   cd zurd
   ```
2. **Open in Godot**: launch the Godot 4.7.2 **.NET (mono)** editor → *Import* → select this
   project folder → *Import & Edit*.
3. **Let Godot reimport assets** on first open (it builds `.godot/`, which is gitignored).
4. **Build the C# project**: click **Build** (the hammer icon, top-right of the editor). Do
   this on first open and again any time you pull C# changes — otherwise the lidar code is
   stale/missing. First build restores the `System.IO.Ports` NuGet package (needs internet).
5. **Press F5** (Play). You'll boot → main menu → press *Start* → the world loads. The menu
   also has a **Lidar Setup** entry (only needed for the physical install).
6. **Controls:** **W/S** forward/back, **A/D** turn, **Shift/Ctrl** rise/sink, **Space**
   launches a random object. **Left-click** swats a Zurd (a timid one flees after one swat; a
   bolder one is stunned by each swat until it has taken 2–4, then it's driven away for a
   while). A gamepad works too (left stick or d-pad; Y/A or the triggers to
   rise/sink; B to launch). The launch station is **J/L** (or LB/RB) to show and choose an
   object, which appears on a pedestal in the cockpit, and **K** (or X) to launch it; with no
   object shown, K launches a random one from the right side. Input actions:
   `ship_forward/reverse`, `ship_turn_left/right`, `ship_rise/sink`, `ship_launch`,
   `launch_station_fire/prev/next`. The main menu's controls label is read from the live
   input map, so it always shows the current keys.
7. **Controllers:** each connected controller gets a *profile*, its own layout, so a gamepad
   and the arcade kit can be plugged in together (Ship-Controls Design Doc §6.3). The main
   menu's **Controllers** section lists them with a profile each: *Standard gamepad* (the
   8BitDo layout above), *Arcade kit*, or *Off*. The arcade kit's layout is learned once per
   computer: **Controller setup…** → *Learn* → press any button on the encoder, then each
   control when asked → *Save*. The same screen lights up pressed controls, to test a layout.
   Choices are saved in `user://controller_config.json`. Don't add controller bindings in
   Project Settings: they would match every controller, so the game drops them at startup.
8. **Run the tests** before committing code changes (see [../tests/README.md](../tests/README.md)).
   One headless command, safe while the editor is open, checks the sculpture masses, flight,
   launching, the object catalog, controllers and loading in about half a minute:
   ```
   <Godot console exe> --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd
   ```
   It ends with `RESULT: PASS` (exit code 0) or lists what failed. The console exe sits next to
   the editor exe in the Godot download. The tests never touch your `user://` settings.

---

## Architecture tour

- **Entry flow:** `scenes/ui/loading_screen/boot.tscn` (the main scene) runs `boot.gd`,
  which calls `SceneChanger.change_scene(...)` to go to the **main menu**
  (`scenes/ui/menus/main_menu.tscn`). The menu's *Start* button calls
  `SceneChanger.change_scene_async(...)` to load the **world**.
- **World:** `scenes/world/base_world.tscn` is the template every world builds on. It has
  four parts: `Environment` (sky and light), `GameSystems` (the sculpture `MassManager` and its
  effects), `Input` (mouse swats; the lidar later) and `Actors`, with a container each for the
  `Ship`, `Zurds`, loose `Objects`, sculpture `Masses` and swat `Projectiles`. Its script
  (`base_world.gd`, `class_name BaseWorld`) listens for `EventBus.spawn_requested` and puts each
  spawned node in its container. The main playable world, `zurd_world01.tscn`, is `base_world.tscn`
  plus the procedural terrain; `zurd_world02.tscn` is the next iteration in progress, built from
  scenery scenes (`scenes/scenery/`) grouped into areas (`scenes/world/areas/`). The world doesn't wrap: the toroidal world
  was removed in November 2026, and teleportation may come later for a small part of the map.
- **Player ship** (`scenes/characters/player/`, designed in
  `claude/design/Ship-Controls Design Doc.md`): `PlayerShip` (`class_name PlayerShip`, a
  `CharacterBody3D`) sets up `PlayerFlightController` on ready. The controller flies the ship
  "like a fish in water" from the `ship_*` inputs: thrust, turn, rise and sink, each eased in
  so a digital arcade stick feels smooth. With no input the ship coasts to a hover with a
  gentle drift and a cockpit bob. It only ever turns around global Y, so the projected view
  never pitches or rolls, and it stays between a ground clearance and a ceiling. It emits
  `impact_occurred` on collision. `LaunchObjectComponent` (the `LaunchMuzzle` node) is the one
  shared launcher: `launch_object(scene, side_offset)` spawns that scene (or a random one from
  its object catalog) straight ahead, from the middle or moved sideways to a station's own
  side, gravity-free with linear-damp "braking" so it coasts to a stop, adds random
  scale/spin/spread and half the ship's velocity, briefly excludes the player from collision
  until the object clears, then emits `EventBus.spawn_requested` and registers it with
  `ObjectTracker`. The **object catalog** (`data/object_catalog.tres`, an `ObjectCatalog`
  resource from `scripts/objects/`) lists every launchable object: its scene and one group
  (Animals, Figures, …; labels only for now). Random launches pick evenly from it, and every
  launched object carries its group as meta `catalog_group`, which it keeps while fused into a
  mass and after breaking off. Launch buttons live under `Stations`: each
  `LaunchStation` has its own cooldown and side offset. The launch station also keeps a
  selected object (designed in `claude/design/Launch-Station Design Doc.md`): the first
  select press shows it on its `LaunchPreview` (a pedestal in the cockpit with a turning,
  mesh-only copy of the object), later presses step, and its launch button fires it until
  the preview hides 5 s after the last press. Then it's back to random objects
  (`launch_selection_changed`, null on hide). Each `StationActivity` reports a station going
  active or empty (`station_activity_changed`).
- **Zurds** (`scenes/characters/enemy/`, designed in `claude/design/Zurd Core Design Doc.md`
  §12; iteration 2.1): they push players to build sculptures instead of scattering objects.
  Every Zurd has a **role**, a `ZurdRole` resource in `data/zurd_roles/`: **Shadows** follow the
  ship and swoop back when they fall out of view, **Grazers** roam in packs over a grazing area,
  heading for loose objects, and **Sentinels** watch landmarks and sculptures. Each Zurd also
  rolls a **temperament** from its role (temper, patience, greed, boldness, curiosity, pace,
  starting size) and keeps its **own anger** (`ZurdAnger`): it rises when the Zurd sees mess past
  a limit, sees the ship launch, sees its watched sculpture grow too big, or is swatted or
  rammed, and it falls over time and as the Zurd eats. Past a threshold the Zurd turns
  **Hostile** (red tint) and hunts what it can see, by role; calm, it is **Passive** and decides
  per object whether to eat (its *appetite* grows with greed and anger). Swats depend on
  boldness: a timid Zurd flees after one, a bolder one takes 2–4 (more as it grows), each
  stunning it. A launched object that hits a Zurd is caught and eaten, which calms it. Zurds
  **grow** with every part they eat and slow down as they get bigger. When a cloud forms, the
  Zurds that see it **chase** it, bounce off and give up. The **`ZurdDirector`** (in
  `GameSystems`) spawns the cast when the world starts, runs the Grazer packs, keeps one Zurd
  per target, and sends Sentinels to sculptures that have settled. `Zurd` (`class_name Zurd`, a
  `CharacterBody3D`) delegates to components: `ZurdSightComponent` (what it sees and goes after),
  `ZurdMovementComponent` (wander, hunt, hold while eating, stun, retreat, keeping clear of the
  ground, other Zurds and the ship) and `ZurdMouthComponent` (eats what stays in its mouth). This
  component pattern is the intended style for new actors. Placeholder role tints, health and
  anger bars, and a testing HUD (the Zurds nearest the ship, their roles, states and anger) are
  there for playtests.
- **GLB post-importer** (`scripts/import/glb_post_importer.gd`): a `@tool`
  `EditorScenePostImport` script, set as the project's default for scene imports, so a new
  model needs no setup. It only handles models under `assets/models/`, and the folder you drop
  a `.glb` into decides which scene it gets under `scenes/objects/` (see
  `assets/models/README.md`):
  - `objects/` → `rigid/<name>_rigid.tscn` — `RigidBody3D`, collision layer 3 (Objects), mask
    1–4. Uses a single **convex-hull collider**: the exact hull around the whole mesh, so
    objects collide close to their shape (holes and hollows are filled in). The hull's node
    sits at the model's middle at scale 1; the launcher and the sculpture masses depend on
    that (the object's size is read from that scale, and growth break-off measures the hull
    by its bounding box).
  - `scenery/` → `static/<name>_static.tscn` — `StaticBody3D`, collision layer 1
    (Environment). Uses **convex-hull colliders** (one `CollisionConvex` per mesh) so
    structures collide at mesh detail.
  - any other folder, such as `characters/` → no scene, only the mesh and material files.

  Every model's meshes are extracted to shared `.res` files under `assets/meshes/`, and its
  vertex-color materials to `assets/materials/objects/`, so all its scenes reference the same
  resources and look the same. Don't hand-edit the generated files; re-import the source
  `.glb` instead. Changing the importer doesn't reimport existing models on its own: select
  them in the FileSystem dock and press *Reimport* in the Import dock. A new launchable object
  also needs a catalog entry: open `data/object_catalog.tres` and press **Sync with rigid
  scenes**, then pick its group.
- **Sculpture masses** (`scenes/sculpture/`; spec in `claude/design/`, plan in `claude/plans/archive/`): the core
  build-up mechanic. `MassManager` (a node in `game_systems.tscn` that holds all the tunables)
  watches every body in `ObjectTracker`, counts hits, and handles **fusing, merging, eating,
  and breaking off**. Physics contact callbacks only *queue* requests — the queue is drained
  in the manager's `_physics_process`, because collision shapes can't change inside a physics
  callback. Each clump is one `SculptureMass` (`RigidBody3D`); a fused object becomes a
  `MassPiece` holding its visuals while its `CollisionShape3D`s move onto the mass. Fused
  objects stay solid (`assets/shaders/sculpture_mass.gdshader`, opaque, only part of the way
  toward white as the mass grows); at the threshold the mass jumps to the cloud look
  (`sculpture_cloud.gdshader`) in a white flash while every object puffs up. Then `CloudSky`
  lifts it into a slow gyre high above the play area, growing it, with puffs on its objects and
  wisps around it (Cloud-Formation Design Doc §4). `SculptureFx` wires placeholder effects to
  the EventBus signals. Try it in `sandbox/test_sculpture_mass.tscn`.
- **Lidar input** (`scripts/lidar/` + `scenes/tools/lidar_setup/`, all C#): drives the
  physical installation. `LidarDevice` wraps the vendored `RpLidar.NET` serial driver; the
  `touch/` code baselines the empty scene and detects touches; `calibration/` maps lidar
  space to the projected image (homography) and saves per-unit settings to
  `user://lidar_config.json`. The **Lidar Setup** scene (run via F6 or the main menu) connects
  a unit, shows its sweep, tunes touch detection, and runs the calibration wizard. Touches
  don't reach gameplay yet: the bridge that will turn them into `EventBus.pointer_moved` /
  `swat_requested` (`LidarManager`, step 4 of the lidar plan) comes once a lidar is set up
  against a screen or projection. Until then the mouse is the only swat input.
- **Terrain:** `scenes/world/terrain.gd` (`class_name Terrain`, a `@tool` `MeshInstance3D`)
  builds the landscape (continents, ridged mountains, hills, river valleys) from
  `FastNoiseLite` in `_ready`, with a trimesh collider on layer 1. The mesh isn't saved in
  the scene. Its material is `assets/materials/terrain.tres`. The older `TileableTerrain`
  prototype is in `sandbox/world/`.
- **`sandbox/`:** a scratch area for playtesting (`test_sculpture_mass`, `TestLidarTouch`,
  `test_wall_rig` (a mock-up of the three projected walls), and old terrain and map prototypes
  in `world/`). Not part of the shipped game: the export
  presets exclude it, and the main menu hides entries whose scene isn't in the build.
- **`tests/`:** the automated tests ([../tests/README.md](../tests/README.md)). `unit/` tests
  run without the game world; `scene/` tests load `zurd_world01.tscn`, without Zurds unless a test asks for them. Each
  test extends `tests/test_case.gd` by path. The export presets exclude this folder too.

---

## Known gaps / gotchas

New contributors hit these — they are known and not yet fixed:

1. **Lidar touches don't reach gameplay yet** (see Lidar input above). Use the mouse to swat.
2. **Zurds are at iteration 2.1.** Roles, anger, packs, growth and the cloud chase work, but
   there are still two states, no killing, placeholder looks and no sounds. Their numbers are
   starting points to tune at playtests (the role resources and the director's Inspector).
   Objectives, which would ramp up the difficulty, don't exist yet.
3. **Nothing despawns.** Long sessions pile up loose objects and clouds; there's no object
   budget (the Zurds eating the mess should keep loose objects in check). The world never resets
   between groups, by design.
4. **The tests skip a few areas on purpose:** visuals, the lidar C# code and the GLB importer
   (see the tests README for the manual importer check).

Style: every `.gd` and `.gdshader` file is indented with **tabs** (the GDScript style guide;
`.editorconfig` sets it), and file and folder names are snake_case except C# files.

---

## Committing your work

Commit standards live in [../README.md](../README.md): use `tag(scope): description` with
tags `feat | fix | docs | asset | tool | refactor`.

### Authenticate git (recommended: GitHub CLI)
The repo is pushed over HTTPS. The simplest one-time setup uses the **GitHub CLI** (`gh`),
which configures git credentials for you:

```
gh auth login          # GitHub.com → HTTPS → login with a web browser (or paste a token)
gh auth status         # confirm you're logged in
git push --dry-run origin main   # proves auth + write access without pushing anything
```

To push you need **write access** to `mitch-palczewski/zurd`. Check your role:

```
gh repo view mitch-palczewski/zurd --json viewerPermission
```

Expect `WRITE`, `MAINTAIN`, or `ADMIN`. If it returns `READ`, ask the repo owner (Mitch) to
add you as a collaborator — credentials alone can't grant permission your account lacks.

### Alternative: Personal Access Token (PAT)
If you prefer not to use `gh`: create a **fine-grained PAT** on github.com scoped to the
`zurd` repo with **Contents: Read and write**, then use it as the *password* on your first
`git push`. Git Credential Manager (already the configured helper on Windows) caches it for
future pushes.
