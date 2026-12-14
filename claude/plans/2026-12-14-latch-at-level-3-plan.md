# Latching from wanted level 3

**Status:** built 2026-12-14. Approved: 1 yes (latching from level 3), 2 yes (clouds 1–2 stay latch-free, as estimated).

## Goal

Playtest after `2026-12-14-more-latches`: a run of 7 clouds without a single latch. The difficulty curve
feels right; latching is still missing. A latch is the only way to lose a run, so it should show up during
a run, without being constant.

## Why it happens (estimated)

Latching unlocks at wanted level **4**, a score of **90**. While the players build, each launch scores
about 2: 1 for a seen launch plus 1 when it joins the sculpture (the scent plan). Every cloud's blast
drops the score to 0; after the calm, it returns to the floor. Each cloud needs 3 more parts than the last
(25 for the first).

| Cloud | Floor score at start | Launches for it | Score when it forms | Highest level |
|---|---|---|---|---|
| 1 | 0 | ~25 | ~50 | 2 |
| 2 | 0 | ~28 | ~56 | 2 |
| 3 | 15 | ~31 | ~77 | 3 |
| 4 | 15 | ~34 | ~83 | 3 |
| 5 | 35 | ~37 | ~109 | 4, for the last ~10 launches |
| 6 | 35 | ~40 | ~115 | 4, for the last ~12 launches |
| 7 | 60 | ~43 | ~146 | 4 then 5, for the last ~15 launches |

Lure arrivals and swats add a little; pauses longer than 30 s take some away.

**Result:** level 4 appears only near the end of clouds 5–7, for perhaps 30–60 s each, and the cloud's
blast then clears it.

**Why nobody latched in that time:**
- A Shadow tries a latch roughly once every 25 s even with food around, and at level 4 only one Zurd may
  latch at a time.
- A dash blocks attacks for 12 s.
- The cloud's blast ends the window.

So a run of 7 clouds without a latch fits the numbers. This is arithmetic from the tuning, not a measured
run. The testing HUD's threat line shows the level reached, which would confirm it in play.

## Changes (proposed)

1. **Latching unlocks at level 3** (`ZurdThreat.latch_level` 4 → **3**). Level 3 already brings charges
   and Pursuit Zurds.
2. **Caps:**
   - **Latchers** (`latcher_caps`): 0, 0, 0, **1, 1**, 9. One at a time at levels 3 and 4; a crowd only at 5.
   - **Ship attackers at once** (`ship_attacker_caps`): 0, 0, 0, **2**, 3, 6. Level 3 goes from 1 to 2, so a
     latch and a charge can happen together.
3. **Shadows' food skip** (`ship_over_food_chance`, 25% every 2 s) follows the latch level, so it starts at
   3 too. No code change: it already reads `can_latch`.
4. **Drain:** unchanged in code. Below the top level a latched Zurd eats every `slow_drain_time` (5 s), so
   levels 3 and 4 both drain slowly; level 5 drains every 3 s.

### Expected result (from the same table)

| Clouds | Latching |
|---|---|
| 1–2 | none: the level tops out at 2 |
| 3–4 | possible near the end of each, once the score passes 60 |
| 5–6 | possible for most of the cloud |
| 7 and later | from the start (the floor is level 3) |

Latching would then be an occasional threat from the middle of the run on, rising with it.

## Files

- `scenes/characters/enemy/zurd_threat.gd`: `latch_level`, `latcher_caps`, `ship_attacker_caps`.
- `scenes/ui/hud/zurd_testing_hud.gd`: the unlocks line, if it names levels (check).
- `CLAUDE.md`: the wanted-level ladder (1 hunt, 2 steal, 3 charge, Pursuit Zurds and latch, 4 more
  attackers, 5 full speed).

## Tests

- **The ladder** (`tests/unit/test_zurd_threat.gd`): the expected table changes so level 3 can latch.
- **Level 3 unlocks charges and latching** (`test_zurd_attacks.gd`): the old test
  `test_level_3_unlocks_charges_and_level_4_latching` becomes this.
- **One latcher at level 3:** the level-4 latcher test moves to the latch level.
- **Slower drain below the top level:** level 3 drains at `slow_drain_time`, like 4 (`test_arsenal_drain.gd`).
- **Food comes first below the latch level** (the food-skip test): that's level 2 now, not 3.

## Verification

1. Run the full suite.
2. Build and launch.
3. Playtest a run: watch for latches from about the third cloud.

## Risks

- **Late runs:** from cloud 7, with the floor at 3, a latch can come at any time. One at a time, the slow
  drain and the 9 s cooldown keep it occasional; if not, raise `threat_floor_clouds` or lower
  `ship_over_food_chance`.
- **The ladder changes:** this changes the wanted-level ladder the team's design doc describes (latching
  at 4). It's a tinker-branch change, and the plan notes it for the comparison meeting.

## Open questions

1. Latching from level 3? The alternative keeps it at 4 and makes 4 easier to reach (its score 90 → about
   70), which shifts every later level's tuning too.
2. Should clouds 1–2 stay latch-free (as estimated), or should a latch be possible from the first cloud?

## As built

As proposed: `latch_level` 3, `latcher_caps` 0, 0, 0, 1, 1, 9, `ship_attacker_caps` 0, 0, 0, 2, 3, 6.

Tests:
- **The ladder:** level 3 latches.
- **Charges and latching at 3:** the level-3 test now checks both, one latcher at a time, and no ship attack
  at level 2.
- **Moved to the latch level:** the one-latcher test, the Shadow food-skip test and its food-first-below
  counterpart now read `latch_level` instead of naming a level.
- **Drain:** the latch level drains at `slow_drain_time`.
- **Drain switched off:** the level-3 test runs without the arsenal drain, against the headless renderer's
  intermittent error.

All 406 tests pass.
