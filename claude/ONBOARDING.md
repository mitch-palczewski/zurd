# Onboarding: the zurd tech stack

Welcome to **zurd**. This guide gets a new contributor — even one who has never touched
Godot — from zero to running the game and understanding how it's put together. For the
game's story, commit-message rules, and collision-layer tables, read [../README.md](../README.md)
first; this document covers the *tech stack* and *how to work in it*.

---

## What's new: the EK build (December 2026)

The `tinker/pursuit-zurds` branch, built up over playtests from 2026-11-22 to 2026-11-28 and
cleaned up on 2026-12-01 (`claude/plans/archive/2026-12-01-pre-merge-prune-plan.md`), is merged
into `main`. If you played before, this is what changed:

- **One launch button.** The launch station is the only launch: **Space** or **K** (X on the
  8BitDo). The pedestal in the cockpit always shows the object the next launch fires: by default it
  flicks through random objects; **J / L** (LB / RB) choose the one shown, then step through the
  objects; the choice runs out 5 s after the last press or launch. The old pilot launch is gone.
- **Launch stamina** replaces the launch cooldown: launches and swats fill a meter that drains on
  its own. Filling it locks launching for 5 s while the dashboard's rail pulses red.
- **New controls:** strafing (**Z / C**, the triggers), a swat straight ahead (**E**, A on the
  8BitDo), and a faster ship with snappier steering. See [Controls](#controls).
- **A ship HUD:** a compass, and yellow markers on sculptures holding objects you launched. The
  cockpit floor leans into turns, and the ship floats on its own after 20 s without input.
- **Threat Level and Pursuit Zurds:** provoking the Zurds raises a hidden Threat Level (0–5). It
  sends Pursuit Zurds, hostile reinforcements that arrive out of view, and makes every Hostile
  Zurd tougher: faster, stealing launches, latching onto or charging the ship, harder to drive
  off, and sometimes coming back with a grudge.
- **Cloud chase:** the Zurds near a new cloud chase it for 14–18 s each, snapping at it and bouncing off
  tumbling, while the whole world pulses super-saturated and the Threat eases for a calm that
  grows with the cloud's size (up to 30 s). It replaced the cloud blast on 2026-12-12.
- **The world cleans itself up:** calm Zurds graze any object left loose for 20 s, and a sculpture
  nobody has touched for 30 s slowly sheds objects.
- **A Zurd's colour shows what it's doing** (see Zurds below), in place of role tints and anger
  bars.
- **Removed:** Sentinels and their landmarks, the cloud chase, the anger bars, dodging and the EK
  Test world. The Zurd roles are now Shadow, Grazer and Pursuit.
- **If you set up controllers:** the arcade kit has to learn its launch button again (its old
  pilot-launch binding is dropped), and a Standard gamepad layout learned before 2026-11-28 needs
  *Reset to default* on the Controller Setup screen.
- **Dev cheat:** **F9** turns the sculpture nearest the ship into a cloud at once, for testing.

---

## What's new (pulled 2026-11-29)

Older than the EK build above: where the two differ (Sentinels, the cloud chase, the
pilot launch, the test time), the EK build section is current.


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
instancing a scene. This project registers six (in `project.godot`):

| Name | Script | Responsibility |
|---|---|---|
| `EventBus` | `scripts/autoload/event_bus.gd` | Central signal bus. Signals: `spawn_requested(Node3D)`, `object_eaten(actor, obj, mass)`, lidar/input `swat_requested(uv)` and `pointer_moved(uv)`, the sculpture-mass events `object_hit`, `object_fused`, `masses_merged`, `objects_broken_off`, `cloud_progress_changed`, `cloud_formed`, `launched_object_joined`, `object_joined`, `sculpture_target_hit`, the launch station's `launch_selection_changed`, and the Zurd events (`object_launched`, `zurd_state_changed`, `zurd_stunned`, `zurd_driven_off`, `threat_level_changed`, …). |
| `SceneChanger` | `scripts/autoload/scene_changer.gd` | Synchronous and threaded/async scene loading + transitions. A failed async load fires `load_failed`, so the loading screen closes and the menu works again. |
| `ObjectTracker` | `scripts/autoload/object_tracker.gd` | Tracks every Zurd target — loose launched `RigidBody3D`s **and** fused `MassPiece`s — and auto-cleans freed ones. API: `register_object`/`unregister_object`, `is_trackable`, `get_random_object`, `get_closest_object`, `get_loose_age` (how long a loose object has been loose), and an `object_registered` signal. |
| `Controllers` | `scripts/autoload/controllers.gd` | Gives each connected controller a `ControllerProfile` (Standard gamepad, Arcade kit, or Off) and binds its buttons and axes to that controller only. Remembers choices and learned layouts in `user://controller_config.json`. API: `get_devices`, `set_profile`, `save_learned_profile`, `reset_profile`, and a `devices_changed` signal. |
| `Graphics` | `scripts/autoload/graphics.gd` | Performance settings: a preset (Low, Medium, High) and settings (3D resolution, shadows, reflections, sky canopy, anti-aliasing, frame limit), chosen in the main menu's *Performance* panel and saved in `user://graphics_config.json`. Applies them to the screen and to every light, reflection and sky canopy as it loads. F3 (`toggle_fps`) shows a frame-rate counter. API: `set_preset`, `set_setting`, `get_setting`, `get_preset`, `set_show_fps`, and a `settings_changed` signal. |
| `Difficulty` | `scripts/autoload/difficulty.gd` | The next round's settings, chosen above the main menu's world buttons and saved per computer (`user://game_config.json`): the Zurds (Progression, the default, or a fixed Peaceful, Easy, Normal or Hard), the cloud size (Progression, the default, or fixed) and the round length (5, 10 or 15 min). Normal changes nothing; the others turn the Zurds' anger, Threat, numbers, speed and toughness down or up (`data/difficulty/`). The world's `RoundKeeper` reads them. API: `get_level`, `set_level`, `is_progression`, `get_cloud_size`, `set_cloud_size`, `get_round_minutes`, `set_round_minutes`, `get_settings`, and `level_changed` / `settings_changed` signals. |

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
5. **Press F5** (Play). You'll boot → main menu → pick **World 1: Simple Terrain** (the main world) →
   the world loads. A round is timed: make as many clouds as you can before the clock (at the top
   of the view) runs out. Above the world buttons, **Zurds** and **Cloud size** default to
   *Progression* (the first cloud takes 5 objects and each one after takes more, while the Zurds
   step up from Peaceful to Hard), or fix either for playtesting; **Round length** is 5, 10 or
   15 minutes. The choices are remembered on this computer. Under them, **Sculpture targets** turns the targets on sculptures on or off
   (on each time the game starts). The menu also has a **Lidar Setup** entry (only needed for the
   physical install).
6. **Controls:** **W/S** forward/back, **A/D** turn, **Z/C** strafe, **Shift/Ctrl** rise/sink,
   **Space** (or K) launches the object shown on the cockpit pedestal, **J/L** choose another,
   and **left-click** (at the cursor) or **E** (straight ahead) swats a Zurd. The full table, the
   gamepad layout and how to set up your own hardware are under [Controls](#controls). The main
   menu's controls label is read from the live input map, so it always shows the current keys.
7. **Controllers:** each connected controller gets a *profile*, its own layout, so a gamepad
   and the arcade kit can be plugged in together (Ship-Controls Design Doc §6.3). The main
   menu's **Controllers** section lists them with a profile each: *Standard gamepad* (the
   8BitDo layout above), *Arcade kit*, or *Off*. The arcade kit's layout is learned once per
   computer on the **Controller setup…** screen (steps under [Controls](#controls)). The same
   screen lights up pressed controls, to test a layout.
   Choices are saved in `user://controller_config.json`. Don't add controller bindings in
   Project Settings: they would match every controller, so the game drops them at startup.
8. **Run the tests** before committing code changes (see [../tests/README.md](../tests/README.md)).
   One headless command, safe while the editor is open, checks the sculpture masses, flight,
   launching, the Zurds, the object catalog, controllers and loading in about 3½ minutes:
   ```
   <Godot console exe> --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd
   ```
   It ends with `RESULT: PASS` (exit code 0) or lists what failed. The console exe sits next to
   the editor exe in the Godot download. The tests never touch your `user://` settings.

---

## Controls

The game reads **actions**, never keys or buttons directly. Each controller is bound through a
**profile**, per device, so two different controllers can be plugged in at once.

| Action | What it does | Keyboard / mouse | Standard gamepad (8BitDo) |
|---|---|---|---|
| `ship_forward` / `ship_reverse` | Fly forward / back | W / S | Left stick or d-pad up / down |
| `ship_turn_left` / `ship_turn_right` | Turn | A / D | Left stick or d-pad left / right |
| `ship_strafe_left` / `ship_strafe_right` | Slide sideways without turning | Z / C | Right trigger (RT) / left trigger (LT) |
| `ship_rise` / `ship_sink` | Rise / sink | Shift / Ctrl | Top face button (Y) / right face button (B) |
| `launch_station_fire` | Launch the object on the pedestal | Space or K | Left face button (X) |
| `launch_station_prev` / `launch_station_next` | Choose the object shown, then step down / up through the objects | J / L | Left / right bumper (LB / RB) |
| `ship_swat_ahead` | Swat straight ahead | E | Bottom face button (A) |
| `ship_swat` | Swat at the cursor | Left mouse button | (mouse only) |
| `toggle_fps` | Frame-rate counter | F3 | |
| `dev_form_cloud` | Dev cheat: the sculpture nearest the ship becomes a cloud | F9 | |
| `dev_target_hit` | Dev cheat: hits the target of the sculpture nearest the ship | F10 | |

Face buttons are named by position, because 8BitDo and Nintendo-style pads print different
letters on them. The Controller Setup screen shows Godot's numbers ("Button 3", "Axis 5 +").

- **The pedestal** in the cockpit always shows what the next launch fires. **Random** is the
  default: the pedestal flicks quickly through the objects, and a launch fires whichever is
  shown. The first press of a step button **chooses** the object shown (it stops flicking);
  further presses step down / up. Every launch then fires the chosen object, until 5 s pass with
  no step press and no launch: then it flicks through random objects again.
- **Launch stamina:** each launch fills a shared meter by 13 and each swat by 6, and it drains on
  its own (the STAMINA gauge on the dashboard shows it). A full meter locks launching for 5 s and pulses the dashboard's rail red; swats still work
  then, once every 0.75 s.
- **Ramming** a Zurd with the ship counts as a swat and costs nothing.
- **Strafing** is analog: a light trigger pull is slower. The stick flies the ship forward
  (*Stick drives*), and the ship never pitches or rolls.

**Setting up your own hardware:**

1. On the main menu, press **Controller setup…**.
2. Pick a profile: **Arcade kit** (empty, for custom hardware), or **Standard gamepad** if your
   pad matches the table above.
3. Press **Learn**, press any button on the controller to set it up, then press each control when
   asked: joystick forward, back, left, right; strafe left, right; up, down; swat; station
   previous, launch, next. A control you skip keeps its binding.
4. Press **Save**. Outside Learn, pressed controls light up on this screen, so you can test the
   layout. **Reset to default** restores the built-in layout.
5. Back on the main menu, the **Controllers** section sets each connected controller's profile,
   or Off.

Choices and learned layouts are saved **per computer** in `user://controller_config.json` (on
Windows under `%APPDATA%\Godot\app_userdata\zurd\`). They aren't in the repo and don't affect
anyone else. Keyboard keys are set in **Project Settings → Input Map** in the editor. Don't add
controller events there: the game drops them at startup with a warning, because controllers go
through profiles.

---

## Architecture tour

- **Entry flow:** `scenes/ui/loading_screen/boot.tscn` (the main scene) runs `boot.gd`,
  which calls `SceneChanger.change_scene(...)` to go to the **main menu**
  (`scenes/ui/menus/main_menu.tscn`). The menu's *Start* button calls
  `SceneChanger.change_scene_async(...)` to load the **world**.
- **World:** `scenes/world/base_world.tscn` is the template every world builds on. It has
  four parts: `Environment` (sky and light), `GameSystems` (the sculpture `MassManager` and its
  effects), `Input` (mouse and button swats; the lidar later) and `Actors`, with a container each for the
  `Ship`, `Zurds`, loose `Objects`, sculpture `Masses` and swat `Projectiles`. Its script
  (`base_world.gd`, `class_name BaseWorld`) listens for `EventBus.spawn_requested` and puts each
  spawned node in its container. The main playable world, `zurd_world01.tscn`, is `base_world.tscn`
  plus the procedural terrain; `zurd_world02.tscn` is the next iteration in progress, built from
  scenery scenes (`scenes/scenery/`) grouped into areas (`scenes/world/areas/`). The world doesn't wrap: the toroidal world
  was removed in November 2026, and teleportation may come later for a small part of the map.
- **Player ship** (`scenes/characters/player/`, designed in
  `claude/design/Ship-Controls Design Doc.md` and `claude/design/Launch-Station Design Doc.md`,
  each with a 2026-12-01 note on what changed since): `PlayerShip` (`class_name PlayerShip`, a
  `CharacterBody3D`) sets up `PlayerFlightController` on ready. The controller flies the ship
  "like a fish in water" from the `ship_*` inputs: thrust, turn, strafe, rise and sink, each eased
  in so a digital arcade stick feels smooth. With no input the ship coasts to a hover with a
  cockpit bob; left alone for 20 s it floats, slowly turning. It only ever turns around global Y,
  so the projected view never pitches or rolls (the cockpit floor leans into turns instead), and
  it stays between a ground clearance and a ceiling. It emits `impact_occurred` on collision.
  `LaunchObjectComponent` (the `LaunchMuzzle` node) is the one shared launcher:
  `launch_object(scene)` spawns that scene (or a random one from its object catalog) straight
  ahead from the middle of the ship, clear of the ship, gravity-free with linear-damp "braking" so
  it coasts to a stop, adds random scale/spin/spread and half the ship's velocity, then emits
  `EventBus.spawn_requested` and registers it with `ObjectTracker`. For its first 0.5 s it can't
  stick to anything, so a burst spreads out. The **object catalog** (`data/object_catalog.tres`, an
  `ObjectCatalog` resource from `scripts/objects/`) lists every launchable object: its scene and
  one group (Animals, Figures, …; labels only for now). Random launches pick evenly from it, and
  every launched object carries its group as meta `catalog_group`, which it keeps while fused into
  a mass and after breaking off. The ship's one launch button is the **launch station**
  (`Stations/StationLaunch`, a `LaunchStation`): its `LaunchPreview` pedestal always shows the next
  object (random or chosen; see [Controls](#controls)), and `launch_selection_changed`
  reports the choice. `LaunchStamina` is the meter launches and swats fill. Each
  `StationActivity` reports a station going active or empty (`station_activity_changed`).
  `ShipHud` draws the compass and the sculpture markers.
- **Zurds** (`scenes/characters/enemy/`, designed in `claude/design/Zurd Core Design Doc.md`
  §12): they push players to build sculptures instead of scattering objects. Every Zurd has a
  **role**, a `ZurdRole` resource in `data/zurd_roles/`: **Shadows** keep a spot around the ship
  in view and swoop back when they fall out of it, **Grazers** roam in packs over a grazing area,
  heading for loose objects (one pack stays near the ship), and **Pursuit Zurds** are hostile
  reinforcements. Each Zurd rolls a **temperament** from its role (temper, patience, boldness,
  pace, starting size) and keeps its **own anger** (`ZurdAnger`): it rises when the Zurd sees mess
  past a limit, sees the ship launch, or is swatted or rammed, and it falls over time and as the
  Zurd eats. Past a threshold the Zurd turns **Hostile** and hunts what it can see, by role; calm,
  it is **Passive** and grazes any object that has been loose for 20 s. A world **Threat Level**
  (`ZurdThreat`, 0–5) rises as the players provoke the Zurds: it sends Pursuit Zurds and makes
  every Hostile Zurd tougher (faster, stealing fresh launches, latching onto or charging the ship,
  harder to drive off). Swats depend on boldness: a timid Zurd flees after one, a bolder one takes
  2–4 (more with the Threat and as it grows), each stunning it. A launched object that hits a Zurd
  is caught and eaten, which calms it. Zurds **grow** with every part they eat and slow down as
  they get bigger. When a cloud forms, the Zurds near it **chase** it, snapping at it and bouncing
  off, and the players get a calm (up to 30 s). A Zurd's **colour** shows what it's doing: none while calm, orange to
  red as anger builds, purple while eating, red Hostile, pulsing red latched onto the ship, white
  flashes when stunned, grey driven off. The **`ZurdDirector`** (in `GameSystems`) spawns the cast,
  runs the packs and the Threat Level, and keeps one Zurd per target. `Zurd` (`class_name Zurd`, a
  `CharacterBody3D`) delegates to components: `ZurdSightComponent` (what it sees and goes after),
  `ZurdMovementComponent` (wander, hunt, hold while eating, stun, retreat, keeping clear of the
  ground, other Zurds and the ship) and `ZurdMouthComponent` (eats what stays in its mouth). This
  component pattern is the intended style for new actors. A placeholder health bar and a testing
  HUD (the Threat, launch stamina, the Zurds nearest the ship) are there for playtests.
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
  the EventBus signals: a sculpture flashes yellow when an object you launched joins it, and a new
  cloud pulses the world super-saturated. A sculpture nobody has touched for 30 s sheds its newest
  object every 20 s (detaching). Try it in `sandbox/test_sculpture_mass.tscn`.
- **Targets and shapes** (`scenes/sculpture/`; Sculpture-Mass Design Doc §4.11; a first look to
  judge in playtests): once a sculpture holds 5 objects, `SculptureShaper` (in
  `game_systems.tscn`) always gives it a small, gently rocking yellow ring (`SculptureTarget`), at a random spot
  on its side facing the camera. A fresh launch into the ring joins the sculpture at once, and every object glides part
  of the way into a stubby glob leaning toward a random simple shape (l, L, T, X, or 3D: a jack, a pyramid or a diamond:
  `SculptureShape` resources in `data/sculpture_shapes/`; `ShapeLayout` works out the places, each
  arm a bar several objects wide and deep). Each hit moves everything 40% of the remaining way,
  then the next ring comes; a launch that misses fuses where it lands, and misses in a row hide the ring for a while (2 misses: one join, 5: three) or, at 11, for good.
  **F10** hits the nearest target, to watch a shape form without aiming.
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
2. **Zurds are at iteration 2.1 plus the EK build.** Roles, anger, packs, growth, the Threat
   Level, Pursuit Zurds, ship attacks and the cloud chase work, but there are still two states,
   no killing, placeholder looks and no sounds. Their numbers are starting points to tune at
   playtests (the role resources and the director's Inspector). Rounds ramp the difficulty up as
   clouds are made (Progression); other objectives don't exist yet.
3. **No object budget.** Calm Zurds graze loose objects and old sculptures shed theirs, but clouds
   pile up over long sessions. The world never resets between groups, by design.
4. **The tests skip a few areas on purpose:** visuals, the lidar C# code and the GLB importer
   (see the tests README for the manual importer check).
5. **F9 and F10 are dev cheats** that ship in exported builds for now: F9 turns the sculpture
   nearest the ship into a cloud at once, F10 hits the target of the sculpture nearest the ship.

Style: every `.gd` and `.gdshader` file is indented with **tabs** (the GDScript style guide;
`.editorconfig` sets it), and file and folder names are snake_case except C# files.

---

## Committing your work

### Branches

We work in **rounds**: each of us works on our own branch in parallel, then we compare, pick the
best of each and merge it into `main`. For a round, name your branch `<first name>/iteration-NN`,
with the same number as everyone else's for that round:

```
git switch main
git pull
git switch -c mitch/iteration-01      # aude/iteration-01, eben/iteration-01
git push -u origin mitch/iteration-01
```

Start from an up-to-date `main` so the versions compare fairly. When a round is merged, each branch
is tagged `archive/<branch>` (so it can always be found again) and deleted. Working on one specific
feature instead? Name the branch for it, e.g. `aude/floating-head`.

### Commit messages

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
