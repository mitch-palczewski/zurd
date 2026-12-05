# Random by default, choices time out, the pedestal cycles while random

Branch `mitch/iteration-01`. Replaces the pedestal lock from plans `2026-11-27-pedestal-lock` and
`2026-11-28-step-hold-lock` (both archived) with something close to the first Launch-Station build
(Launch-Station Design Doc §3: a choice that expires back to random), except that the pedestal never
hides.

Status: approved and built 2026-12-05 (answers: 1a, 2 remove, 3a, 4a, 5 as proposed, 6 nothing), not yet committed.

## Goal

- **Random by default.** With no choice made, Launch fires a random object.
- **J / L (and the controller's LB / RB) choose.** A press picks an object. Launch then fires it.
- **The choice times out.** After `selection_time` (**5 s**), the station goes back to random.
- **The pedestal is always up**, and always shows an object.
- **While random, the pedestal cycles quickly through every object**, so it reads as "random".
  While an object is chosen, it holds that object and turns slowly, as now.
- **The lock goes:** no 0.8 s hold, no gold ring (question 2).

## How it will behave

- **Random:** the pedestal swaps to the next object every `cycle_interval` (**0.12 s**, about 8 a
  second). The swap is instant, with no shrink or pop, so it flickers like a slot machine. The order
  is shuffled once per pass, so every object shows once per pass and the order isn't predictable.
  Launch fires the object shown at that moment, so what's shown is still what launches (question 3).
- **First press of J or L while random:** the cycle stops on the object shown at that moment. It
  doesn't step: you get what you saw (question 4). The object pops (the existing pop transition), so
  the stop is visible.
- **Further presses:** J steps down and L steps up through the catalog, wrapping, with the usual
  shrink-and-pop. They step **on press** again, since there's no hold to tell apart.
- **The timer:** every J / L press **and every launch** restarts it (question 1). When it runs out,
  the pedestal goes back to cycling.
- **`EventBus.launch_selection_changed`** fires when a choice is made or stepped (the chosen scene),
  and once when the station goes back to random (null). It doesn't fire for each frame of the cycle.
- **Exhausted ship:** the pedestal keeps cycling or holding; only the launch is refused, as now.

## Changes

1. **`scenes/characters/player/launch_station.gd`:**
   - Remove the lock: `is_locked`, `toggle_lock`, `lock_hold_time`, the hold tracking
     (`_step_held`, `_step_hold_time`, `_step_hold_used`, `_update_step_hold`).
   - Add `selection_time` (5 s), `cycle_interval` (0.12 s), `is_choosing()` (a choice is held), and
     the timer. Random mode keeps a shuffled order and its position in it.
   - `get_launch_scene()`: the chosen object, or the one the cycle shows right now.
   - Steps on press.
2. **`scenes/characters/player/launch_preview.gd`:**
   - Add a quick swap (`show_object(scene, instant)` or a `flash_object(scene)`): swaps the copy at
     full size, no tween. Copies are already cached per scene, so cycling builds each copy once.
   - Remove the lock ring (`set_locked`, `is_lock_shown`, the Lock Sign exports and
     `_build_lock_ring`).
   - Hiding (null) stays, unused by the station.
3. **`scenes/ui/menus/main_menu.gd`:** the controls label: "choose object (hold to lock it)" →
   "choose object".
4. **`tests/scene/test_launch_station.gd`:**
   - Remove the lock tests (hold locks, hold again unlocks, locked stepping) and the lock part of
     the RB / LB test.
   - New checks:
     - At start it's random, the pedestal is up, and the shown object changes over a second (it
       cycles); `launch_selection_changed` hasn't fired.
     - A random launch fires the object shown at that moment.
     - The first J / L press stops on the shown object without stepping; the next steps, wrapping.
     - Launches while chosen fire the chosen object every time.
     - With no press or launch for `selection_time`, it goes back to random (null signal, cycling
       again); a launch or press just before restarts the timer. The test shortens `selection_time`
       to keep the run quick.
     - RB steps up and LB down, on press; the triggers still don't step.
     - Holding launch launches once (kept).
5. **Docs:**
   - `CLAUDE.md` (Stack & versions: the J/L line; Player: the "One launch button" bullet).
   - `claude/ONBOARDING.md` where it mentions the lock.
   - `claude/design/Launch-Station Design Doc.md` and `Ship-Controls Design Doc.md`: a dated
     update note saying what changed (the timer is back, the pedestal never hides and cycles while
     random, the lock is gone).

The `ControllerProfile` needs no change: LB / RB stay on `launch_station_prev` / `next`.

## Risks

- **Cycling cost:** each copy is built once and then only shown or hidden, so the cycle is cheap. The
  first pass builds every copy, one per swap (about 40 objects in the catalog), each a few mesh
  instances. If the first pass hitches, build the copies over the first frames instead.
- **Fairness:** firing what's shown means a skilled player could time a press. At 8 swaps a second
  that's hard, and it's fun if they manage it.
- **The flicker** may be busy in the corner of a projected wall. `cycle_interval` is the knob.

## Verification

- Full test suite (`RESULT: PASS`), run in the background as usual.
- In the game (F5): the pedestal flickers through objects; Space fires whatever's shown; L stops on
  an object, more L / J step; launching keeps the choice; 5 s after the last press or launch it goes
  back to flickering.

## Questions (answered 2026-12-05: every recommended option)

1. **What restarts the 5 s timer?**
   - a. J / L presses **and launches** (recommended: someone launching their choice keeps it; it
     ends 5 s after they stop).
   - b. Only J / L presses: a choice always ends 5 s after it was made, however much it's launched.
2. **The hold-to-lock:** remove it, as proposed (recommended: the timer replaces it), or keep it so a
   locked choice never times out?
3. **What a random launch fires:**
   - a. The object shown at that instant (recommended: what's shown is what launches).
   - b. A separate random roll, so the cycle is only a "random" sign.
4. **First press while random:**
   - a. Stop on the object shown at that moment (recommended: you get what you saw).
   - b. Stop and step one, as stepping does today.
   - c. Go to the first object in the catalog (L) or the last (J), like the old Random slot.
5. **Cycle order and speed:** shuffled each pass at 0.12 s per object, as proposed, or catalog order,
   or another speed?
6. **A sign of the countdown:** none, as proposed (the cycle starting again shows it ended), or
   something on the pedestal while a choice is held (later, or now)?
