# Cloud payoff: saturated world pulses + a dev cheat to form a cloud

Personal EK tinker build (`tinker/pursuit-zurds` in `src\zurd`), not for the team.

Status: approved and built 2026-11-25. As built, the cheat test presses a real F9 key event, since the
test helper `tap` doesn't send input events. The main menu's controls label lists a fixed set of
actions, so `dev_form_cloud` needed no exclusion there.

## Context

Forming a cloud is the goal of a round, but its payoff is a 0.8 s white screen pulse (built earlier
today). The user finds it too weak. They want the whole world to light up in super-saturated colour:
**400 ms on / 400 ms off, 3 times**. They also want a dev cheat to see it quickly.

Decisions (2026-11-25, from the user):
- **Look:** boosted saturation. The world keeps its own colours, pushed far more vivid and a little
  brighter.
- **Cheat:** forms a real cloud, so the whole payoff plays: the blast, the Zurd knock-back and the cloud
  rising. It uses the sculpture nearest the ship, or makes one ahead of the ship if there's none.
- **Keep** the cloud blast's expanding white shell. Only the full-screen white pulse is replaced.

## What exists

- `scenes/world/environment.tscn`: the only `WorldEnvironment` (node `Environment/WorldEnvironment`,
  every world inherits it from `base_world.tscn`). Its `Environment` sub-resource has no adjustments
  today.
- `scenes/sculpture/sculpture_fx.gd`:
  - `_on_cloud_formed` calls `_pulse_screen()`, the white `CanvasLayer`/`ColorRect` pulse, using the
    `pulse_*` exports and `get_screen_pulse()`.
  - `_on_cloud_blast` makes the white shell, which stays.
- `scenes/sculpture/sculpture_mass.gd`:
  - `refresh()` calls `_become_cloud()` at `cloud_threshold_count`.
  - `_become_cloud()` emits `EventBus.cloud_formed`, which sets off the director's blast, `CloudSky` and
    `SculptureFx`.
- `scenes/sculpture/mass_manager.gd`:
  - `_create_mass(at)` creates a mass, and `_fuse(body, mass, touched)` fuses a body into it.
  - Masses spawn into `Actors/Masses`.
- Input actions are in `project.godot` `[input]`. `toggle_fps` (F3) is the precedent for a keyboard-only
  utility action.

## Changes

1. **World pulse** (`scenes/sculpture/sculpture_fx.gd`):
   - Replace `_pulse_screen` and its `pulse_*` exports and `CloudPulse` layer with `_pulse_world()`,
     called from `_on_cloud_formed`.
   - **Finding the environment:** on the first pulse, find the world's `WorldEnvironment` (the current
     scene's `Environment/WorldEnvironment`, found by `find_child`). Give it a **duplicate** of its
     `Environment`, so the shared scene resource is never changed, then set `adjustment_enabled = true`.
   - **The sequence:** one tween, 3 beats.
     - Each beat ramps to the peak over `payoff_edge_time` (0.06 s), holds, and ramps back to neutral.
     - Each beat is 0.4 s on and 0.4 s off, measured edge to edge, about 2.4 s in all.
     - It tweens `adjustment_saturation` from 1 to `payoff_saturation` (3.0), `adjustment_brightness` to
       `payoff_brightness` (1.15) and `adjustment_contrast` to `payoff_contrast` (1.1).
     - It ends at exactly 1, 1, 1.
   - **Restarts:** a new cloud during the sequence restarts it.
   - **Exports** (group *Cloud Payoff*): `payoff_beats` 3, `payoff_on_time` 0.4, `payoff_off_time` 0.4,
     `payoff_edge_time`, and the three peak values.
   - **For tests:** add `get_payoff_saturation() -> float`, which returns 1.0 when idle.
   - **No world environment** (a sandbox scene): skip the pulse with no error.
2. **Force a cloud:**
   - `scenes/sculpture/sculpture_mass.gd`: a public `force_cloud()` that does nothing if the mass is
     already a cloud or has no pieces, else calls `_become_cloud()`.
   - `scenes/sculpture/mass_manager.gd`: a public `form_cloud_near(point: Vector3, ahead: Vector3) -> SculptureMass`:
     - It picks the live, non-cloud mass nearest `point` under its masses container and calls
       `force_cloud()`.
     - With none, it spawns 3 catalog objects next to each other at `ahead`: `ObjectCatalog`
       `data/object_catalog.tres`, via `EventBus.spawn_requested` and registered with
       `ObjectTracker`, the same as launched objects.
     - It then calls `_create_mass` and `_fuse` for each, then `force_cloud()`.
3. **Cheat key:**
   - `project.godot` `[input]`: new action `dev_form_cloud` on **F9**, keyboard only, like `toggle_fps`.
   - New `scenes/world/dev_cheats.gd` (`DevCheats`, a `Node` added to `scenes/world/game_systems.tscn`
     with an export pointing at `MassManager`).
     - In `_unhandled_input`, on `dev_form_cloud` it finds the ship (as `ZurdDirector._get_ship` does).
     - It calls `form_cloud_near(ship position, 120 m ahead of the camera)`.
     - It logs nothing on success. If no ship is found it calls `push_warning`.
   - The `Controllers` autoload drops controller events found in Project Settings, so a keyboard-only
     action is safe. The main menu's controls label lists actions from the live input map. If it would
     list `dev_form_cloud`, exclude it there.
4. **Notes:** add F9 = form a cloud (dev cheat) to `.claude/CLAUDE.md` (private), and the latest build
   line to `.claude/plan.md`.

## Tests

- `tests/scene/test_cloud_blast.gd`: replace `test_a_new_cloud_pulses_the_screen_white_once` with a
  saturation-sequence test. It forms a cloud (existing `_make_sculpture` / `_add_to` with threshold 3)
  and samples `fx.get_payoff_saturation()` on game time for 3 s. It checks:
  - exactly 3 rises to about `payoff_saturation`
  - each "on" stretch is about 0.4 s and each "off" stretch about 0.4 s (±0.1)
  - it ends at 1.0
- New `tests/scene/test_dev_cheats.gd`:
  - `form_cloud_near` turns the nearest of two sculptures into a cloud, emits `cloud_formed` once and
    leaves the other alone.
  - With no sculpture, it makes a cloud near `ahead`.
  - The `dev_form_cloud` action exists and is on F9, and a tap of it forms a cloud.
- Check `tests/unit/test_project_files.gd` and the menu tests still pass with the new action and node.

## Verification

1. Copy the changes into `src\zurd-build`, run `--import`, then run the full suite (Start-Process
   pattern from `.claude/CLAUDE.md`). It should give `RESULT: PASS`, allowing the two known flaky tests on
   rerun.
2. Commit `feat(sculpture): ...` with the Opus 4.8 trailer, then build with
   `.\.claude\tools\build.ps1 -Name "ek-test"`.
3. Launch the build when asked. In the world press **F9**:
   - the nearest sculpture, or a new one ahead, becomes a cloud
   - the world pulses vivid 3 times over about 2.4 s
   - the white blast shell still expands
   - Zurds are knocked away

## Risks

- **Too strong:** saturation 3 may be garish on the projector. The peaks are exports, easy to tune.
- **Cheat in normal play:** F9 is in exported builds. That's fine for this private build. It's in the
  notes so it isn't pressed by accident.
- **Cloud right on top of the ship:** forcing a cloud right next to the ship is the normal blast case, so
  it's already handled.
