# A gentler sculpture lure that ramps up with the clouds made

Branch `EK_Test_Rogue_1.2` (local only). Status: **built 2026-12-13.**

## Goal

The sculpture lure (plan 2026-12-13-sculpture-lure) brought the Zurds in, but the difficulty jumps too
fast. There were two causes:
- **Arrival:** a lured pack's arrival set the wanted level straight to 1, turning every Zurd in the
  world Hostile at once.
- **Timing:** the pack arrived within 12 s, at half-way, and then saw every launch.

## Changes

1. **Arrival nudges, not sets.** A lured pack's arrival adds a score bump to the wanted level (through
   the usual provoke, so the post-blast calm and Peaceful still hold it) instead of raising it to 1.
   The players' next launches in front of the pack are what tip it.
2. **The lure ramps with the clouds made** (`ZurdDirector.clouds_made`):

   | Clouds made | Lures from | Arrives within | Arrival adds |
   |---|---|---|---|
   | 0–1 | 80% | 25 s | +4 |
   | 2–3 | 65% | 18 s | +7 |
   | 4+ | 50% | 12 s | +12 |

   - The table lives in exports on the director's *Sculpture Lure* group, so it can be tuned in the
     editor:
     - `lure_stage_clouds` [0, 2, 4];
     - `lure_start_stages` [0.8, 0.65, 0.5];
     - `lure_arrive_time_stages` [25, 18, 12];
     - `lure_arrival_score_stages` [4, 7, 12].
   - **Getters:** `get_lure_stage`, `get_lure_start`, `get_lure_arrive_time`,
     `get_lure_arrival_score`. They replace the single `lure_start` and `lure_arrive_time`.
   - **Speed:** a lured pack travels at its distance ÷ the stage's arrival time, never slower than
     `lure_speed`, which becomes a floor of 10 m/s (it was 30). Otherwise the floor would make early
     packs arrive early.

## Files

- `scenes/characters/enemy/zurd_director.gd`
- `tests/scene/test_sculpture_lure.gd`
- `CLAUDE.md`

## Tests

- The stage follows `clouds_made`: 0 → 80%, 2 → 65%, 4 → 50%.
- With 0 clouds a sculpture at 70% lures nobody; with 4 clouds it does.
- Arrival adds the stage's score instead of setting level 1. With 0 clouds the level stays 0 after one
  arrival (score 4, below level 1's 15).

Then the full suite, a local commit, a build and a launch.
