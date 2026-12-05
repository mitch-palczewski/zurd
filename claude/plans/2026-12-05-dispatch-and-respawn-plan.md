# Dispatching Zurds, respawns and a growing cast: plan

Branch `eben/tinker` (local only, never pushed). Status: **approved 2026-12-05 (answers 1–13) and built.**

## Goal

Four playtest changes (2026-12-05):

1. **Dispatch:** three swats on any Zurd *dispatch* it. It goes into the same dazed drift and shrink-away
   a cloud's blast causes today (`Zurd.expel`), then despawns.
2. **Respawn:** each dispatched Zurd is replaced after a **45 s** cooldown.
3. **Where:** replacements spawn close to the ship, out of view. They **never** spawn in the players'
   view.
4. **A growing cast:** the number of Zurds grows with the clouds made, in proportion to the cloud
   threshold (below). The Difficulty setting keeps working.

## Today (for comparison)

- **Swats:**
  - A swat stuns a Zurd.
  - The last of its `drive_off_swats` *drives it off*: 1 for a timid Zurd, 2–4 by boldness, more with
    Threat, growth and Hard.
  - A driven-off Zurd flees 300 m, waits 20 s (12 s at Threat 5), and comes back with its count reset,
    sometimes Hostile with a grudge.
- **Hostile Zurds** calm once their anger has fallen below 0.3, after at least 10 s Hostile.
- **Nothing respawns** except after a cloud: missing Grazers return during the 30 s calm, and the cast
  is topped up when it ends.

## Changes

### 1. Dispatch replaces driving off (`zurd.gd`) — answers 1–4

- **Every Zurd takes 3 swats**, whatever its boldness, the Threat, its growth or the difficulty.
  - Any 3 swats that land count, with no reset over time.
  - The hit cooldown (0.4 s) still keeps one volley or ram from counting twice.
  - Ramming counts as a swat.
- **Swats 1 and 2:** stun, anger and knock back as today, and still add to the Threat (+8).
- **Swat 3:** a new `dispatch(from)`, which is `expel` with the swat's direction as the push.
  - The same knock, tumble, 8–12 s grey dazed drift, then shrink away and despawn.
  - It emits a new `EventBus.zurd_dispatched` and adds the old drive-off Threat (+12).
- **Removed:**
  - the flee / away / come-back cycle
  - grudges and `rally_packmate`
  - timid Zurds
  - `full_threat_bold_swats`, `growth_per_swat`, and the difficulty's `bold_swats_bonus`
- **Pursuit Zurds:** also dispatched by 3 swats. They aren't respawned, because the Threat's waves
  replace them.
- **Health bar:** shows 3 boxes.

### 1b. Hostile until dispatched or the wanted level clears (answer 3)

- **A Hostile Zurd stays Hostile** until it's dispatched, or until the Threat Level ("wanted level")
  has drained to 0 on its own.
  - Its anger no longer calms it.
  - When the level reaches 0, every Hostile Zurd calms, finishing what it's eating first, as today.
- **Turning Hostile is unchanged:** anger 0.55. Turning Hostile adds +5 to the Threat, so the level is
  never 0 while someone has just turned.
- **Easy:** the Threat tops out at level 3. It still drains to 0 when you stop provoking.
- See question 10 for what a cloud's blast does here.

### 2–3. Respawns (`zurd_director.gd`) — answers 5, 6

- **The queue:** the director keeps a **respawn queue**, one entry per dispatched Grazer or Shadow,
  each due **45 s** after the dispatch (`respawn_delay`).
- **Where (always, at any Threat):** 120–250 m from the ship, out of the camera's view
  (`find_hidden_spawn`).
  - If no try is out of view, it waits 1 s and tries again. It never falls back to a spot in view.
- **Grazers** join the **neighbour pack** (the one following the ship). See question 11.
- **Shadows** fly in to their spot by the ship.

### Cloud blast (answer 9)

- **Expelled Zurds keep their quicker return,** because the point is tension while you build:
  - Grazers come back from 5 s after the blast, one every 2 s.
  - The cast is topped up at the end of the 30 s calm.
- **No double spawns:** the top-up counts Zurds still in the 45 s queue as already on their way.
- See question 12 for where blast returns spawn.

### 4. The cast grows in proportion to the cloud threshold (answers 7, 8)

The threshold grows +3 per cloud from 25: **+12% of its starting value per cloud**. The cast grows the
same way:

