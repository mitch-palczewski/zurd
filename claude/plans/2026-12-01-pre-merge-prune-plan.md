# Pre-merge prune plan (2026-12-01)

Status: **built 2026-12-01** (see Build results at the end).

## Goal

Before `tinker/pursuit-zurds` merges into `main`, remove code that nothing in the game uses any more, and
the leftovers the team chose to cut, so the code review and the merged docs cover only what stays. No
gameplay changes beyond those listed here. Still being thought about, and out of scope: the Zurds that
follow the ship (Shadows, the neighbour pack, Pursuit Zurds).

## What gets cut

### A. Dead code

| Cut | Files |
|---|---|
| `ZurdDirector.get_charging_count`, `get_latched_count` (no callers) | `zurd_director.gd` |
| `LaunchPreview.hide_preview` (the pedestal never hides now) | `launch_preview.gd` |
| `ZurdRole.tint` and the `tint =` lines in the roles | `zurd_role.gd`, `data/zurd_roles/*.tres` |
| `greed`: the temperament trait and its role range (grazing replaced appetite) | `zurd_temperament.gd`, `zurd_role.gd`, `test_zurds.gd`, `test_zurd_roles.gd` |
| `LaunchStamina.recover_delay` (always 0) and its checks | `launch_stamina.gd`, `test_launch_stamina.gd`, `test_launch_station.gd` |

### B. Cloud chase

The cloud blast is always on, so the chase only runs in tests. Remove:
- `ZurdDirector.cloud_blast_enabled` and the chase branch of `_on_cloud_formed` (a new cloud always blasts).
- In `zurd.gd`: `start_cloud_chase`, `is_chasing_cloud`, `_process_cloud_chase`, `_end_cloud_chase`, the
  bounce, the `Cloud Chase` export group (`chase_time`, `chase_speed`, `bounce_time`, `bounce_speed`,
  `bounce_spin`), its state variables, and every `is_chasing_cloud()` check (hostility, stealing, rallying).
- Comments in `zurd_movement_component.gd` that name the chase. `process_fly_to` stays (the swoop and the
  ship attacks use it).
- Tests: the chase test in `test_zurds.gd` (the Sentinel-and-cloud test goes with section G).
- `tests/README.md`: drop "the cloud chase" from the list of what's covered.
- `Zurd Core Design Doc.md` §12.5: mark the chase as replaced by the cloud blast.

### C. Anger bars

Colour replaced them. Remove `show_anger_bars`, `_make_anger_bar`, `_update_anger_bar`, the `ANGER_BAR_*`
constants, `_anger_history` and the bar's other state. The testing HUD's anger readout stays
(`zurd_anger_changed` keeps firing). `test_zurd_colour.gd`'s "no anger bar" check goes.

### D. One launch button

The launch station becomes the only launch; the pilot launch goes.
- `player_ship.tscn`: delete `Stations/PilotLaunch`; drop `ship_launch` from `PilotActivity.actions`.
  `StationLaunch.side_offset` becomes 0, so launches leave from the middle of the ship. The pedestal
  stays on the right: `LaunchStation` stops moving its `LaunchPreview` to `side_offset`, and
  `player_ship.tscn` places `StationPreview` at x 0.6 itself.
- `launch_station.gd`: remove `selection_station` and `_get_owner_station` (only the pilot launch used
  them). Default `fire_action` becomes `launch_station_fire`.
- Remove the `ship_launch` action: `project.godot`, `ControllerProfile.ACTIONS`, the controller setup's
  steps, the main menu's control lines.
- Bindings: Space and K fire `launch_station_fire` on the keyboard; X on the Standard gamepad (8BitDo).
  The action keeps its name.
- `PlayerFlightController.CONTROLS`: built from `ControllerProfile.ACTIONS` plus `ship_swat`, in place of
  its own list, so a new action can't be missed.
- Tests: `test_controller_profile.gd`, `test_controllers.gd`, `test_main_menu.gd`, `test_launch_station.gd`
  move from `ship_launch` to `launch_station_fire`.
- `Ship-Controls Design Doc.md` and `Launch-Station Design Doc.md`: the pilot launch is gone; the station is
  the one launch.
- A saved arcade-kit profile in `user://controller_config.json` that learned `ship_launch` loses that
  binding (unknown actions are skipped when it loads), so its launch has to be learned again on the
  Controller Setup screen.

