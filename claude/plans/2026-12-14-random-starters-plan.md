# A random starting arsenal every run

Status: **built** 2026-12-14 (answers below). The fixed ten are kept as a "totem" to revert to (`random_starters` off). Branch `EK_Test_Rogue_1.3`.

## Goal

Today a run starts with the ten catalog entries ticked `starter` (Gargoyle_01, BT_02, Misc_02,
Bush_Stock_01, Texture_Form_01, GEO_Stock_06, Gargoyle_03, BT_07, Stairs_01, BT_09; plan
`2026-12-12-object-unlocks`). New: every run starts with **ten objects picked at random** from the whole
catalog (about 49 launchable objects), a different ten each run. Clouds still unlock 1-3 more from the
rest, as now.

## How

- `LaunchObjectComponent` (`scenes/characters/player/launch_object_component.gd`): as the ship is made
  (`_ready`, so a new world and Reset World both roll again), it picks `starter_count` (10) entries
  evenly at random from the catalog, with its own randomized generator, and unlocks them. They're
  ordinary unlocked entries from then on: a latched Zurd can eat them out of the arsenal like any other.
- `random_starters` (on): off goes back to the ticked `starter` entries, which stay in the catalog, so
  the fixed ten can come back with one switch.
- `get_starter_scenes()` for tests and the testing HUD.
- The testing HUD lists the run's ten starters (by name) on one line, so a run can be described in a
  playtest note.

## Files

- `scenes/characters/player/launch_object_component.gd`
- `scenes/ui/hud/zurd_testing_hud.gd` (the starters line; question 3)
- `CLAUDE.md` (the Unlocks paragraph), `scripts/objects/object_catalog_entry.gd` (the `starter` comment)

## Tests (`tests/scene/test_object_unlocks.gd`)

- A run starts with exactly `starter_count` unlocked objects, all from the catalog, no repeats.
- Two runs (two fresh launchers) start with different tens (with ~49 objects, the chance of the same
  ten by luck is negligible; the check rerolls a few times to be safe).
- With `random_starters` off, the ticked `starter` entries are the ten, as before.
- The existing checks that name the fixed ten are updated to the rule above.

## Risks

- **Uneven runs:** a random ten may be all big awkward objects or all small ones. Groups (Geometry,
  Bushes, ...) aren't balanced (question 2).
- **Tests that rely on a known starter** (a specific object being launchable at the start) need
  `unlock_all` or a fixed set; I'll find and update them.

## Questions

1. Fully random from the whole catalog, or should some objects never be starters (e.g. very large ones)?
2. Should the ten be spread across the catalog's groups (e.g. at most 3 from any one group), or purely
   random for now? I'd keep it purely random for now.
3. Do you want the run's ten listed on the testing HUD (one line of names)? I'd say yes, for playtest notes.
4. Keep the `starter` ticks in the catalog behind a `random_starters` switch (so the fixed ten can come
   back), or remove them?

## Answers (2026-12-14)

1. **Every** launchable object can be a starter.
2. **Purely random** for now, no group balancing.
3. **No** testing HUD line: `get_starter_scenes()` stays for tests only.
4. Keep the ticked `starter` entries behind `random_starters` (on), so the fixed ten can come back with
   one switch. (Explained in plain words; it changes nothing in play.)
