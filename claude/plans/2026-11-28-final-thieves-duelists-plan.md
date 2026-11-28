# Final EK build: Thieves + Duelists combined

Experimental EK test work on `tinker/pursuit-zurds`, not merged into `main`. Don't push until asked.

Status: approved and built 2026-11-28: Raiders removed `c0af38c`, attacks combined and blend switch removed `8612c72`. Not pushed.

## Context

After playtesting the three tougher-Zurd blends, the team likes **Thieves** and **Duelists**. They
want:
- one final build on the EK branch that combines both blends' Zurd behaviours
- the rest deleted: Raiders, the variant branches and builds, and the blend switch
- the `.md` docs kept as a record of what was tried

**Decisions (2026-11-28):**
- **Ship attacks:** a coin flip per attack between latching (Thieves) and charging (Duelists).
- **Branch:** carry forward on `tinker/pursuit-zurds`.
- **The blend switch** and the three EK Test buttons are removed. The combined behaviours are always
  on, still rising with the Threat Level.

## What the final build has

Everything rises with the Threat Level, with no change at Threat 0.

- **From Thieves:**
  - faster hunting: 30 to 45 m/s, and Pursuit Zurds 70 to 80 m/s
  - faster Hostile bites: 3 s to 1.75 s
  - **launch stealing**
- **From Duelists:**
  - **harder to drive off:** 3–5 swats, 1.2 s stuns, 12 s away
  - **dodging** swat volleys
  - **grudges:** driven-off Zurds come back Hostile and bring a packmate
- **Ship attacks, combined:**
  - A Hostile Zurd with nothing to eat that sees the ship rolls every 2 s, with a chance of the
    Threat factor.
  - On success it flips a coin (`latch_chance` 0.5).
  - **Latch:** it flies in, latches on, strains launch stamina at 8/s, bumps every 1.5 s, and lets go
    after 8 s.
  - **Charge:** it flies in, bumps once, and bounces back 60 m.
  - One shared cap: at most 3 Zurds attacking the ship at once, latched and charging together.
  - The cooldown after either kind is the one that kind has today: 12 s after a latch, 8 s after a
    charge.
- **Kept from today's EK build:** shedding sculptures, grazing, on-screen markers, trigger strafing,
  and everything else on the branch.
- **Removed (Raiders only):**
  - wider Grazer sight and pack hunting
  - pack raids
  - flanking

## Steps

1. **Clean tree:** run `git status` and check the tree is clean.
2. **Save this plan:**
   - as `claude/plans/2026-11-28-final-thieves-duelists-plan.md`
   - add a copy to the private plan log, with an index row
3. **Bring in the work:** on `tinker/pursuit-zurds`, fast-forward to `tinker/zurds-blends`.
   - That branch started from the head of `tinker/pursuit-zurds` and adds the two merges and the
     switch, so no merge commit is needed.
   - This brings in all the code, with the switch on top.
4. **Commit, "remove Raiders":**
   - **Code:**
     - the role's `full_threat_sight_radius` and `grazer.tres`'s value
     - the director's `full_threat_pack_hunt_radius`, `GrazerPack.raid` and `raiding`, and the raid
       functions
     - in `zurd.gd`: `join_raid` / `leave_raid` / `is_raiding` / `get_raid`, the raid branch in
       `_find_hostile_target`, the flanking exports, state and functions, and `_apply_threat_sight`
   - **Tests:** drop `tests/scene/test_zurd_raiders.gd`. Its A3 test also lives in
     `test_zurd_duelists.gd`.
5. **Commit, "remove the blend switch":**
   - **Code:**
     - delete `scripts/autoload/blends.gd` and its `project.godot` entry
     - `get_blend_factor(...)` and `_get_drive_off_factor()` go back to `get_threat_factor()`, in
       `zurd.gd` and `zurd_director.gd`
     - `SceneEntry.blend`, the `blend` argument in `main_menu.gd`, and the three menu entries in
       `main_menu.tscn`, which go back to the single EK Test entry
     - the HUD's blend label
   - **Tests:** the blend reset in `test_case.gd`, `tests/scene/test_blends.gd`, and the
     `Blends.set_blend` lines in the blend tests.
6. **Commit, "combine the ship attacks":**
   - `zurd.gd`: one roll replaces `_update_ship_attack` and `_update_charge`. On success it sets
     `_ship_attack` (latch) or `_charging` (charge) by `randf() < latch_chance`.
   - `zurd_director.gd`: `may_attack_ship()` replaces `may_latch` / `may_charge_ship`. It counts
     attacking, latched and charging Zurds against one `max_ship_attackers` (3). `max_latched` and
     `max_charging` go.
   - The existing `_process_ship_attack`, `_process_latched` and `_process_charge` are reused as
     they are.
   - **Tests:** merge `test_zurd_thieves.gd` and `test_zurd_duelists.gd` into
     `tests/scene/test_zurd_attacks.gd`, one file for the final behaviours. The latch tests set
     `latch_chance = 1`, the charge tests 0, and the cap test checks one shared cap with both kinds.
7. **Commit, "docs" (the record of what was tried):**
   - **`claude/ek_test_branch.md`:**
     - describes the final build
     - a new **"Tried and dropped (2026-11-28)"** section covers: the three variant branches, what
       Raiders did (pointing to the variants plan), the one-build menu switch, and why the team kept
       Thieves + Duelists
   - **Plans:** the existing plans stay in `claude/plans/` as the record: tougher-Zurd variants,
     detach / grazing / markers / strafe, and blend menu buttons. Each gets a status line saying what
     was kept or dropped.
   - **Private copies:** the plan-log copies get the same status, and `.claude/plan.md` gets the
     latest build.
8. **Delete the rest** (none of it is on GitHub):
   - **Local branches:** `tinker/zurds-raiders`, `tinker/zurds-duelists`, `tinker/zurds-blends`.
     The commits stay reachable from the reflog for a while.
   - **Build folders:** `ek-raiders-71033bd`, `ek-raiders-e53f328`, `ek-duelists-c4b8cc0`,
     `ek-duelists-8358b36`, `ek-blends-d215c00`.
   - **Kept:** their lines in `BUILDS.md`, as history, and the `ek-test-*` builds.
9. **Build and launch:**
   - run the full test suite
   - build `ek-test` from `tinker/pursuit-zurds`
   - launch it

## Verification

- **Suite:** the full test suite passes. The known flaky cloud-chase test passes on a rerun.
- **New checks** in `test_zurd_attacks.gd`:
  - with `latch_chance` 1 an attacking Zurd latches, and with 0 it charges
  - both kinds share the cap of 3
  - steal, dodge and grudge still work at Threat 5, and do nothing at Threat 0
- **Old features are gone:** a check that a Grazer's sight doesn't widen with the Threat (no Raiders
  left).
- **Menu:** the main-menu test shows a single EK Test entry again.
- **Playtest:** both latching (pulsing red, stamina filling) and charging (shove, bounce back) show up
  at high Threat.

## Risks

- **Touching freshly merged code:** removing Raiders touches merged code in `zurd.gd`. The full suite
  plus the targeted checks cover it.
- **Attacks may come thick:** two attack kinds sharing one cap of 3 may feel busier than either blend
  alone. `max_ship_attackers` and `latch_chance` are the knobs.
