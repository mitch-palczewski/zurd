# Gentle cloud blast plan

Status: approved 2026-11-24 with the decisions at the end, which override the proposal where they
differ. Branch: `tinker/pursuit-zurds` (the experimental EK test build, not merged into `main`).
Builds on `2026-11-23-cloud-blast-plan.md`.

## Goal

Act on the playtest of build `61f40af`. Today a new cloud throws every Zurd away at 150 m/s, and each
one vanishes the moment it leaves the view (those already out of view vanish at once). It reads as the
Zurds being deleted. Instead:

1. The blast knocks Zurds back the way a swat does: thrown, tumbling and dazed.
2. They then drift away slowly, still spinning, and leave the view one by one.
3. They despawn gradually, never in a visible pop.
4. The Threat Level still resets, and the 30 s calm and fresh cast stay as they are.

## How it works today

- `Zurd.expel` sets a 150 m/s velocity, turns off its collisions, and `_process_expelled` moves it in a
  straight line and calls `queue_free` once it is out of view or 900 m away.
- A swat (`_stun` / `_knock_back`) throws a Zurd at 120 m/s, which eases to a stop in about 1.5 s
  (roughly 35 m), while it tumbles and the tumble slows down. This is the "dazed" look to reuse.

## Proposed behavior

1. **Knocked (about 1.5 s):** the same throw as a swat, away from the ship and a little up. It tumbles
   and slows, and it bounces off scenery like a swatted Zurd instead of passing through it.
2. **Dazed drift:** it then drifts away from the ship at about 12 m/s, spinning lazily around a slowly
   wandering axis and bobbing. It doesn't eat, notice mess or turn Hostile, and the director no longer
   counts it (as today).
3. **Despawn:** once it is out of view, it despawns after a random 0.5 to 3 s, so they leave one at a
   time. A Zurd that is still in view after 20 s shrinks away over 1 s, then despawns. Zurds that were
   already out of view at the blast are knocked and drift too, so a quick turn of the camera still
   shows them spinning off.

The placeholder white shockwave stays.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/enemy/zurd.gd` | `expel` reuses the swat throw; new dazed drift, staggered despawn and in-view shrink; new exports for drift speed, spin, despawn delay and in-view time |
| `scenes/characters/enemy/zurd_director.gd` | Passes the new settings in place of `blast_speed` and `blast_despawn_distance` |
| `tests/scene/test_cloud_blast.gd` | Updated despawn tests |

## Steps

1. Confirm the tree is clean apart from this plan.
2. Rework `expel` and `_process_expelled` into knocked, drifting and despawning.
3. Update the director's settings.
4. Update the tests, run the full suite, commit to the tinker branch and export a build.

## Tests

- A thrown Zurd is moving away from the ship and tumbling, and is still there 1 s after the blast.
- After its knock, it drifts slowly away from the ship, well below the throw speed.
- Out of view, it despawns only after its delay, not on the same frame.
- In view, it still despawns by the in-view time limit.
- Threat still resets, and the calm and fresh cast tests stay as they are.

## Risks

- **Stuck behind scenery:** a Zurd knocked into a wall could stay in view. The 20 s limit covers it.
- **Overlap with the fresh cast:** drifting Zurds are gone before the 30 s calm ends, since the
  in-view limit is 20 s.

## Verification

The full test suite passes. How it looks needs your playtest.

## Open questions

1. Is "how it was before" the swat knockback (thrown about 35 m, tumbling, dazed for 1.5 s)?
   **Recommended: yes.** Alternative: the older cloud-chase bounce, a short hop while spinning in place.
2. Drift speed about 12 m/s with a lazy spin? **Recommended: yes.**
3. Out of view, despawn after a random 0.5 to 3 s, and in view, shrink away after 20 s?
   **Recommended: yes.**
4. Should the blast still reach every Zurd in the world? **Recommended: yes**, as decided for the
   first blast. Alternative: only Zurds within about 300 m of the ship, leaving distant ones alone.
5. Should knocked Zurds bounce off scenery like swatted ones? **Recommended: yes.** Alternative: pass
   through everything, as today.

## Decisions (approved 2026-11-24)

1. Yes: the swat knockback.
2. Yes: about 12 m/s drift with a lazy spin.
3. Yes: out of view, despawn after a random 0.5 to 3 s; in view, shrink away after 20 s.
4. **Only Zurds within about 300 m of the ship** are blasted (a `blast_radius` setting). Distant Zurds
   are left alone and keep doing what they were doing.
5. Yes: knocked Zurds bounce off scenery.
6. (Follows from 4.) After the calm, the cast is **topped up** instead of replaced: only enough Zurds
   spawn to bring each role back to its starting count (Grazers, Sentinels, Shadows), all out of view.
   New Grazers join the packs with the fewest members; the packs themselves stay.

Tests added for 4 and 6: a Zurd beyond the radius is untouched; after the calm the counts return to the
starting ones without adding to the survivors.
