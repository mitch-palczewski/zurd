# Rising cloud threshold: plan

Branch `eben/tinker` (local only, never pushed). Status: **approved 2026-12-04** (no easing back, no cap).

## Goal

Each cloud made in a world makes the next one slightly harder: it needs **3 more objects** (counted in
parts, as today), with no cap.

| Cloud | 1st | 2nd | 3rd | 4th | 5th | 6th | 10th |
|---|---|---|---|---|---|---|---|
| Objects needed | 25 | 28 | 31 | 34 | 37 | 40 | 52 |

Rule: `threshold = cloud_threshold_count + cloud_threshold_step × clouds formed`.

## Files to touch

- `scenes/sculpture/mass_manager.gd`:
  - new export in the *Mass* group: `cloud_threshold_step: int = 0` (parts added per cloud; 0 keeps
    today's fixed threshold)
  - `clouds_formed: int`, counted from `EventBus.cloud_formed`, so the F9 cheat counts too
  - `get_cloud_threshold() -> int`, working out the rule above
  - after a cloud forms, refresh every other mass, so their whitening shows the new target at once
- `scenes/sculpture/sculpture_mass.gd`:
  - `refresh()` reads `manager.get_cloud_threshold()` instead of `cloud_threshold_count`
  - so does the debug label
- `scenes/world/game_systems.tscn`: `cloud_threshold_step = 3`. The base stays 25.
- `scenes/ui/hud/zurd_testing_hud.gd`: the clouds line becomes `clouds made  2   next cloud  31 objects`.
- `.claude/` docs (private): note the rule in the EK notes. `CLAUDE.md` describes `main`, so it isn't touched.

## Behaviour details (answers 2026-12-04)

- **Sculptures already being built** follow the new number: when a cloud forms, a half-built sculpture's
  target rises by 3, and its whitening drops back slightly.
  - **Edge case:** a sculpture already over the new number turns into a cloud the next time it changes,
    as today.
- **Counting:** per world, from zero each time a world starts. **No easing back** over time, **no cap**.
- **F9 cheat:** still makes a cloud at once whatever the threshold, and it **counts** toward the next one.
- **Showing it:** on the testing HUD only.
- **Difficulty:** not linked.

## Tests (`tests/`)

- **New `tests/scene/test_cloud_threshold.gd`:**
  - With step 3, the threshold starts at the base and rises by the step with each cloud formed.
  - A sculpture one part short of the old threshold doesn't become a cloud after another cloud forms, and
    its progress drops.
  - With step 0 the threshold never changes (the neutral setting).
- **Existing tests** that form more than one cloud set `cloud_threshold_step = 0`, so they keep testing
  what they test.
- `test_world_layout.gd` (the sandbox's threshold override) keeps passing: the sandbox scene's step stays 0.
- **Full suite** must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full test suite.
3. Commit (`feat(sculpture): ...`), build `eben-tinker` and launch it.
4. In the game, in EK Test: form a cloud (or press F9) and watch the testing HUD's *next cloud* go 25 → 28 → 31.

## Risks

- **Long sessions:** the world never resets and there's no cap or easing back, so a world running all day
  keeps getting harder (the 20th cloud needs 82 objects). Revisit after playtesting.
- **Players can't see the target:** only the testing HUD shows it.
