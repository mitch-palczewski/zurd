# Faster, swapped strafing and calm patrols

EK test branch `tinker/pursuit-zurds`, not merged into `main`. Don't push until asked.

Status: approved and built 2026-11-28 (strafing `e724249`, calm patrols in the next commit). Not pushed.

## Context

Two playtest requests (2026-11-28):

- **Strafing:**
  - twice as fast
  - the triggers swapped, so **RT strafes left and LT strafes right**
- **Calm world:** when every Zurd is Passive and there's no Threat, Zurds should keep patrolling the
  world at random and eating loose objects, slowly.

Today in a calm world:
- Grazer packs roam only within about 600 m of where they are.
- Sentinels without a sculpture circle their landmark.
- Shadows stay by the ship.

**Answers (2026-11-28):**
- **Who patrols:** Grazers and Sentinels. Shadows keep shadowing the ship.
- **Eating:** slower than now while calm.

## Changes

1. **Strafing** (`player_flight_controller.gd`, `scripts/input/controller_profile.gd`):
   - `max_strafe_speed` 25 → **50 m/s**.
   - Standard gamepad: `ship_strafe_left` = **RT** (right trigger axis) and `ship_strafe_right` =
     **LT**. Keyboard Z (left) and C (right) stay as they are.
   - A layout learned earlier still overrides this, so the docs repeat the *Reset to default* note.
2. **Calm patrols** (`zurd_director.gd`, `zurd.gd`):
   - **When it's calm:** a new `ZurdDirector.is_world_calm()` is true when Threat is 0 and no Zurd is
     Hostile.
   - **Grazer packs, while calm** (reusing `_sniff` and `_pick_roam_spot`):
     - they roam anywhere on the grazing disc (1500 m), not just within `pack_scent` of themselves
     - they move at `patrol_pack_speed`, **12 m/s** (8 today)
     - they smell loose objects `patrol_scent` away, **1200 m** (600 today)
     - the neighbour pack still follows the ship
   - **Sentinels without a sculpture, while calm:**
     - every `sentinel_patrol_interval` (**40 s**), each moves on to another random landmark, and
       circles there
     - with fewer than two landmarks, it drifts to a random spot on the disc instead
     - a Sentinel with a sculpture to watch stays on it
   - **Eating slowly:** while calm, a Passive Zurd's bite takes `calm_eat_time`, **5 s** (3 s today,
     `passive_eat_time`).
     - Fresh launches still get the 20 s grace before calm Zurds graze them.
     - Hostile bites and caught food are unchanged.
   - **Leaving calm:** as soon as the Threat rises or any Zurd turns Hostile, everything goes back to
     today's behaviour.
3. **Docs:**
   - `claude/ek_test_controls.md`: the strafe rows and speed.
   - `claude/ek_test_branch.md`: the strafing line, and a "calm patrols" bullet.
   - `CLAUDE.md` describes `main`, so it isn't touched.

## Plan files

- Save this plan as `claude/plans/2026-11-28-strafe-and-calm-patrol-plan.md`, plus the private
  plan-log copy and its index row.
- Two commits, one for strafing and one for calm patrols, each with its tests and docs, so either can
  be undone on its own.

## Tests

- `tests/unit/test_controller_profile.gd`: RT is bound to strafe left and LT to strafe right.
- `tests/scene/test_ship_flight.gd`: the strafe test already reads `max_strafe_speed`, so it keeps
  passing with the new value.
- **New `tests/scene/test_calm_patrol.gd`:**
  - **When it's calm:** calm at Threat 0 with no Hostile Zurd; not calm once one turns Hostile or the
    Threat rises.
  - **Pack roaming:** while calm, a pack's roam spot can be farther than `pack_scent` from it, but
    stays on the disc; it smells an object `patrol_scent` away that it wouldn't today.
  - **Sentinel patrol:** while calm, an idle Sentinel's landmark changes after
    `sentinel_patrol_interval`; one watching a sculpture keeps it.
  - **Bite time:** a calm Passive bite takes about `calm_eat_time`; with a Hostile Zurd elsewhere it's
    back to `passive_eat_time`.
- **Suite:** the full suite passes. Existing feeding tests run in a calm world, so any that time a
  Passive bite get `calm_eat_time` set to `passive_eat_time`, or check against the right one.

## Verification

1. Run `git status`: the tree should be clean.
2. Full test suite in `src\zurd-build`.
3. Commit, then build `ek-test` and launch it.
4. In the game:
   - RT slides left and LT right, twice as fast.
   - Leave the world calm: packs wander widely and Sentinels move between landmarks, and loose objects
     get eaten slowly.

## Risks

- **Busier calm world:** wider patrols may bring Zurds near the ship more often, so more mess is seen
  and anger rises sooner. The patrol numbers are tunables.
- **Big catalog of landmarks:** with many landmarks, Sentinels may spread far from where the players
  are. That's acceptable for a calm world.
