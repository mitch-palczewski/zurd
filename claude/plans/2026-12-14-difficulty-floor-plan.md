# Difficulty floor and gentler ladder

**Status:** built 2026-12-14 (approved in chat: "lets try a and b together. build it").

## Goal

Playtest: four clouds with little harassment. The difficulty felt both *absent* (a careful player stays
at wanted level 0, and every cloud's blast resets the level to 0) and *too severe* when it came (level 3
brought charges, two attackers and Pursuit Zurds at once; level 4 brought latching, five attackers and
the arsenal drain, which can end the run).

## A. A danger floor that rises with the clouds made

- `ZurdThreat.floor_level`: the score never drains below `level_scores[floor_level]`, and `update` raises
  it there. `reset()` (a cloud's blast) still drops it to 0. The difficulty's `max_level` still caps it
  (Peaceful stays at 0, Easy at most 3).
- `ZurdDirector.threat_floor_clouds` (`[2, 4, 6]`): the floor is how many of these the clouds made has
  reached, giving 0–1 clouds → 0, 2–3 → 1, 4–5 → 2, 6+ → 3. `get_threat_floor()`. It's set as each cloud
  forms and when the threat starts.
- The blast keeps its breather: the level is 0 through the 10 s calm (which skips threat updates), then the
  floor comes back.
- The testing HUD's threat line shows `floor N`.

## B. Gentler steps between levels

- `ship_attacker_caps`: 0, 0, 0, **1, 3, 6** (was 2, 5, 9).
- New `latcher_caps` (0, 0, 0, 0, **1**, 9): `may_latch` also needs `get_latcher_count()` (latched or flying
  in to latch) below it, so level 4 has one latcher at a time.
- `ArsenalDrain.slow_drain_time` (5 s) below the top level; `drain_time` (3 s) only at level 5. The drain now
  counts progress per Zurd (`delta / drain time`), so a level change mid-latch doesn't eat twice at once.

## Tests

- Unit (`test_zurd_threat.gd`): the floor holds the score and level, a reset still drops to 0 and the next
  update returns to the floor, `max_level` caps it; latchers only once latching is unlocked, one at the
  latch level, more at the top.
- Scene: the floor follows the clouds made, 0 through the blast's calm, back after it, never drained below
  (`test_cloud_blast.gd`); at level 4 never more than one latcher (`test_zurd_attacks.gd`); level 4 drains at
  `slow_drain_time`, level 5 at `drain_time` (`test_arsenal_drain.gd`).
- Updated: level 3's attacker cap is 1; the top latcher cap fits the nine latch spots.

## Risks

- Floor 3 at six clouds means Pursuit Zurds and charges for the rest of the run: watch whether that's too
  much, and tune `threat_floor_clouds`.
- A floor of 1 or more keeps every Zurd Hostile, including grazing packs (they hunt objects, not graze).
