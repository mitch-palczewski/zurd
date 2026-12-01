# Difficulty setting plan (2026-12-01)

Status: **built 2026-12-01** (see Build results at the end).

## Goal

A **Difficulty** setting on the main menu, picked before choosing a world: **Peaceful, Easy, Normal,
Hard**. It turns the Zurds' intensity down or up. **Normal is the current build, unchanged:** at
Normal every number stays exactly what it is today, and a test proves it. It's a playtesting tool
for trying the game at different intensities, so it lives only on the main menu and in the testing
HUD.

## Approach

Like the `Graphics` settings, it's chosen on the main menu and reaches the game as a world loads,
with the numbers in resources like the Zurd roles. Unlike them it isn't saved:

- **`Difficulty` autoload** (`scripts/autoload/difficulty.gd`): the chosen level
  (`PEACEFUL`, `EASY`, `NORMAL`, `HARD`), `get_level`, `set_level`, `get_settings` (the level's
  resource) and a `level_changed` signal. It's held in memory only: Normal each time the game starts,
  kept while the players go back and forth between the menu and worlds. Nothing is written to
  `user://`.
- **`DifficultyLevel` resource** (`scripts/difficulty/difficulty_level.gd`), one file per level in
  `data/difficulty/` (`peaceful.tres`, `easy.tres`, `normal.tres`, `hard.tres`), tunable in the
  Inspector. Each holds multipliers and caps; **`normal.tres` holds only neutral values** (×1, no cap,
  +0), so it changes nothing.
- **Where it's applied:** the `ZurdDirector` takes the level's resource when the world starts
  (`difficulty`, which tests can set directly) and applies it to the cast it spawns, to each Zurd as
  it spawns (`Zurd.apply_difficulty`), and to the Threat Level (`ZurdThreat`). Nothing else in the
  game reads it: flight, launching, sculptures and clouds are the same at every level.
- **Main menu:** a *Difficulty* dropdown above the world buttons, built in code like the Performance
  panel. The level can only be changed there; a running world keeps the level it started with.
- **Testing HUD:** a line showing the level the world started with.

## What each level changes

| Knob | Where it acts | Peaceful | Easy | Normal | Hard |
|---|---|---|---|---|---|
| Zurds turn Hostile | `Zurd` | never | yes | yes | yes |
| Anger gained (× every amount, like temper) | `ZurdAnger` | — | ×0.6 | ×1 | ×1.4 |
| Threat score gained | `ZurdThreat` | none | ×0.5 | ×1 | ×1.5 |
| Highest Threat Level | `ZurdThreat` | 0 | 3 | 5 | 5 |
| Pursuit Zurds at a level | `ZurdThreat.pursuit_caps` | none | +0 | +0 | +1 |
| Grazers in the cast | `ZurdDirector.grazer_count` | ×1 | ×0.75 (9) | ×1 (12) | ×1.25 (15) |
| Hostile hunting and bite speed | `Zurd` | — | ×0.85 | ×1 | ×1.15 |
| Swats to drive a bold Zurd off | `Zurd.bold_swats` | — | −1 | +0 | +1 |
| Stealing launches, ship attacks | `ZurdDirector` | off | on | on | on |

- **Peaceful** keeps the Zurds in the world, calm: they graze loose objects (which keeps the world
  tidy) and can still be swatted, but never turn Hostile, so there's no Threat, no Pursuit Zurds, no
  stealing and no ship attacks.
- **Easy** and **Hard** scale the same knobs the Threat Level already drives, so they feel like a
  calmer or angrier version of Normal rather than a different game. On Easy, stealing and ship attacks
  stay, and as today they only start once the Threat rises. Hard keeps Threat 5 as the top level;
  everything gets there sooner and hits harder.
- Shadows, the neighbour pack, the cloud blast and its calm stay the same at every level.
- The Easy and Hard values are starting points, to tune at playtests in `data/difficulty/`.

## Files

| File | Change |
|---|---|
| `scripts/autoload/difficulty.gd` | new autoload |
| `scripts/difficulty/difficulty_level.gd` | new resource class |
| `data/difficulty/*.tres` | the four levels |
| `project.godot` | register the autoload |
| `scenes/characters/enemy/zurd_director.gd`, `zurd.gd`, `zurd_anger.gd`, `zurd_threat.gd` | apply the level |
| `scenes/ui/menus/main_menu.gd` | the dropdown |
| `scenes/ui/hud/zurd_testing_hud.gd` | show the level |
| `tests/unit/test_difficulty.gd`, `tests/scene/test_zurd_difficulty.gd` | new tests |
| `CLAUDE.md`, `claude/ONBOARDING.md`, `tests/README.md`, Zurd Core Design Doc | describe it |

## Steps

1. `git status`; ask about anything uncommitted before starting.
2. `DifficultyLevel`, the four resources and the `Difficulty` autoload, with its unit tests.
3. Apply the level in the director, `Zurd`, `ZurdAnger` and `ZurdThreat`, with the scene tests.
4. The main-menu dropdown and the testing HUD line.
5. Docs. Full test run; quick F5 check of each level.

## Tests

Rules, not tuning (`tests/README.md`):
- **Normal changes nothing:** a world started at Normal has the same director, Zurd and Threat values
  as with no difficulty applied at all.
- The autoload: Normal by default, a choice holds until it's changed, an unknown level is refused
  with a warning, and nothing is written to `user://`.
- Peaceful: an angered Zurd stays Passive, the Threat stays at 0 and no Pursuit Zurds come.
- Each knob runs the right way: Easy ≤ Normal ≤ Hard (anger gained, Threat gained, cast size, speeds,
  swats), checked against the resources, not fixed numbers.
- The main menu shows the current level, and picking one sets it.

## Risks

- **Normal must stay exactly today's build.** Every knob is applied as "× value" or "+ value" with a
  neutral default, and the Normal test compares against the unmodified values, so a stray change
  shows up.
- **Applied once, at spawn:** changing the level mid-world would leave a mix, so the dropdown is on
  the main menu only.
- **Worlds that override director values** (none override the cast today): the level multiplies
  whatever the world sets, so a world tuned for fewer Zurds stays relatively quieter.

## Answered (2026-12-01)

1. The dropdown goes above the world buttons.
2. Main menu only; a running world keeps its level.
3. Peaceful: calm Zurds that keep eating loose objects and can be swatted, never Hostile.
4. The knobs in the table are right for now.
5. The proposed Easy and Hard values are a good start.
6. The cloud blast and its calm are the same at every level.
7. Easy keeps stealing and ship attacks, which start only once the Threat rises.
8. Hard keeps Threat 5 as the top and turns the attributes up.
9. Not saved: Normal each time the game starts.
10. Shown only on the main menu and in the testing HUD: it's for testing different things.

## Open questions

None.

## Build results (2026-12-01)

Built on `main` as planned. What to know:
- **Peaceful also gains no anger** (`anger_gain` 0), so its Zurds stay uncoloured instead of glowing
  angry without ever turning Hostile. `zurds_turn_hostile` false blocks Hostile even when a Zurd is
  provoked directly.
- **Swats on Easy:** a bold Zurd's range drops from 2–4 to 1–3 (never below one); a timid one still
  flees at one.
- **The menu row** is a label and a dropdown above the world buttons, disabled with them while a world
  loads.
- **Tests added:** `tests/unit/test_difficulty.gd` (5), `tests/scene/test_zurd_difficulty.gd` (4) and
  one in `tests/unit/test_main_menu.gd`. Each test that changes the level puts it back to Normal.
- **Not done here:** an F5 check of each level by hand.
