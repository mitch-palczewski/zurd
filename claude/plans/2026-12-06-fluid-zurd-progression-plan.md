# Fluid Zurd progression: gliding between difficulty levels

Branch `mitch/iteration-01`. Builds on the progression mode
([2026-12-05-progression-mode-plan.md](2026-12-05-progression-mode-plan.md)).

Status: approved and built 2026-12-06, not yet committed. Built as planned; the keeper no longer uses
`ZurdDirector.set_difficulty_after_calm` (still there, unused by the round).

**Faster ramp (2026-12-06, asked by the user: "harder quicker"):** Normal from 3 clouds (was 4) and
Hard from 5 (was 7); Easy still from 1. The intensity per cloud is now 0, 1, 1.5, 2, 2.5, 3. The 45 s
glide is unchanged. The tables below are the first version.

**Easy at once (2026-12-06, asked by the user: still not hard enough):** the Zurds stay Peaceful until
the first cloud, as before, but leaving Peaceful is no longer a glide: when the first cloud's blast
calm ends they're Easy at once, and the gradual glides start from there. So item 4's "Hostility rare
at first" no longer applies: from the first calm's end they're fully Easy.

**A calm that grows with the cloud (2026-12-06, asked by the user):** the cloud blast's calm, when
provocations are ignored and the glide waits, was 30 s after every cloud. It now grows with the
cloud's size (`ZurdDirector.blast_calm_sizes`): none for a 5-object cloud, evenly up to 30 s at 100
objects and beyond (10: 1.6 s, 25: 6.3 s, 60: 17 s). The blast itself still knocks the Zurds away
and resets the Threat, whatever the size.

## Round 2: steps, not a glide (2026-12-06)

After a playtest ("still not hard enough": the HUD showed Peaceful until the 40-object sculpture,
then "Peaceful+"), the glide was reviewed. Why it happened: in that build each cloud's blast restarted
a 30 s calm, and the glide waited for the calm, so quick early clouds kept the Zurds Peaceful; then a
45 s glide crept toward Easy. The analysis given:

- The difficulty numbers are rates and caps players can't feel change; they feel events (a Zurd
  turning Hostile, a Pursuit wave). Only Peaceful → Easy is felt, and that is meant to happen.
- Early clouds come 20–40 s apart (the launch stamina allows about one launch a second), shorter than
  a 45 s glide, and each cloud restarted the glide, so the Zurds lagged a cloud or two behind.
- A glide short enough never to lag (about 10 s) is practically a step. So: no glide.

Decided (answers 6–9):

6. **Each cloud steps the Zurds up at once** as it forms: no glide, and no waiting for the blast calm
   (the calm still stops new provocations and Pursuit waves for its size-scaled time).
7. **Peaceful until the first cloud**, then Easy (a).
8. **The table stays** (A): Easy at 1 cloud, then half a level per cloud: 1.5, Normal at 3, 2.5, Hard
   at 5. A gentler table (B: 1.33, 1.67, Normal at 4, 2.5, Hard at 6) is the fallback after playtests.
9. **The calm keeps growing with the cloud's size** (none at 5 objects, 30 s at 100).

Also: the Zurd testing HUD shows the intensity, "1.50 (Easy → Normal)", from
`RoundKeeper.get_intensity_text`. `glide_time` and `glide_step` are gone. `DifficultyLevel.blend` and
`Difficulty.settings_at` stay, for the half-level steps.

## Round 3: harder overall (2026-12-06, asked by the user: "still not hard enough")

- **A steeper ramp**, as a direct list of the intensity after each cloud
  (`Progression.INTENSITY_STEPS`, replacing the level thresholds `LEVEL_STEPS`; `LEVELS` keeps the
  order): 0, 1 (Easy), 1.75, 2.5, 3 (Hard from the 4th cloud, was the 5th). Normal still isn't
  reached at 2 clouds (1.75, nearly).
- **A tougher Hard** (`data/difficulty/hard.tres`): anger gain 1.4 → 1.7, Threat gain 1.5 → 1.8,
  Grazers ×1.25 → ×1.4, Hostile speed ×1.15 → ×1.25 (extra Pursuit Zurd and bold swats unchanged).
  This changes the menu's fixed Hard too.
- Easy and Normal unchanged (Easy was said to be challenging already; Normal is the neutral game as
  built).

## Round 4: no wall at 2.5 (2026-12-06)

Playtest: no challenge until 2.5, then very hard. Why: at 2.5 the extra Pursuit Zurd (doubling them
at Threat 1–2) and the extra swat both arrived (whole numbers rounded at halfway), with anger gain
0.9 → 1.35 and Threat gain 0.875 → 1.4 (half of round 3's Hard boost), and they compound (anger →
Hostile → Threat → Pursuit → swats → Threat). Before it, each quick early cloud's blast reset the
Threat to 0, so it never built; the 40-object cloud after the third is the first long stretch.

Decided (all four, as recommended):

1. **The blast halves the Threat** (`ZurdDirector.blast_threat_keep` 0.5, `ZurdThreat.cut`) instead of
   resetting it, so pressure builds across quick early clouds.
2. **Whole numbers step only once covered** (`DifficultyLevel.blend`): a +1 arrives with the level
   itself, so Hard's extra Pursuit Zurd and swat come at 3, not 2.5. (Easy → Normal's Threat cap of
   3 → 5 now reaches 4 at 1.75.)
3. **Hard partway back:** anger gain 1.5 (round 3: 1.7, first: 1.4), Threat gain 1.6 (1.8, 1.5),
   Grazers ×1.3 (1.4, 1.25), speed ×1.2 (1.25, 1.15).
4. **The ramp stays** 0, 1, 1.75, 2.5, 3.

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