### E. Rename

`ZurdDirector.is_calm` → `is_post_blast_calm`, and `get_calm_left` → `get_post_blast_calm_left`, in the
director, the testing HUD, `test_cloud_blast.gd` and `test_neighbour_pack.gd`. `is_world_calm` keeps its
name.

### F. EK Test world

Delete `scenes/world/ek_test.tscn` and its main-menu entry.

### G. Sentinels

Remove the Sentinel role. Detaching becomes the only thing that happens to a sculpture left alone, and
the `MassManager`'s change tracker the only one.
- **Role:** `data/zurd_roles/sentinel.tres`; `ZurdRole.Home.WATCH` and `sculpture_anger`. The `Home` enum
  gets explicit numbers (`SHIP = 0, PACK = 1, PURSUIT = 3`) so `pursuit.tres` (`home = 3`) and the
  other saved roles keep pointing at the right home.
- **Zurd** (`zurd.gd`): `home_landmark`, `home_sculpture`, `home_point`, `is_extra`, `get_watch_center`,
  the `WATCH` branches of targeting and `_process_home`, and the watch setup in `setup`.
- **Anger** (`zurd_anger.gd`): `on_sculpture_grew` and `sculpture_anger`. Grazers still count sculptures
  in view as mess, and Shadows and Pursuit Zurds still hunt sculptures over `tolerated_sculpture_size`,
  which stays.
- **Temperament:** `curiosity` (it only set the watch pause) and its role range.
- **Movement** (`zurd_movement_component.gd`): `process_watch`, `watch_distance`, `watch_pause` and the
  watch state.
- **Sight** (`zurd_sight_component.gd`): `find_piece_of`, if nothing else uses it.
- **Director** (`zurd_director.gd`):
  - `LANDMARK_GROUP`, `sentinel_role`, `sentinel_count`, `sentinel_cap`, `settle_time`,
    `sentinel_patrol_interval`, `_sentinel_timer`, `_sentinel_patrol_at`
  - `update_sentinels`, `_patrol_sentinels`, `_nearest_free_sentinel`, `_spawn_extra_sentinel`,
    `_find_landmark_for`, `get_landmarks`, `_make_grazer` (if only extras used it)
  - the Sentinel part of `_spawn_cast`
  - **the second tracker:** `_check_sculptures`, `_mass_sizes`, `_mass_changed_at`, `is_settled`
  - `game_systems.tscn`'s `sentinel_count` and `sentinel_cap`
- **Landmarks:** the `zurd_landmarks` markers in `zurd_world01.tscn` (`ZurdLandmarks`),
  `areas/pool_court.tscn`, `areas/mega_tree_grove.tscn`, `terrain02.tscn` and `terrain03.tscn`. After `main`
  is merged in, grep again for any its worlds add.
- **Tests:** the five Sentinel tests in `test_zurds.gd`, the two in `test_calm_patrol.gd`, Sentinel checks
  in `test_zurd_roles.gd`, `test_cloud_blast.gd` and `test_neighbour_pack.gd`, and the `tests/README.md`
  list.
- **Docs:** `Zurd Core Design Doc.md` marks the Sentinel role as removed (2026-12-01) and why. The Zurd AI
  Design Spec is the idea bank and stays as it is.

### H. Ship charge speed

A charging Zurd (and its bounce back) flies at `get_hunting_speed()`, with the Threat boost, like every
other Hostile movement. Today it uses the base hunting speed, a leftover from combining the blends.
Two calls in `zurd.gd` (`_process_charge`).

### I. Dodging

Remove it. In `zurd.gd`: the `Dodging` export group, `_check_dodge`, `is_dodging`, the dodge state and its
branch in `_physics_process`. The swat volley numbering that only dodging reads (`SwatEmitter._volley`,
`SwatProjectile.volley`, and `SwatProjectile.GROUP` / `get_velocity` if nothing else uses them). The dodge
tests in `test_zurd_attacks.gd`.

### J. Slower calm bites

Remove `calm_eat_time` and `get_passive_eat_time`: a Passive bite always takes `passive_eat_time` (3 s).
`test_calm_passive_bites_are_slower` goes. In `Zurd Core Design Doc.md`, note for the facial-expressions
work: how long a bite takes (Passive, Hostile, rising with Threat, thrown food) is what an eating
expression must match, so build the animation against the bite time, and bring back a calm bite time
then if it helps.

