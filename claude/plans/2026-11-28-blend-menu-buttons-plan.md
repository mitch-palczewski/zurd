# One build with main-menu buttons for the three Zurd blends

Experimental EK test work, not merged into `main`. **Don't push** (user, 2026-11-28).

Status: approved 2026-11-28 (all proposals accepted).

## Context

The three tougher-Zurd blends live on three branches with three builds:

| Blend | Branch |
|---|---|
| Thieves | `tinker/pursuit-zurds` |
| Raiders | `tinker/zurds-raiders` |
| Duelists | `tinker/zurds-duelists` |

The user wants one build whose main menu has a button per blend. That way a playtest can switch
blends without swapping builds.

## Approach (proposals; see Questions)

1. **A new branch** `tinker/zurds-blends`, from `tinker/pursuit-zurds`.
   - Merge `tinker/zurds-raiders` and `tinker/zurds-duelists` into it.
   - The three existing branches stay as they are.
   - The merge conflicts are expected in `zurd.gd`, `zurd_director.gd` and
     `player_flight_controller.gd`. The Raiders and Duelists A3 commits are the same change, so
     that part merges cleanly.
2. **A switch for each blend.**
   - A small `ZurdBlend` resource or autoload holds the chosen blend: Thieves, Raiders or Duelists.
     Proposed: an autoload, `Blends`.
   - Every blend option checks it:
     - **Thieves:** faster hunting and bites, stealing, latching.
     - **Raiders:** harder to drive off, wider interest, raids, flanking.
     - **Duelists:** harder to drive off, charging, dodging, grudges.
   - An option that isn't in the chosen blend behaves as it did before the blends.
   - Latching (Thieves) and charging (Duelists) never both run.
3. **The main menu:** the single *EK Test* button becomes three: *EK Test — Thieves*, *EK Test —
   Raiders* and *EK Test — Duelists*. Each sets the blend, then loads the same world.
   - `SceneEntry` gains a `blend` field.
   - Proposed: no fourth "no blend" button.
4. **Seeing which blend is on:** the testing HUD in the corner shows the blend's name.
5. **One build,** `ek-blends`.

## Files

- the merged files above
- a new `scripts/autoload/blends.gd` (registered in `project.godot`)
- `scenes/ui/menus/scene_entry.gd`, `main_menu.gd` and `main_menu.tscn`
- `scenes/ui/hud/zurd_testing_hud.gd`
- `claude/ek_test_branch.md` and `ek_test_controls.md`

## Tests

- Each blend's test file sets its blend before its tests: `test_zurd_thieves`, `test_zurd_raiders`,
  `test_zurd_duelists`.
- A new check for each blend: with a different blend chosen, that blend's options stay off. For
  example, with Raiders on, a Hostile Zurd doesn't steal launches or latch.
- The menu test: three EK Test buttons, each setting its blend.
- The full suite passes.

## Risks

- **A heavy merge:** the three branches each changed `zurd.gd`'s main loop. The merge needs care, and
  the switches must leave each blend exactly as it plays in its own build.
- **Tests leaking a blend:** a blend left set from one test could leak into another, so the test
  runner resets it.

## Questions (answered 2026-11-28: yes to all)

1. Should this be a new branch that merges the three, keeping the three branches as they are?
2. Should the one *EK Test* button become three (*Thieves*, *Raiders*, *Duelists*)? Or should there
   also be a fourth with no blend?
3. One blend at a time? Or should blends be combinable, for example with check boxes?
4. Should the testing HUD show which blend is on?
5. Is the build name `ek-blends` OK?

## Outcome (2026-11-28)

- **Dropped:** the team settled on one combination (Thieves + Duelists), so the `Blends` switch and the three EK Test buttons were removed.
- **Deleted:** the `tinker/zurds-blends` branch and the `ek-blends` build. Its merged code was the starting point for the final build.
