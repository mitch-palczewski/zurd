# Shorter calm after a cloud's blast, and Shadows back during it

Branch `eben/tinker` (local only, never pushed). Date: 2026-12-06.

## Goal

**Playtest:** after a cloud forms, the Zurds take too long to start paying attention again.

**Causes:**
- **The calm is long:** a cloud's blast starts a 30 s calm. The Threat is frozen at 0, so there are no
  ship attacks, steals or Pursuit waves.
- **Shadows stay away:** blasted Shadows don't come back until the calm ends. Shadows are the Zurds that
  sit in the players' view and react most to launches.

**What we want:** the blast stays a short reward, but tension returns while the players build the next
cloud.

## Changes

1. **Shorter calm:** `ZurdDirector.blast_calm_time` goes from 30 s to **10 s**.
2. **Shadows return during the calm:**
   - **New setting:** `shadow_return_delay` (default **5 s**) in the *Cloud Blast* group.
   - **Who comes back:** once the delay has passed, each missing Shadow spawns, one every
     `grazer_return_interval` (2 s). A Shadow is missing when the live Shadows plus the Shadows waiting
     to respawn are fewer than `shadow_count`.
   - **Where it spawns:** at `find_pursuit_spawn()`, near the ship and never in view, like the
     returning Grazers. `spawn_zurd` already starts its cruise height and gives it a bearing.
   - **Sharing the timer:** `_return_grazers` becomes `_return_missing` and handles both roles, each with
     its own delay.
   - **What comes back:** a returning Zurd is a fresh one, calm, with zero anger.
   - **Nothing changes once the calm ends:** the top-up still fills in anything missing.
3. **Docs:** the repo's `CLAUDE.md` *Cloud blast* paragraph (30 s, the Shadows), and the private
   `.claude/zurd-spawning-and-dispatch.md`.

## Files

- `scenes/characters/enemy/zurd_director.gd`
- `tests/scene/test_cloud_blast.gd`
- `CLAUDE.md`
- The private doc

## Tests

`test_cloud_blast.gd`, in the test of what returns during the calm:
- **What changes:** the check "the Shadow still waits for the calm to end" becomes "a missing Shadow
  returns after `shadow_return_delay`, out of view, while the calm is still on".
- **Also checked:** no more Shadows than `shadow_count`.

The full suite must pass.

## Verification

1. Run the full suite.
2. Commit, build `eben-tinker` and launch.
3. Form a cloud with F9 near Zurds:
   - Shadows reappear around the ship after about 5 s, never popping into view.
   - Launches can raise the Threat again after 10 s.

## Risks

- **Shorter breather:** 10 s is less of a reward. Both numbers are easy to tune.
- **Threat stays at 0 for a while:** Shadows that return during the calm can get angry and turn Hostile,
  but the Threat stays at 0 until the calm ends. That's intended: there are no new threats, only
  attention.

## Status

Built 2026-12-06 as planned. Full suite: 309 tests pass.
