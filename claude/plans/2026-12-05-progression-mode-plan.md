# Progression mode: timed rounds, rising cloud sizes and Zurd difficulty

Branch `mitch/iteration-01`. Builds on the difficulty setting
([archive/2026-12-01-difficulty-setting-plan.md](archive/2026-12-01-difficulty-setting-plan.md)).

Status: approved and built 2026-12-05, not yet committed.

## Built differently from the plan

- **The HUD** is `scenes/ui/hud/round_hud.gd`, built in code and made by the `RoundKeeper` (so a world
  without a round has none), not a `round_hud.tscn` on the ship.
- **No `round_changed` signal:** the HUD reads the keeper each frame. `EventBus.round_ended` is
  there.
- **The director starts at Normal** when no keeper sets it, instead of reading the autoload itself,
  so tests and sandbox scenes keep today's Normal. `sandbox/test_sculpture_mass.tscn` turns the
  keeper off to keep its cloud size of 5.
- **New scripts are referenced by path** (`preload`) where other code uses them, because the editor
  registers new class names only when it rescans.
- **Later (2026-12-06):** the Zurds glide between levels instead of stepping
  ([2026-12-06-fluid-zurd-progression-plan.md](2026-12-06-fluid-zurd-progression-plan.md)).
- **Later (2026-12-05):** the placeholder game-over panel was replaced by the end-of-round fashion
  show ([2026-12-05-sculpture-fashion-show-plan.md](2026-12-05-sculpture-fashion-show-plan.md)).

## Goal

- **A round has a goal:** make as many clouds as you can before the time runs out.
- **It gets harder as you go:**
  - each cloud needs more objects than the last: 5, 10, 15, 25, 40, 60, 80, 100, then on (question 2)
  - the Zurds step up from Peaceful to Easy to Normal to Hard (question 1)
- **The main menu starts in Progression mode.** Zurd difficulty and cloud size can each be fixed
  instead, separately, for playtesting.

## How it will behave (proposed; see the questions)

- **The round clock** starts when the world has loaded and counts down from the round length
  (10 min by default; question 5). A small HUD at the top of the view shows:
  - the time left
  - the clouds made
  - the next cloud's size ("next cloud: 15")
- **Cloud size:** one target for the whole world, as today. Any sculpture reaching it becomes a
  cloud; then the target steps up to the next size. A sculpture already over the new size when it
  steps up isn't possible, since it would have become a cloud already.
- **Zurd difficulty** steps up with the clouds made (answer 1, as revised):

  | Clouds made | Next cloud's size | Zurds |
  |---|---|---|
  | 0 | 5 | Peaceful |
  | 1–3 | 10, 15, 25 | Easy |
  | 4–6 | 40, 60, 80 | Normal |
  | 7 and on | 100, 120, 140, … (+20 each) | Hard, the top (answer 11) |

- **The cloud size steps up as the cloud forms; the Zurd level steps up when the cloud blast's calm
  ends** (30 s later; answer 9).
- **A step mid-round reaches every Zurd:**
  - the Zurds already flying take the new level at once (anger gain, whether they may turn Hostile,
    hunting speed, swats to drive off)
  - so do the Threat Level's numbers
  - the cast grows if the new level wants more Grazers (spawned out of view, as the cloud blast's
    top-up does), and never shrinks (question 8)
- **The end:** when the clock reaches 0, a very simple placeholder game-over screen (answer 6; the
  user has ideas for the real one):
  - the game freezes behind a panel: "Time's up: 6 clouds"
  - a button goes back to the main menu
- **The HUD** also shows the current Zurd level and warns in the last minute (answer 7).
- **Clouds count however they form:** a sculpture reaching the size, or the F9 cheat.

## Main menu

Three dropdowns above the world buttons, in place of today's *Difficulty* row:

- **Zurds:** *Progression* (default), Peaceful, Easy, Normal, Hard. A fixed level holds all round.
- **Cloud size:** *Progression* (default), or fixed at 5, 10, 15, 25, 40, 60, 80 or 100. A fixed size
  holds all round.
- **Round length:** 5, *10* (default) or 15 min (answer 12). No "no limit" choice.

Choices are **saved per computer** (answer 10) in `user://game_config.json`, like the graphics
settings; tests use their own file.

## Changes

1. **`scripts/autoload/difficulty.gd`:** holds the three menu choices:
   - the Zurd level, which can now also be `PROGRESSION`
   - the cloud size (0 meaning Progression)
   - the round length in seconds (5, 10 or 15 min)

   `get_settings()` keeps working for a fixed level.
2. **New `scripts/difficulty/progression.gd`** (`Progression`, a plain class, unit-tested): the table
   above. `get_cloud_size(clouds_made)` and `get_level(clouds_made)`.
3. **New `scenes/world/round_keeper.gd`** (`RoundKeeper`, a node in `game_systems.tscn`):
   - runs the clock and counts `EventBus.cloud_formed`
   - sets `MassManager.cloud_threshold_count` and tells the `ZurdDirector` the level, at the start
     and after each cloud
   - ends the round
   - emits `EventBus.round_changed` (time left, clouds, next size) for the HUD, and
     `EventBus.round_ended`
4. **`scenes/characters/enemy/zurd_director.gd`:** `set_difficulty` also hands the level to every
   living Zurd and tops the Grazers up when the new level wants more.
5. **`scenes/characters/enemy/zurd.gd`:** a `set_difficulty(settings)` that swaps its level,
   undoing the old anger gain on its temper and applying the new one. The other numbers are read
   from `difficulty` already as they're used.