> **Grazers = starting Grazers × (next cloud's threshold ÷ 25)**, rounded, **capped at 2× the starting
> Grazers** — the point where the threshold reaches 50.

Normal (12 Grazers + 2 Shadows):

| Clouds made | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 on |
|---|---|---|---|---|---|---|---|---|---|---|
| Next cloud needs | 25 | 28 | 31 | 34 | 37 | 40 | 43 | 46 | 49 | 52+ |
| Grazers | 12 | 13 | 15 | 16 | 18 | 19 | 21 | 22 | 24 | 24 (cap) |
| Whole cast | 14 | 15 | 17 | 18 | 20 | 21 | 23 | 24 | 26 | 26 |

- **About +1.5 Zurds per cloud**, ending at **26** (not 50). It's the same proportion the threshold
  rises by, and the cap falls where the threshold passes 50.
- **Difficulty:** each level keeps its own start (Easy 9, Normal 12, Hard 15) and doubles from there at
  most (Easy 18, Hard 30). Peaceful Zurds still never turn Hostile.
- **Shadows stay at 2.** Pursuit Zurds come on top, from the Threat.
- **New Grazers** join the smallest packs. Once packs average more than 5, a new pack starts on the
  disc, out of view.
- **When they arrive:** they come with the end-of-calm top-up, out of view.
- **Testing HUD:** shows `zurds 17/17` and the respawn queue (`respawning 2, next in 31 s`).

## Files to touch

- `scenes/characters/enemy/zurd.gd`: dispatch, removing the drive-off cycle and grudges, staying
  Hostile, and the health bar.
- `scenes/characters/enemy/zurd_director.gd`:
  - the respawn queue
  - calming every Hostile Zurd at Threat 0
  - the growing cast (`get_cast_grazer_count`, new packs)
  - the top-up counting queued respawns
- `scenes/characters/enemy/zurd_temperament.gd`: drop the timid and drive-off swat rules.
- `scripts/autoload/event_bus.gd`: `zurd_dispatched`.
- `scripts/difficulty/difficulty_level.gd`, `data/difficulty/*.tres`: drop `bold_swats_bonus`.
- `scenes/ui/hud/zurd_testing_hud.gd`: the cast and respawn lines.

## Tests

- **New `tests/scene/test_zurd_dispatch.gd`:**
  - Two swats stun a Zurd, and the third dispatches it: it's expelled, drifts, then despawns.
  - This holds for every role and boldness.
  - Hits inside the hit cooldown don't count, and ramming counts.
- **New `tests/scene/test_zurd_respawn.gd`:**
  - A dispatched Grazer or Shadow is replaced after 45 s and not before.
  - The replacement spawns within range of the ship, outside the camera's view.
  - A Grazer joins the neighbour pack.
  - Pursuit Zurds aren't queued.
  - A cloud's top-up doesn't double-spawn queued ones.
- **Staying Hostile:**
  - A Hostile Zurd whose anger falls stays Hostile while the Threat is above 0.
  - It calms when the Threat drains to 0.
- **Cast growth:**
  - The Grazer target follows the table above and stops at 2× the starting Grazers.
  - The difficulty's start still applies.
  - A new pack is added past 5 per pack.
- **Existing tests:** many (about 50 checks in 10 files) test driving off, coming back, grudges and
  calming. They're rewritten for these rules, or removed where a rule is gone.
- **Full suite** must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit, build `eben-tinker` and launch.
4. In EK Test:
   - Swat any Zurd 3 times: it's dispatched with the blast's drift.
   - Its replacement turns up 45 s later near you, never on screen.
   - A Hostile Zurd stays red until dispatched or until the Threat drains.
   - The testing HUD's cast count follows the table as clouds form.

## Risks

- **Hostile Zurds pile up:** they no longer cool off on their own, so at high Threat they stay
  dangerous longer. That's intended, but it may feel relentless. The Threat drain (2/s after 10 s
  quiet) is the release valve.
- **Easier to remove:** fixed 3 swats is fewer than bold Zurds take at high Threat today (up to 5).
- **Grazers bunch up near the ship:** every respawned Grazer joins the neighbour pack, so it can grow
  large near the ship while far packs shrink (question 11).
- **Big test rewrite:** the drive-off and calming rules are tested widely.

## Answers to the follow-ups (2026-12-05)

10. Yes: a cloud's blast resets the Threat to 0 and calms every Hostile Zurd left (`calm_hostiles`).
11. Yes: the neighbour pack takes respawned and returning Grazers up to 6 (`neighbour_pack_cap`). Past
    that they join the pack with the fewest members, so new packs fill up.
12. Yes: Grazers returning during the calm after a blast also spawn near the ship
    (`pursuit_spawn_distance`), out of view, and join the neighbour pack.
13. Yes: about +1.5 Zurds per cloud (`cast_growth_per_cloud = 0.12` in `game_systems.tscn`), capped at
    double the starting Grazers (`cast_growth_max = 2`).

## As built

- `drive_off_swats` became the export `Zurd.dispatch_swats` (3). The `zurd_driven_off` signal became
  `zurd_dispatched`, and `ZurdThreat.driven_off_score` became `dispatch_score`.
- Removed: timid Zurds, the drive-off flee, away and come-back cycle, grudges, `rally_packmate`,
  `ZurdTemperament.get_drive_off_swats` and `is_timid`, the Threat-scaled swat and away times, and
  `DifficultyLevel.bold_swats_bonus`.
- Without a Threat Level (level 0), a Hostile Zurd still calms by the old anger rule.
- Tests: new `test_zurd_respawn.gd` (8 tests). Dispatch, staying-Hostile and calming tests were added
  to `test_zurds.gd` and `test_zurd_attacks.gd`. The drive-off, grudge and retreat tests were rewritten
  or removed. The full suite passes: 307 tests.