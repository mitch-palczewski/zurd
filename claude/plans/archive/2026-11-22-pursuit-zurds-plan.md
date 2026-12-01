# Threat Level and Pursuit Zurds plan

Status: **built 2026-11-22 with every recommendation below**, waiting for a hands-on playtest.
Build: `zurd-0.4-tinker-pursuit-zurds-def2692`.

As built, two details are more specific than the text below:

- With nothing to eat, a Pursuit Zurd sweeps side to side across the view instead of circling all
  the way around the ship, so it stays visible.
- A leaving Zurd also despawns at three times the leave distance (1200 m) even if still in view,
  because one flying straight ahead could otherwise stay in view forever.

Measured headless in `zurd_world01` at level 5: 12 Pursuit Zurds arrived in 26 s, none in the
camera's view at spawn, and physics time did not rise (about 4 to 5 ms per frame). GPU cost and the
feel of the pacing still need the playtest.
Build: `tinker/pursuit-zurds`, made from `eben/dev` at `1e891dc`.

## Goal

Add a world-wide **Threat Level (0 to 5)**. As it rises, reinforcement **Pursuit Zurds** arrive in
waves, spawning out of the camera's view but close to the ship, then hunting around it. When the
players calm things down or get away, the Threat Level falls and the extra Zurds leave.

The escalation pattern (a wanted level, reinforcements near the player, a cooldown) is modelled on
No Man's Sky's Sentinels, as requested. The characters, look and rules stay zurd's own.

## What exists today

- There is no Threat Level. Each Zurd has its own anger, and the idea-bank AI spec describes an
  "Alert Level" that was never built.
- The director can already spawn Zurds by role at any time.
- Zurds can't damage, grab or push the ship. They eat objects and sculptures.
- Nothing despawns today, so Pursuit Zurds need the game's first Zurd exit.
- The ship flies at up to 55 m/s and Shadows travel at 45 m/s, so Pursuit Zurds must be faster than
  the ship or they can never catch it.

## Proposed behavior

### Threat

Threat is a hidden score from 0 to 150. Its level sets the size of the response.

| Level | Score from | Pursuit Zurds at most | Seconds between waves | Zurds per wave |
|---|---:|---:|---:|---:|
| 0 | 0 | 0 | none | none |
| 1 | 15 | 2 | 20 | 1 |
| 2 | 35 | 4 | 15 | 2 |
| 3 | 60 | 6 | 12 | 2 |
| 4 | 90 | 9 | 10 | 3 |
| 5 | 125 | 12 | 8 | 3 |

| Provocation | Score |
|---|---:|
| A Zurd sees the ship launch | +1 |
| A non-Pursuit Zurd turns Hostile | +5 |
| A Zurd is swatted or rammed and stunned | +8 |
| A Zurd is driven off | +12 |

- After 10 seconds without provocation, the score falls by 2 per second.
- The shown level waits 3 seconds before dropping, so it doesn't flicker at a boundary.
- A Pursuit Zurd turning Hostile adds nothing, otherwise reinforcements would summon more
  reinforcements on their own.

### Pursuit Zurds

- **Arrival:** each spawns 120 to 250 m from the ship, at a spot outside the camera's view, clear of
  the ground and scenery. If no safe spot is found it skips that spawn and tries again shortly.
- **Hunting:** it is always Hostile and flies at about 70 m/s. It eats the loose objects nearest the
  ship first, then sculptures in sight. With nothing to eat it circles the ship at 60 to 100 m, in
  view, outside the existing 40 m ship space.
- **Swats:** they work as on other Zurds. A Pursuit Zurd that is driven off flies away and despawns.
- **Leaving:** when the level falls below what its cap allows, the extra Pursuit Zurds fly away and
  despawn once they are out of view and at least 400 m from the ship.
- **Look:** a new placeholder tint, so they can be told apart in playtests.

## Files to touch

| File | Change |
|---|---|
| `scenes/characters/enemy/zurd_threat.gd` (new) | Score, levels, decay, as a plain testable class |
| `data/zurd_roles/pursuit.tres` (new) | The Pursuit role and its tuning |
| `scenes/characters/enemy/zurd_role.gd` | A new `PURSUIT` home, added last so saved roles keep their values |
| `scenes/characters/enemy/zurd.gd` | Pursuit hunting, circling, leaving and despawning |
| `scenes/characters/enemy/zurd_director.gd` | Threat events, waves, safe out-of-view spawning, the cap |
| `scripts/autoload/event_bus.gd` | `threat_level_changed` signal |
| `scenes/ui/hud/zurd_testing_hud.gd` | Threat level, score and Pursuit count |
| `tests/unit/test_zurd_threat.gd` (new) | Threat rules |
| `tests/scene/test_zurd_pursuit.gd` (new) | Spawning and pursuit rules |

## Steps

1. Create `tinker/pursuit-zurds` and commit this plan there.
2. Build the Threat score and its unit tests.
3. Add the Pursuit role and out-of-view spawning.
4. Add hunting, circling, leaving and despawning.
5. Add the HUD readout.
6. Run the full tests, then export `zurd-0.4-tinker-pursuit-zurds-<commit>` with the build script.

Threat only runs in worlds whose director spawns its cast at start, so existing tests that spawn
their own Zurds keep working unchanged.

## Risks

- **Pacing.** Launching is the core activity, so too much launch Threat would punish normal play.
  All numbers are starting points for playtesting.
- **Pop-in.** A fast turn can reveal a Zurd just after it spawns. The minimum distance reduces this
  but can't remove it.
- **Three-wall rig.** "Out of view" uses the current single camera. With three projected walls there
  is much less hidden space, so the check will need to consider every wall camera.
- **Performance.** Up to 12 more Zurds add physics and sight checks. Measure at level 5.
- **Interactions.** Cloud chases, sculpture eating and drive-offs must all still work on a Zurd that
  can leave the world.

## Verification

New automated checks:

- Each provocation raises the score, and the level follows the table.
- Decay waits for the quiet period, and the level holds before dropping.
- Pursuit Zurds don't raise Threat by turning Hostile.
- Every spawn is outside the camera's view, within the distance range and above the ground.
- The cap holds at every level.
- A driven-off or surplus Pursuit Zurd leaves and is removed, and its claims are released.

Then the full test suite, plus a hands-on playtest of the exported build at levels 0 to 5.

## Open questions

1. **What should raise Threat?** Recommended: the table above, where attacking Zurds counts most and
   launching only counts when a Zurd sees it.
2. **What should Pursuit Zurds do when they reach the ship?** Recommended for this build: pressure
   the players by circling and eating nearby objects. Grabbing or shoving the ship is a larger
   feature and could be the next version.
3. **How do players lower Threat?** Recommended: stop provoking Zurds for 10 seconds, then it drains.
   The alternative is also requiring the ship to fly far from the Pursuit Zurds.
4. **Should a driven-off Pursuit Zurd be gone for good?** Recommended: yes, though a later wave can
   replace it while Threat stays up.
5. **Should forming a cloud change Threat?** Recommended: leave it unchanged in this build. It could
   instead act as a release that drops Threat by a level.
6. **Where should Threat be shown?** Recommended: on the testing HUD only for this build, so tuning is
   easy before designing a player-facing display.
7. **Should this version stay on its own branch for now?** Recommended: yes, and update the team's
   design docs and `CLAUDE.md` only if you decide to merge it.
