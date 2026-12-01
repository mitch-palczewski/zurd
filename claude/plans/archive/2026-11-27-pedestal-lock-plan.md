# Launch pedestal: always show the next object, hold launch to lock it

Experimental EK test build (`tinker/pursuit-zurds`), not merged into `main`. **Status: built 2026-11-27, not yet committed.** Previous build for comparison: `ek-test-ec17619`.
**Amended 2026-11-28:** the lock moved from holding launch to holding a step button, and steps happen on
release. See [2026-11-28-step-hold-lock-plan.md](2026-11-28-step-hold-lock-plan.md).

**Before building:**
- Save this as `claude/plans/2026-11-27-pedestal-lock-plan.md`, plus a copy in `.claude/plan-log/` with an
  index line.
- Check `git status` is clean.

## Context

Today the cockpit pedestal shows a "?" in Random mode, so players can't see what's about to launch, and
keeping an object they liked takes several presses of the selection buttons. The user wants:
- **Pedestal:** it always shows the exact object the next launch will fire. There is never a "?".
- **Default:** Random, as now.
- **Hold launch to lock:** holding the launch button for **1.2 s** locks in the last object launched,
  and every launch fires it. Holding launch for 1.2 s again unlocks it, back to Random.
- **Selection buttons:** they still work on top of either mode, stepping up or down through all
  objects from the one currently shown.

**Decisions from the user (2026-11-27):**
1. **Launch button:** it's the current launch button, with no remapping: X on the standard gamepad
   (Godot button 2), and Space on the keyboard. The user calls it "A".
2. **RB / RT:** RB steps up the object list (next) and RT steps down (previous). LB and LT match: LB
   next, LT previous. Today RB and RT both go to previous.
3. **Stepping in Random mode:** the stepped-to object fires on the next launch only. After that a new
   random object is rolled.
4. **Lock sign:** a subtle sign on the pedestal while locked. The old "hold a selection button 1.5 s to
   go back to Random" is removed.

## How it will behave

| Mode | Pedestal shows | A launch fires | Afterwards |
|---|---|---|---|
| Random (default) | the pre-rolled next random object | that object | a new random object is rolled and shown |
| Random, after stepping | the stepped-to object | that object | back to rolling random |
| Locked | the locked object, with the lock sign | the locked object | stays locked |
| Locked, after stepping | the new object, with the lock sign | the new object | the new object stays locked |

- **The hold:**
  - The press still launches at once, as now. If the button is still held at 1.2 s, the lock toggles.
  - Locking keeps **the object that press launched**. If the press didn't launch (stamina lockout, or
    nothing launched yet), it keeps the object on the pedestal.
  - It toggles once per hold. Unlocking rolls a fresh random object at once.
- **Both launch buttons:** the pilot launch (X / Space) and the station launch (K) share one selection,
  as today. Holding either one toggles the lock.
- **Keyboard:** J goes down (previous) and L goes up (next), unchanged.

## Changes

1. **`scenes/characters/player/launch_station.gd`** (the selection lives on `StationLaunch`):
   - Replace the `RANDOM_INDEX` slot with:
     - `selected_index`, always a catalog index
     - `is_locked`
     - `_one_shot`: stepped in Random mode, fires once
   - `_roll_random()` picks the next random index and shows it.
   - `get_launch_scene()` returns the scene shown.
   - **After each launch**, through a new `on_launched(scene)`, which the pilot button calls on its
     `selection_station`:
     - it remembers the last launched index
     - unless the selection is locked, it rolls the next random object
   - **Stepping** goes from the shown object, wrapping through the catalog. When unlocked it sets
     `_one_shot`.
   - **Fire hold:**
     - `lock_hold_time` = 1.2.
     - A new `_update_fire_hold(delta)` replaces `_update_hold`.
     - It toggles `is_locked` once per hold, on whichever station's `fire_action` is held, routed to
       the station that owns the selection.
   - Remove `hold_to_random_time`.
   - **The signal:** `EventBus.launch_selection_changed(station_id, scene)` fires on every change. The
     scene is never null now.