### K. Gentler fleeing slope

A driven-off or leaving Zurd still climbs or dives at a random slope, but a shallow one, so it stays in the
camera's view a little longer: `retreat_climb` from 0.25–0.6 (about 14–31°) to 0.05–0.15 (about 3–9°).
Its speed (`retreat_speed` 90 m/s) stays for now.

### L. Fixes from the branch's code review (2026-12-01)

1. **No Threat during the post-blast calm.** Today the director stops updating Threat during the calm,
   but launches, stuns, drive-offs and Zurds turning Hostile still add to it, and the level rises at once:
   Zurds can steal, latch and charge during the calm, and a Pursuit wave comes as it ends. Provocations
   are ignored while the calm lasts, as the blast's own comment promises ("no new threats").
2. **Ship attacks give up.** A Zurd going to latch on or charging chases the ship with no limit, and the
   ship (70 m/s) outruns it, so it can trail the ship across the map and keep a place under
   `max_ship_attackers`. It gives up after a while, or once the ship is out of its sight, and waits its
   cooldown. New tunable: `ship_attack_give_up_time` (starting value 8 s).
3. **Sculpture markers survive shedding and break-off.** The "launched by the players" mark
   (`LAUNCHED_META`) is lost when an object leaves a sculpture, so a sculpture rebuilt from the players'
   own objects gets no HUD marker. Detaching makes this common. The `MassPiece` keeps the mark and hands
   it back on break-off, as it does the catalog group.
4. **A swat that doesn't fire costs nothing.** `SwatEmitter` spends stamina only once it knows it can fire
   (camera found).
5. **No stealing while stunned.** `Zurd.can_steal()` also needs the Zurd not stunned and not being
   thrown.
6. **The neighbour pack's catch-up leaves driven-off members alone**, so a retreating Grazer isn't moved
   while its away spot stays behind.
7. **Main menu labels** match the one launch: "launch shown object" (done with D).
8. **`.uid` files:** the 19 scripts the branch added have none in the repo. Open the editor so it writes
   them, and commit them, so every computer gives them the same IDs.
9. **`tests/README.md` and CLAUDE.md:** the suite now has 288 tests and takes about 3½ minutes, not half a
   minute.

Each fix adds or changes a check in `tests/` (1: a provocation during the calm leaves the level at 0;
2: a charger left behind gives up; 3: a shed launched object keeps its mark; 4, 5, 6: one check each).

## Steps

1. `git status`; ask about anything uncommitted before starting.
2. A to L, one commit each (`refactor(...)`, `fix(...)` for H and L, `feat(enemy)` for K), running the
   tests after each.
3. Full test run; report the result. Quick F5 check of world01: launching from the station (Space, K, X),
   a cloud's blast, Zurd colours, a sculpture shedding.

## Risks

- **Removing `greed` and `curiosity` shifts the temperament rolls:** every trait after them gets a
  different random number from the same seed. Tests check rules, not values, so they should pass. A test
  that only passed by luck would show up here.
- **Enum numbers:** without explicit numbers, removing `WATCH` would silently turn `pursuit.tres`
  (`home = 3`) into an invalid home. The explicit numbers prevent that; the role tests check each role's
  home.
- **Fewer Zurds and less sculpture anger** (G): see Gameplay impact.
- **Learned arcade profiles lose their launch button** (D). Playtesters relearn it once.

## Gameplay impact of removing Sentinels

- **The cast drops from 17 to 14** (12 Grazers, 2 Shadows) plus up to 4 Pursuit Zurds. The 3 Sentinels
  sat at landmarks about 250 m out (world01), and up to 1 extra could spawn.
- **Building one big sculpture gets a little safer.** A Sentinel was the only Zurd angered by a
  sculpture *growing*. What stays: Grazers get angry at sculptures in view as mess; Hostile Grazers,
  Shadows and Pursuit Zurds still eat sculptures; and detaching wears down any sculpture left alone.
- **One less source of Threat:** a Sentinel turning Hostile added to the score. With few Sentinels, far
  away, this was rarely a big share.
- **Likely barely noticed:** with role tints off, a Sentinel looked like any other Zurd. It only came to
  a sculpture 30 s after the players stopped building it, by which time they had usually moved on, and
  then it watched it shed.