6. **New `scenes/ui/hud/round_hud.tscn`** (on the ship, next to the `ShipHud`): the clock, the
   clouds and the next size, plus the end-of-round panel. A placeholder look, like the rest of the
   HUD.
7. **`scenes/ui/menus/main_menu.gd`:** the three dropdowns.
8. **`scenes/world/game_systems.tscn`:** adds `RoundKeeper`. The `MassManager`'s
   `cloud_threshold_count` (40) stays as the size when the keeper is off (tests, sandbox scenes).
9. **Docs:** `CLAUDE.md` (Entry flow & key systems: Difficulty becomes the round settings; the
   round), a note in the Cloud-Formation Design Doc, and the archived difficulty plan is left as
   it is.

## Tests

- **Unit:** `Progression`: the sizes 5, 10, 15, 25, 40, 60, 80, 100 then on; the level table; never
  easier with more clouds.
- **Scene:**
  - The world starts at size 5 with Peaceful Zurds in Progression.
  - A cloud steps the size and the level up, and Zurds already flying take the new level.
  - A fixed level or size holds through clouds.
  - The clock ends the round: `round_ended`, the panel and the pause.
  - The round length choice sets the clock.
- **Kept:** "Normal changes nothing" still holds for a fixed Normal. Tests that load a world turn the
  keeper off (as they do the Zurd cast), so they keep today's 40 and Normal unless they ask for it.

## Risks

- **Tests and the world's defaults:** today a world starts at Normal with clouds at 40. With
  Progression as the menu's default, the world itself must not switch to Progression by default in
  tests. The keeper reads the autoload; tests set the autoload or turn the keeper off.
- **A level changing under a Zurd mid-hunt:** going Peaceful → Easy only allows anger and Hostility
  from then on. Going up a level while a Zurd is Hostile only changes its speeds and swats. Nothing
  else is torn down.
- **Small first clouds and targets:** targets appear at 5 parts (`target_min_parts`). With the first
  cloud at 5, the first sculpture becomes a cloud as its target would appear (question 4).

## Questions

## Answers (2026-12-05)

1. Clouds made step the Zurds up: Peaceful for the first cloud, Easy for a couple, then it really
   ramps up once the sizes go up by 20 (from 60). Matches the table; see follow-up 11.
2. After 100, keep adding 20.
3. Yes, one size for the whole world.
4. Keep targets at 5 parts.
5. A toggle for the round length (follow-up 12).
6. A very simple placeholder game-over screen for now.
7. Yes: also the current Zurd level and a last-minute warning.
8. Yes: the cast grows, never shrinks.
9. The Zurd level steps up after the blast's calm.
10. Remember the choices (saved per computer).

## Follow-ups

Revised table (2026-12-05): 10, 15 and 25 Easy; 40, 60 and 80 Normal; Hard after.

11. **Past Hard:** **Answer: Hard is really hard; the Zurds stay at Hard.**
    Asked: Hard is the top level today. From size 60 the Zurds are Hard; should they keep
    getting harder with each cloud after that (for example more Threat gain or one more Pursuit
    Zurd per cloud), or is Hard the top for now?
12. **Answer: a dropdown with 5, 10 and 15 min.** Asked: **The round length toggle:** a *Time limit* checkbox (on by default) plus a length dropdown (5,
    10 or 15 min, 10 by default)? Or did you mean a toggle between two lengths (which)?
13. **Answer: committed by the user** (`17b5a84`, `a9688ed`). Asked: **Committing first:** commit the launch-station and sculpture-arms changes as two commits
    before building this, so each feature stays separate?

## Questions (first round)

### Progression

1. **What steps the Zurds up:**
   - a. clouds made (the table above; recommended: it ramps with the players' success, like the
     cloud sizes)
   - b. the clock (e.g. Peaceful for the first quarter of the round, Easy the second, …), so a
     struggling group still meets every level

   With a, are the steps in the table right?
2. **After 100:** keep adding 20 (120, 140, …), stay at 100, or something else?
3. **One size for the whole world:** any sculpture reaching the current size becomes a cloud, and
   then the size steps up for every sculpture (recommended, as today's threshold works). Or should
   each sculpture keep the size it was given when it started?
4. **The first clouds and targets:** targets appear at 5 parts, the same as the first cloud's size,
   so the first cloud forms just as its target would appear. Fine, lower `target_min_parts` (say
   to 3), or start the sizes higher?

### The round

5. **Round length:** 5, 10 or 15 min with No limit, defaulting to 10 (recommended: 8 clouds take
   335 objects, about 5 min of non-stop launching before the Zurds eat any)? Or other choices?
6. **The end:** freeze behind a results panel with a button back to the menu (proposed)? Or carry on
   with the score shown, or go back to the menu by itself after some seconds?
7. **The HUD:** time left, clouds made and the next cloud's size, along the top (proposed). Anything
   else, such as a warning in the last minute or the current Zurd level?

### Zurds

8. **The cast size:** Easy has fewer Grazers (×0.75) and Hard more (×1.25). Mid-round, should the
   cast grow when the level wants more but never shrink (proposed), or should extra Grazers leave
   when it wants fewer (Peaceful → Easy)?
9. **When a step lands:** at once when the cloud forms (proposed; the cloud blast's 30 s calm
   follows anyway), or after the calm ends?

### Menu

10. **The three dropdowns** (Zurds, Cloud size, Round length) in place of today's Difficulty row, all
    held in memory and back to Progression / 10 min each time the game starts. Should they be saved
    per computer instead, like the graphics settings?
