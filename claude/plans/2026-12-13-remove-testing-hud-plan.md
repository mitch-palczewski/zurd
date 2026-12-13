# Remove the Zurd testing HUD (plan)

## Goal

Take the Zurd testing HUD (the white text panel at the top left, `scenes/ui/hud/zurd_testing_hud.tscn`)
out of the game. Before deleting it, check what it shows that the cockpit doesn't, and decide
whether anything moves onto the ship's interface.

## What the testing HUD shows, and where else it is

| Line | Already elsewhere? |
|---|---|
| Difficulty / intensity ("1.50 (Easy → Normal)") | No, by choice: CLAUDE.md says "the Zurds' level isn't shown: the Threat stands for it" |
| Threat level (bar, n/5) | **Yes**: the cockpit's THREAT gauge (five pips, red from 4) |
| Threat score, Pursuit Zurds n / cap | No (tuning numbers) |
| Launch stamina (bar, EXHAUSTED) | **Yes**: the cockpit's STAMINA gauge (cells, all flashing red when locked out) and the rail pulsing red |
| Calm after a cloud (seconds left) | No |
| Nearby anger (average of the 5 nearest) | No (the Zurds' colours show anger one by one) |
| Hostile n of N, driven off | No (the Zurds' colours show it) |
| Role counts (grazer 12, shadow 2, …) | No (tuning) |
| Clouds made | **Yes**: the cockpit's round gauge ("clouds 3 · next 25") |
| The 5 nearest Zurds: role, state, anger, distance | No (tuning) |

**Recommendation: move nothing.** Everything a player needs is on the cockpit already; the rest
was for tuning the Zurds. The one candidate is the calm after a cloud (question 2).

## Files to touch

- Delete `scenes/ui/hud/zurd_testing_hud.tscn`, `zurd_testing_hud.gd` and its `.gd.uid`.
- `scenes/world/game_systems.tscn`: drop the ext_resource and `testing_hud_scene = …` on `ZurdDirector`.
- `scenes/characters/enemy/zurd_director.gd`: drop the *Testing* export group (`show_testing_hud`,
  `testing_hud_scene`) and the `add_child` in `_ready`.
- Leftovers only the HUD used (question 3):
  - `ZurdDirector.clouds_made` (the `RoundKeeper` counts clouds for the round) and its test
    `test_the_director_counts_the_clouds_made` in `tests/scene/test_cloud_chase.gd`.
  - `RoundKeeper.get_intensity_text`, and its checks in `tests/scene/test_round.gd` and
    `tests/scene/test_cloud_targets.gd` (they'd move to checking `keeper.intensity` directly).
- Docs: CLAUDE.md (repo layout, RoundKeeper, Levels, ZurdDirector, Known gaps), `tests/README.md`,
  and a dated note in `claude/design/Zurd Core Design Doc.md` where it describes the testing HUD.

## Steps

1. Commit or set aside the uncommitted lighting changes first (see question 1).
2. Delete the HUD and its wiring (director, `game_systems.tscn`).
3. Remove the leftovers agreed in question 3, updating the tests that check them.
4. Update the docs.
5. Run the test suite; open `zurd_world01` (F5) to check nothing shows at the top left and no
   errors print.

## Risks

- Nothing else reads the HUD (searched: only the director makes it, only `game_systems.tscn` sets
  the scene). Worlds and sandbox scenes don't override `show_testing_hud`.
- Losing a tuning view: playtesting the Zurds' numbers (anger, Threat score, Pursuit caps) gets
  harder without it. Git keeps it if it's ever wanted back (question 4).

## Verification

- Test suite passes (`RESULT: PASS`), with the tests changed in step 3.
- In the game: no panel at the top left; the cockpit's three gauges still work.

## Questions (answered 2026-12-13: the recommended answer to each)

1. The tree has uncommitted lighting changes (`assets/lighting/*.tres`, `environment.tscn`) and four
   new `.uid` files. Commit them first as their own commit (recommended), build on top, or stop?
   **Committed first** (`2b761af`).
2. The calm after a cloud is the only gameplay state the HUD shows that the cockpit doesn't. Show it
   on the THREAT gauge (e.g. the pips dim or turn a calm colour until it ends), or leave it unshown
   (recommended for now: the Zurds chasing the cloud already make the moment readable)?
   **Left unshown.**
3. Remove the leftovers only the HUD used: `ZurdDirector.clouds_made` and
   `RoundKeeper.get_intensity_text`, with their test checks (recommended), or keep them?
   **Removed**; the tests check `keeper.intensity` instead.
4. Delete the HUD outright (recommended, as asked), or keep it behind a dev key like F3's
   frame-rate counter, off by default, for Zurd tuning sessions?
   **Deleted.**