## How it's verified

The full test suite (exit code 0, `RESULT: PASS`) plus the F5 check in step 3. A grep for every removed
name comes back empty outside `claude/plans/` and the design docs' history notes.

## Answered (2026-12-01)

- Keyboard: Space and K both fire the station.
- 8BitDo: X fires the station.
- Launches leave from the middle of the ship.
- The action keeps the name `launch_station_fire`.
- The charge gets the Threat boost.
- Sentinels are removed, which leaves one sculpture-change tracker (the `MassManager`'s).
- The idle-float controls list is built from `ControllerProfile.ACTIONS`.
- The pedestal stays on the right while launches leave from the middle.
- Dodging is cut; calm bites are cut, with a note for the expressions work; fleeing keeps a random but
  shallow slope.
- Kept: grudges and rallying a packmate (to playtest), Threat making Zurds harder to drive off, the
  stamina bar's tick-up, the cloud-forming effects.
- Fleeing speed and pack heights stay as they are for this merge.

## After the merge (not in this plan)

- **Merge Pursuit Zurds into Shadows** (option B, its own plan): the Threat Level sends extra Shadows
  that arrive Hostile and leave when it falls, in place of a separate Pursuit role; then see whether the
  neighbour pack is still needed.
- **Fleeing speed:** maybe slower than 90 m/s, so a driven-off Zurd stays in view longer.
- **Pack heights:** maybe a fixed band above the ground in place of today's drift around each pack's
  starting height.

## Open questions

None. The code review's fixes are section L.

## Build results (2026-12-01)

Built on `tinker/pursuit-zurds`, one commit per section, with the full suite passing before each
commit.

| Section | Commit | Tests |
|---|---|---|
| A. Dead code | `5f53d43` | 287 pass |
| G. Sentinels | `02c001d` | 279 pass |
| B. Cloud chase | `d10aea2` | 278 pass |
| C. Anger bars | `ff53e85` | 278 pass |
| D. One launch button | `fa0567a` | 278 pass |
| E. Rename | `4d4463c` | 278 pass |
| F. EK Test world | `1040f73` | 278 pass |
| H. Charge speed | `80f6c40` | 279 pass |
| I. Dodging | `d4184fa` | 276 pass |
| J. Calm bites | `0b3c012` | 275 pass |
| K. Fleeing slope | `c5fc815` | 275 pass |
| L. Review fixes | `26fca44` | 282 pass |
| L8. `.uid` files | `a3fddc8` | (generated files) |

**What differed from the plan:**
- **Order:** G went before B. Removing the chase's `cloud_blast_enabled` switch would otherwise have
  meant rewriting a Sentinel test that G deletes anyway.
- **More dead code after G:** the director's `_time`, `get_sculptures` and `_is_live_sculpture` were
  used only for the Sentinels, so they went too.
- **L3 and the join flash:** an object the players launched now keeps its mark when it's knocked loose,
  so if it rejoins a sculpture, that sculpture flashes yellow again. Before, only a fresh launch flashed.
- **L5:** `can_steal` needed only the stun check: a Zurd being thrown by the swat that drove it off
  already counts as driven off.
- **L8** went in a commit of its own: it adds only generated files, written by a headless import with
  the editor closed. Nothing else changed.
- **Tests:** the new detaching test turns off `refuse_delay` and moves the shed object clear of its old
  sculpture before refusing it (both are existing rules it ran into). The fleeing-slope test keeps the
  Zurd fleeing through its whole measurement, so the shallow slope can't fail it by chance. The files
  that gained tests passed twice more in a row on their own.
- **Not done here:** the hands-on F5 check (Space, K and X launching, a cloud's blast, Zurd colours, a
  sculpture shedding) needs someone at the controls; the tests cover the rules.

**The suite:** 282 tests in about 3 minutes. Of the tests the branch notes call flaky, the chase test
is gone; the other two (Pursuit spawns out of view, missing Grazers returning) passed in all 14 full
runs of 2026-12-01.

**Left for the docs step of the merge:** CLAUDE.md (beyond the test time), `claude/ONBOARDING.md`,
`claude/ek_test_branch.md` and `claude/ek_test_controls.md` still describe the branch before this
prune (Sentinels, the pilot launch, the cloud chase, anger bars, dodging).
