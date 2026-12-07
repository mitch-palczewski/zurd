# Slower Pursuit refills at high Threat

Branch `eben/tinker` (local only). Status: **built** (2026-12-07; open questions answered with the defaults: Threat 4 and 3 eased too, 18 s wait, on every difficulty).

## Goal

At Threat 5, Pursuit Zurds come back too quickly after you dispatch them. The cause:
- **The wave clock keeps running while the cap is full.** At Threat 5, a wave of 2 is due every 13 s, so
  a dispatched pursuer is replaced within 0–13 s, often in pairs.
- **Fighting keeps the Threat pinned at 5.** Stuns add 8 and a dispatch adds 12.

The user chose:
- **A:** dispatching a Pursuit Zurd buys a guaranteed breather.
- **B:** the top levels send their pursuers one at a time and less often.

The cap of 4 at Threat 5 stays, so max Threat still means 4 pursuers. They build up rather than
refill at once. Scores (option C) are unchanged.

## Changes

1. **A: a wait after a dispatch** (`scenes/characters/enemy/zurd_director.gd`)
   - **New export:** `pursuit_dispatch_wait` = 18.0 s.
   - **Starting it:** when a Pursuit Zurd is dispatched (`_on_zurd_dispatched`), a new timer
     `_dispatch_wait_left` is set to `pursuit_dispatch_wait`. Each further dispatch restarts it.
   - **What it holds back:** `_update_threat` sends no wave while it is above 0. The wave clock still
     counts down meanwhile, so the next wave comes when both are done.
   - **Why a separate timer:** the dispatch's +12 can raise the level, which pulls the next wave
     forward to 2 s (`pursuit_first_wave_delay`). A separate timer keeps that from cancelling the
     breather.
   - **Reset:** it is cleared when the Threat drops to 0 and by `cloud_blast()`, like the wave clock.
   - **Not affected:** Grazers and Shadows (still the flat 45 s `respawn_delay`), and sending pursuers
     away when the level falls.
2. **B: gentler top levels** (`scenes/characters/enemy/zurd_threat.gd`). Proposed (see question 1):

   | Level | 1 | 2 | 3 | 4 | 5 |
   |---|---|---|---|---|---|
   | cap (unchanged) | 1 | 1 | 2 | 3 | 4 |
   | wave size (was) | 1 | 1 | 1 | 2 | 2 |
   | wave size (new) | 1 | 1 | 1 | **1** | **1** |
   | interval (was) | 30 | 25 | 20 | 16 | 13 |
   | interval (new) | 30 | 25 | **21** | **18** | **16** |

   - At Threat 5 a refill then takes 16 s per Zurd, and at least 18 s after a dispatch.
   - Filling all 4 slots from empty takes about 48 s, where it took about 13 s.
   - Hard's extra pursuer per level is unchanged.
   - Level 3 moves from 20 to 21 s only to keep the tested rule that each level sends waves more often
     than the one below.
3. **Docs:**
   - Repo `CLAUDE.md`'s Threat Level paragraph: add the dispatch wait.
   - Private `.claude/zurd-spawning-and-dispatch.md`.
   - The plan-log copy and its index row.

## Tests

- **`tests/scene/test_zurd_pursuit.gd`**, a new test, `test_dispatching_a_pursuit_zurd_holds_back_the_next_wave`:
  - Set a short wave interval and a short dispatch wait, with a level that allows 1.
  - Dispatch the pursuer: no new one comes before the wait is up, even though the wave clock is due.
  - A new one comes after the wait.
- **`tests/unit/test_zurd_threat.gd`:** `test_higher_levels_send_more` still holds unchanged. Waves are
  never smaller at a higher level, and are strictly more frequent.
- The full suite must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Write the new test and run the full suite.
3. Commit, build `eben-tinker` and launch.
4. Playtest at max Threat: after you dispatch a pursuer, there should be a clear gap before the next
   one. Pursuers should arrive one at a time.

## Risks

- **Max Threat may feel too easy** now that the burst is gone. All the numbers are exports or arrays,
  so they're easy to tune back.
- **The rule doesn't change:** the Threat still stays at 5 while you fight. If it still feels
  relentless, option C (lower stun/dispatch scores) is the next lever.

## Open questions

1. **Threat 4 and 3:** OK to ease them too (Threat 4 waves of 1 every 18 s instead of 2 every 16 s, and
   Threat 3 every 21 s instead of 20)? This is needed to keep the "each level sends more" rule. The
   alternative is to drop that rule's "more often" part and change only Threat 5.
2. **Dispatch wait of 18 s:** about right, or longer?
3. **Does the wait apply on every difficulty**, including Hard? Proposed: yes. Difficulty doesn't touch
   it.
