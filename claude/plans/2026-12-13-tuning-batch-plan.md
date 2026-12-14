# Tuning batch: longer eaten float, 3-swat Zurds, dash dispatches, blast counts, red-screen exhaustion

Status: **built** 2026-12-13 (answers below). Branch `EK_Test_Rogue_1.2`.

## 1. The eaten object floats for 2.5 s

`LaunchPreview.consume_time` 1.5 → 2.5. The next object still pops up at once; stacked eats still
float off together. (The arsenal-drain plan said 1.5; this replaces it.)

## 2. Zurds take 3 swats, not 5

`Zurd.dispatch_swats` 5 → 3. A dodge or dash shaking a latched Zurd off, a swat and a ram all count as
one swat, as now, so every route to a dispatch gets shorter. The health bar shows 3 boxes.

- The wounded-head steps (`wound_lods`, [0, 5, 6, 7, 8, 9]) still work: it would show the whole head,
  then levels 5 and 6, and its coarsest (9) once dispatched. See question 1.

## 3. Dashing into a Zurd dispatches it in one hit

Today a ram counts as one swat, dash or not (`PlayerShip._on_flight_impact`). New: while the ship is
dashing (`is_dashing`), a Zurd it hits is dispatched at once: thrown along the hit, dazed, shrinking
away; it counts as a dispatch (reward counter, wanted score, respawn) like any other.

- A new `Zurd.take_dash_hit(velocity)` dispatches it, even if it's stunned or immune from a swat just
  now (see question 2), but not one already on its way out.

## 4. Zurds the cloud blast drives off count as dispatched

**Today they don't**: `expel` drifts them off without the `zurd_dispatched` signal, so they don't count
toward the stamina rewards. New: every Zurd the blast **expels** adds 1 to `zurds_dispatched` (and so to
the reward: +10 stamina every 10, up to 50). Calm Grazers the blast only knocks away (they stay) don't
count.

- Only the count changes. No extra respawn (the blast's calm already brings them back) and no wanted
  score (the blast resets it to 0 anyway).
- Rewards will come faster: a blast near a busy fight can expel 5-10 Zurds at once.

## 5. Exhaustion pulses the whole screen red

While the ship is exhausted (`LaunchStamina.is_exhausted`), a red tint over the whole view pulses with
the dashboard's pulse (`get_lockout_pulse`: every `lockout_pulse_time`, fading as the meter empties).
A `ColorRect` on the ship HUD, under the HUD's pips and markers, its alpha set each frame:
`exhausted_screen_alpha` (0.25) × the pulse. The pause menu, the progress overlay and the cards hide
it with the rest of the HUD. The dashboard's own pulse stays.

## Files

- `scenes/characters/player/launch_preview.gd` (1), `scenes/characters/enemy/zurd.gd` (2, 3),
  `scenes/characters/player/player_ship.gd` (3), `scenes/characters/enemy/zurd_director.gd` (4),
  `scenes/ui/hud/ship_hud.gd` / `.tscn` (5), `CLAUDE.md`.

## Tests

- 3: a dash into a fresh Zurd dispatches it at once; an ordinary ram still counts one swat.
- 4: a blast that expels Zurds adds them to `zurds_dispatched`; a knocked-away calm Grazer doesn't.
- 5: the red tint is clear while not exhausted and shows while exhausted.
- Tests that swat a Zurd 5 times to dispatch it read `dispatch_swats`, or are updated to.

## Risks

- 3 swats and a one-hit dash make Zurds a lot easier to clear; with the blast counting too, the
  stamina rewards (to +50) could be won in a few clouds.
- A 25% red flash every pulse may be tiring to look at; it's a placeholder to tune.

## Questions

1. Wounded heads with 3 swats: keep the steps as they are (whole, 5, 6, then 9 once dispatched), or
   spread them so each swat drops more (whole, 6, 8, then 9)?
2. Dash: should it dispatch a Zurd that's stunned (normally immune to swats for a moment)? And the
   latched Zurds a dash throws off: dispatch them too, or keep them only thrown off as now?
3. Blast count: should Pursuit Zurds the blast expels also count (they're counted when swatted out)?
   I'd say yes, every expelled Zurd.
4. Red screen: a flat tint over the whole view at up to 25%, or a vignette (red at the edges, clear in
   the middle) so the view stays readable? And keep the dashboard pulse too?

## Answers (2026-12-13)

1. Spread them: `wound_lods` [0, 6, 8, 9] (whole, 6, 8, then 9 once dispatched).
2. The dash is the ultimate: it dispatches every Zurd it touches, stunned or not, and every Zurd
   latched on when it starts (in place of only throwing them off).
3. Yes: every Zurd the blast drives off counts, Pursuit Zurds too.
4. A vignette at up to 25%: red at the edges, clear in the middle. The dashboard keeps its own pulse.

## Rolled back after playtesting (2026-12-13)

- **Part 2:** Zurds take 5 swats again, with the old wound steps (`wound_lods` [0, 5, 6, 7, 8, 9]).
- **Part 4:** Zurds the cloud blast drives off don't count toward the stamina rewards: only the
  players' own swats, rams and dashes do. The test now checks they don't count.
- Kept: the 2.5 s float, the dash dispatching (rammed and latched Zurds, which still count toward the
  rewards), the red vignette.
