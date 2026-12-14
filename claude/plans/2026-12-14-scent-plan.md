# Scent: building and launching get noticed

**Status:** built 2026-12-14. Approved with answers: 1 all three, 2 building always smells, 3 lure stages creep earlier (0.4, 0.35, 0.3), 4 a join counts as much as a launch. Tuned while building: see "As built".

## Goal

Playtest after the danger floor (`2026-12-14-difficulty-floor`): the player made two clouds quickly. No
Zurd harassed them, and the wanted level never rose. Launching, building a sculpture and swatting should
work like blood in the water: Zurds notice, and someone comes.

### Why it happens (measured)

A headless probe ran `zurd_world01` with its cast and launched the way a player builds: bursts of 4
launches 0.8 s apart, then a 12 s pause.

| Launches | Wanted score | Level |
|---|---|---|
| 4 | 6.0 | 0 |
| 24 | 7.8 | 0 |
| 48 | 10.0 | 0 (level 1 needs 15) |

- **The Zurds did notice.** Both Shadows saw every launch, and a calm Grazer pack drifted in toward the
  loose objects.
- **The score forgets.** A seen launch adds only `launch_score` 1.5. After `quiet_time` (10 s) the score
  drains at `decay_rate` 2/s, so each 12 s pause erases almost a whole burst: a net gain of about 0.4 per
  burst.
- **Building adds nothing.** Objects joining a sculpture don't count. The lure only starts at 80% of the
  way to a cloud, and its arrival adds 4.
- **Calm Zurds are harmless.** At level 0 the pack only grazes objects that have been loose for 20 s.

A steady stream of launches with no pauses does reach level 2 (an earlier probe), which is why the
problem was missed.

## Target: the first cloud, built in bursts

| Point in the first cloud | Level | What it adds |
|---|---|---|
| Around 10–12 launches | 1 | Zurds hunt objects |
| Around 25 launches | 2 | Zurds steal launches |
| Near the end, as the lured pack arrives | 3 | Charges at the ship |

A finished cloud still resets the level to 0 for the calm. After that, the danger floor keeps each later
stretch harder.

## Changes

1. **The score lingers** (`scenes/characters/enemy/zurd_threat.gd`):
   - `quiet_time` 10 → **30 s**;
   - `decay_rate` 2 → **1 per second**.

   The 3 s `drop_hold` is unchanged.
2. **Activity smells** (`zurd_threat.gd`, `zurd_director.gd`):
   - **Launches:** `launch_score` 1.5 → **2.0**, still only when a Zurd sees the ship (question 2).
   - **Building:** a new `join_score` (**1.0**). The director listens to `EventBus.launched_object_joined`
     (it fires each time one of the players' objects fuses onto a sculpture or combines with a piece of it)
     and provokes by `join_score`.
   - **Same rules as other provocations:** this goes through `_provoke`, so the calm after a blast and
     Peaceful still hold it, and the difficulty's `threat_gain` scales it.
   - **Swats:** `stun_score` 5 and `dispatch_score` 3 are unchanged.
3. **Someone comes early** (`zurd_director.gd`, `lure_start_stages`): the first stage lures from **40%** of
   the way to a cloud (was 80%).
   - **Later stages:** they now start at 65% and 50%, later than 40% (see question 3). Proposed: **0.4,
     0.35, 0.3**.
   - **Unchanged:** arrival times (25, 18, 12 s) and arrival scores (4, 7, 12).

### Rough numbers, bursts as in the probe

Each burst of 4 launches adds 8 from launches. About 2–3 of them join the sculpture, adding 2–3 more.
That's about 10 per burst, with no loss in a 12 s pause.

| Score | Level | When |
|---|---|---|
| 15 | 1 | after about 2 bursts |
| 35 | 2 | after about 4 |
| 60 | 3 | after about 6 bursts, or sooner once the lured pack arrives |

These are estimates, checked by re-running the probe (see Verification), not by tests.

## Files

- `scenes/characters/enemy/zurd_threat.gd`: the numbers and `join_score`.
- `scenes/characters/enemy/zurd_director.gd`: the join listener and the lure stages.
- `CLAUDE.md`: the wanted-level and lure lines.
- Tests (below).

## Tests (rules, not tuning)

- **Unit** (`tests/unit/test_zurd_threat.gd`): a provocation within `quiet_time` keeps the score. This
  already exists; it only needs checking against the new number.
- **Building raises the wanted score** (`tests/scene/test_zurd_pursuit.gd` or a new
  `test_scent.gd`):
  - a launched object joining a sculpture raises it by `join_score`;
  - a non-launched object joining doesn't;
  - neither counts during the blast's calm.
- **Lure stages:** each later stage lures no later than the one before (`lure_start_stages` never rises).
- **Existing tests:** some tests count on the old `quiet_time` or lure start (the lure tests, the Threat
  drain tests). They'll be updated to read the values rather than assume them.

## Verification

1. Run the full suite.
2. Re-run the burst probe (a throwaway test, deleted afterwards): level 1 should come by about 12
   launches, and level 2 by about 25.
3. Build and launch: play one cloud in bursts and watch the pips and the testing HUD.

## Risks

- **Too hot:** steady launching now reaches level 2 in about 18 launches (was about 26). If the first cloud
  turns into a fight, lower `launch_score` back to 1.5 first.
- **Lingering:** with 30 s quiet, the level stays up longer after you stop. Swatting a Zurd keeps it up
  even longer, which makes fighting back cost more.
- **Big objects join many times:** each `launched_object_joined` counts once per join, not per part, so
  big objects add no more than small ones.

## Open questions

1. Build all three changes together, or start with only some (for example the lingering score alone)?
2. Should building always smell, even when no Zurd can see it? (Proposed: always. The sculpture itself is
   the scent.) Launches would still need a Zurd to see them.
3. The lure stages: **0.4, 0.35, 0.3** (each later stage a little earlier), or keep the later stages as they
   are (0.65, 0.5), which would make later clouds lure *later* than the first?
4. Is `join_score` 1.0 right as a starting point, or should building count as much as a launch (2.0)?

## Answers

1. All three together.
2. Building always smells, seen or not.
3. Difficulty should creep up, not down: the lure starts creep earlier with each stage, **0.4, 0.35, 0.3**.
4. A join counts as much as a launch.

## As built

- **Score per launch and per join:** the first probe with `launch_score` 2 and `join_score` 2 was about
  twice as hot as the target. Launches fired close together fuse with each other in mid-air, so almost
  every launch also counted as a join, giving 4 a launch: level 1 after 4 launches, level 3 by 20. Both
  were halved to **1.0**, keeping answer 4 (a join counts as much as a launch).
- **Probe again** (bursts of 4 launches, 12 s pauses, no sculpture to aim at):

  | Launches | Wanted score | Level |
  |---|---|---|
  | 4 | 4 | 0 |
  | 8 | 10 | 0 |
  | 12 | 20 | 1 |
  | 20 | 33 | 1 |
  | 24 | 38 | 2 |
  | 32 | 48 | 2 |

  That's level 1 at about 12 launches and level 2 at about 24, as in the target. Level 3 comes with more
  launches, or once the lured pack arrives.
- `quiet_time` 30, `decay_rate` 1 as planned.
- **Tests:**
  - **Unit:** the 12 s pause keeps the score.
  - **Scene** (`test_zurd_pursuit.gd`): a join adds `join_score` with no Zurd around, every join adds,
    and none count during the blast's calm.
  - **Lure ramp** (`test_sculpture_lure.gd`): now a rule. The first stage lures before 50%, each later
    stage no later than the one before, and a sculpture between the first and last stages' starts lures
    only at the later stage.
