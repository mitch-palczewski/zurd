# Lock the pedestal object by holding a step button, not launch

Experimental EK test build (`tinker/pursuit-zurds`), not merged into `main`. Amends
[2026-11-27-pedestal-lock-plan.md](2026-11-27-pedestal-lock-plan.md) (commit `5104ac5`).

Status: approved and built 2026-11-28 (answers below: 1 yes, 2 c, 3 yes), not yet committed. All 257
tests pass except the known flaky `test_zurds_that_see_a_new_cloud_chase_it_then_go_home`, which also
fails on `5104ac5` without this change (2 of 3 runs).

## Goal

- **Launch only launches.** Holding the launch button (X / Space, or the station's K) no longer locks
  or unlocks anything.
- **Holding RB or RT for 1.0 s** locks the object shown on the pedestal. Holding again for 1.0 s
  unlocks it, back to Random.
- **Everything else from the 2026-11-27 plan stays:**
  - the pedestal always shows the next object
  - Random by default
  - RB / LB step up, RT / LT step down
  - in Random a stepped-to object fires once
  - the gold lock ring

## How it will behave

- **Any step button works:** RB, LB, RT, LT, and J / L on the keyboard (answer 1).
- **A step button steps when it's released, not when it's pressed** (answer 2c). A quick tap steps
  one object, a frame or so later than before.
- **A hold reaches 1.0 s:**
  - the lock toggles at that moment, once per hold
  - releasing the button afterwards doesn't step
  - so the lock keeps the object you were looking at
- **Two step buttons at once:** only the first one pressed counts until it's released.
- **Unlocking** rolls a fresh random object at once, as today (answer 3).

## Changes

1. **`scenes/characters/player/launch_station.gd`:**
   - Move the hold timer from `fire_action` to the selection actions (`prev_action`, `next_action`).
     Only a station with a selection (the launch station) watches the hold.
   - A step press starts the hold, and the release steps unless the hold toggled the lock.
   - `lock_hold_time` 1.2 → **1.0**.
   - The fire press only launches. `_press_index` and "lock what that press launched" go away.
   - `toggle_lock()` locks the shown object.
2. **`tests/scene/test_launch_station.gd`:**
   - The hold tests hold a step action instead of launch:
     - a hold locks the shown object
     - a short hold doesn't
     - one long hold toggles once
     - holding again unlocks back to Random
   - New check: holding launch for 2 s doesn't lock.
   - Remove the "lockout hold locks the shown object" test, which was about launch holds.
   - In the bumpers-and-triggers test, each button steps on release, not on press. A 1 s hold of RB
     locks without stepping, and a 1 s hold of LT unlocks.
   - Tests that tap a step button wait one more frame for the release to step.
3. **Docs:**
   - `claude/ek_test_controls.md`: the pedestal bullets.
   - `claude/ek_test_branch.md`: the pedestal line.
   - The 2026-11-27 plan gets a note pointing to this one.

## Easy to revert

- One `feat(player)` commit for the code, tests and docs, separate from this plan's own commit.
- `git revert` of that commit brings back hold-launch-to-lock (`5104ac5`'s behaviour).

## Verification

- Full test suite in `src\zurd-build`. Expect `RESULT: PASS`; the flaky cloud-chase test passes on a
  rerun.
- In the game:
  - holding X never locks
  - holding RB or RT for 1 s shows the ring, and launches repeat the object
  - holding again removes the ring

## Questions (answered 2026-11-28)

1. **Which buttons:** RB and RT are the station's next and previous buttons, and LB and LT share those
   actions. Should a 1 s hold of any of the four (and J / L) toggle the lock, or only RB and RT?
   **Answer: yes, any of them; LB and LT are fine too.**
2. **The step before the lock:** a press steps at once, so holding RB would lock the *next* object.
   Options:
   - a. keep it: the press steps, and the hold locks what it stepped to
   - b. a hold that reaches 1 s undoes its own step
   - c. step on release instead of press

   **Answer: c.**
3. **Unlocking:** does the same 1 s hold unlock back to Random, rolling a new object?
   **Answer: yes.**

## Tuning after playtest (2026-11-28)

- The lock hold went from 1.0 s to **0.8 s** (`lock_hold_time`), at the user's request.
