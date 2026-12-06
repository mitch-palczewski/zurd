# Fluid Zurd progression: gliding between difficulty levels

Branch `mitch/iteration-01`. Builds on the progression mode
([2026-12-05-progression-mode-plan.md](2026-12-05-progression-mode-plan.md)).

Status: approved 2026-12-06; building.

## Goal

In Progression mode the Zurds get harder without a jump from one level to the next. Today each
step swaps the whole level at once, once that cloud's blast calm is over:

| Clouds made | Zurds |
|---|---|
| 0 | Peaceful |
| 1–3 | Easy |
| 4–6 | Normal |
| 7 and on | Hard |

So the moment the first calm ends, every Zurd can suddenly turn Hostile, gains anger from nothing to
Easy's rate, and the Threat can climb to 3.

## How it will behave (proposed; see the questions)

1. **An intensity instead of a level.** The round keeps a number from 0 to 3:
   - 0 is Peaceful, 1 Easy, 2 Normal, 3 Hard
   - in between, every number is part-way between the two levels around it
2. **Each cloud raises it a little** (answer 1: only clouds made drive it, not the clock). The
   same levels are reached at the same cloud counts as today, with steps in between:

   | Clouds made | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7+ |
   |---|---|---|---|---|---|---|---|---|
   | Intensity | 0 (Peaceful) | 1 (Easy) | 1.33 | 1.67 | 2 (Normal) | 2.33 | 2.67 | 3 (Hard) |

3. **It glides.** Once a cloud's blast calm is over, the intensity glides to its new value over
   `glide_time` (45 s; answer 2), eased in and out, instead of jumping. The Zurds and the Threat take
   the in-between numbers every `glide_step` (0.5 s) as it goes. A cloud made mid-glide sets a new
   target, and the glide carries on from where it is.
4. **The numbers in between** (answer 3):
   - multipliers (anger gain, Threat gain, Grazer count, Hostile speed) blend smoothly
   - whole numbers (the Threat's top level, extra Pursuit Zurds, swats to drive off) round to the
     nearest, so they step at the halfway point: Peaceful's top Threat of 0 becomes Easy's 3 by 1,
     2, 3 along the glide
   - **turning Hostile** (Peaceful's switch): allowed as soon as the intensity is over 0, that is once
     the first cloud's calm is over and its glide begins. Anger gain starts near 0 and grows, so
     Hostility is rare at first, then more common.
5. **Whole intensities use the level itself.** At exactly 1, 2 or 3 the Zurds run on the Easy, Normal
   or Hard resource, unchanged. A fixed level from the menu never glides, so "Normal changes
   nothing" still holds.
6. **The cast** grows with the blended Grazer count when a blast calm ends, as today (never shrinks).
7. **No cockpit gauge** (answer 4): the cockpit's round gauge no longer shows the Zurds' level (since
   `4123281`) and stays as it is. The testing HUD still names the level: the level reached, with a
   "+" while part-way to the next ("Easy+"), the exact name at whole numbers.

## Changes

1. **`scripts/difficulty/difficulty_level.gd`:** a static `blend(a, b, t)` making a new
   `DifficultyLevel` part-way from `a` to `b` (rules in 4 above), named as in 7.
2. **`scripts/difficulty/progression.gd`:** `get_intensity(clouds_made)` (the table in 2). `get_level`
   stays, as the level reached, for anything that wants a name.
3. **`scripts/autoload/difficulty.gd`:** `settings_at(intensity)`: the level resource at a whole
   number, else a blend of the two levels around it.
4. **`scenes/world/round_keeper.gd`:**
   - in Progression, keeps `intensity` and `target_intensity`
   - on each cloud, sets the target
   - once the director's blast calm is over (`ZurdDirector.is_post_blast_calm`), glides toward it,
     handing the director `settings_at(intensity)` every `glide_step`
   - `get_level_name()` (the keeper's text line) follows 7
5. **`scenes/characters/enemy/zurd_director.gd`:** nothing new expected. `set_difficulty` already
   reaches the Threat and every Zurd. The keeper stops using `set_difficulty_after_calm` in
   Progression, since it watches the calm itself.
6. **Docs:** `CLAUDE.md` (Rounds and difficulty), a note in the progression plan, `tests/README.md`.

## Tests

- **Unit:**
  - `DifficultyLevel.blend`: at 0 and 1 it gives the two levels' numbers; halfway, multipliers are
    halfway; whole numbers round; Hostility is allowed above 0
  - `Progression.get_intensity`: the table; never lower with more clouds; 3 at the top
  - `Difficulty.settings_at`: the level resources at whole numbers
- **Scene (`test_round.gd`, updated):**
  - the first cloud: the Zurds stay Peaceful through the calm, then glide; part-way they're between
    Peaceful and Easy (anger gain between 0 and 0.6); at the glide's end they're exactly Easy
  - a cloud mid-glide retargets without jumping back
  - Zurds already flying take every step
  - a fixed level never glides
- **Kept:** "Normal changes nothing", Peaceful never Hostile (at exactly 0), Easy and Hard.

## Risks

- **Many small updates:** every Zurd retakes its numbers every 0.5 s during a glide. That's cheap
  (about 15 Zurds), and a Zurd keeps its anger as its level changes, as it does today. Its swats to
  drive off are worked out again each time; that's by its boldness and the Threat, so it doesn't
  flicker.
- **Rounded whole numbers** still step (the Threat's top level, swats to drive off), but one at a time
  and spread over the glide instead of all at once.
- **The tests' level checks** compare resources (`director.difficulty == settings_for(EASY)`); at
  whole intensities the keeper hands over the level resource itself, so they hold once a glide ends.
  Tests shorten `glide_time`.

## Answers (2026-12-06)

1. Only clouds made.
2. A 45 s glide.
3. Hostility from the first cloud on (its glide), as proposed.
4. No cockpit gauge: leave the gauge as it is.
5. Commit the earlier work first: the fashion show itself was already in `4123281`; the faster show
   and the 2-minute round were committed on their own before this.

## Questions asked

1. **What drives it:** clouds made, with in-between steps per cloud and a glide after each (proposed)?
   Or the round clock too, so the Zurds creep up slowly over time even between clouds (for example a
   small rise per minute, on top of the clouds)?
2. **The glide's length:** 60 s after the calm (proposed)? Shorter (30 s) or longer?
3. **Hostility after Peaceful:** allowed as soon as the intensity is over 0, relying on the tiny anger
   gain to keep it rare at first (proposed)? Or only from a set point, such as halfway to Easy?
4. **The level shown on the cockpit gauge** while gliding: "Easy+" (proposed), a percentage ("Easy
   40%"), or just the level reached so far?
5. **Committing first:** the fashion show, the 2-minute round and the faster show are built but not
   committed. Commit them as one commit before building this, so each feature stays separate
   (recommended)?