2. **`scenes/characters/player/launch_object_component.gd`:**
   - Add a public `pick_random_index() -> int`, reusing `catalog.pick_random()` and matching it to an
     index.
   - It still returns null and warns if the catalog has no usable entries.
3. **`scenes/characters/player/launch_preview.gd`:**
   - Remove the "?" `RandomIcon`, `show_random` and `is_showing_random`.
   - Add `set_locked(locked: bool)` for the lock sign.
   - **Placeholder lock sign** (a proposal; the user decides the look):
     - a thin, faint gold ring lying on the pedestal top around the object
     - it fades in and out over 0.15 s
     - the ring's colour, width and opacity are exports
4. **`scripts/input/controller_profile.gd`** (standard gamepad):
   - `launch_station_next` = RB and LB buttons (up). `launch_station_prev` = RT and LT trigger axes
     (down).
   - **As built:** the LB/LT pair moved too, so on the gamepad the bumpers step up and the triggers step
     down.
   - **Saved layouts:** a standard layout learned earlier on a computer overrides this. The docs say to
     press *Reset to default*.
5. **Docs:**
   - **`claude/ek_test_controls.md`:**
     - the bumper and trigger rows
     - the "Choosing an object" bullet, rewritten for the pedestal, hold-to-lock and stepping
     - the hold-to-random line removed
   - **`claude/ek_test_branch.md`:** the one-line controls mention.

## Tests (`tests/scene/test_launch_station.gd`, rewriting the Random and hold tests)

- **Pedestal:**
  - it never shows "?"
  - in Random mode it shows an object, and the next launch fires exactly that object
  - after the launch a new object is shown
- **Lock:**
  - press-and-hold launch for 1.2 s locks the object just launched, and the next launches fire it
  - holding again unlocks, and launches go back to random
  - a short press doesn't toggle
  - one long hold toggles only once
- **During a stamina lockout:** holding still locks the object shown.
- **Stepping:**
  - in Random mode, stepping fires the stepped-to object once, then goes back to random
  - while locked, stepping changes the locked object and it stays locked
  - stepping wraps around the list
- **Both buttons:** the station's fire button (K) toggles the lock too.
- **Bindings:** `unit/test_controller_profile.gd` checks next = RB / LB and previous = RT / LT.
- **Lock sign:** visible while locked and hidden while not (`preview.is_lock_shown()`).
- **Other tests:** any test that pressed previous to reach a specific object is updated for the new
  directions.

## Verification

1. Copy into `src\zurd-build`, `--import`, and run the full suite. Expect `RESULT: PASS`; the flaky
   cloud-chase test passes on a rerun.
2. Commit and build `ek-test` only when the user asks. Don't push without being asked.
3. In the game:
   - **Pedestal:** it always shows an object, and what it shows is what launches.
   - **Lock:** hold X / Space 1.2 s and the ring appears; launches repeat the object. Hold again: the
     ring goes and objects are random again.
   - **Stepping:** RB / LB go up and RT / LT go down, from whatever is shown.

## Easy to revert (asked by the user)

- **Commits:**
  1. commit the plan file on its own
  2. then put **all** the code, test and doc changes in **one** commit, `feat(player): ...`
  3. don't mix any other work into it
- **Undoing it:** `git revert <that commit>` brings back today's pedestal, the "?" icon, hold-for-random
  and the RB/RT bindings in one step. That's the same as the 2026-11-27 revert, which needed two steps
  because two features shared a commit.
- **Record:** write down the commit hash and the previous build (`ek-test-ec17619`) in the plan, so the
  old build can be launched straight away for comparison.
- **If reverted:** move this plan to `.claude/archive/`, as with the 2026-11-27 closeness and glow plan.

## Risks

- **Holding launch also launches:** the press still fires an object before the lock toggles. That's
  intended, so launching never gets a delay, but it costs one launch of stamina.
- **Catalog size:** stepping through every object one at a time is slow with a big catalog. That's
  unchanged from today.
