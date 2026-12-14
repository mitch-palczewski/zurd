# The dash loses the Zurds that follow the ship

Status: **built** 2026-12-13 (answers below). Branch `EK_Test_Rogue_1.2`.

## Goal

The dash should let the players outrun the Zurds: to get to a sculpture first, or to make a new
chance somewhere else. Today it doesn't (2026-12-13 playtest: "they seem to teleport directly to my
position"), because the Zurds whose home is the ship are as fast as the dash:

- **Shadows** swoop back at `swoop_speed` (90 m/s, the dash's top speed) after `view_lost_time`
  (1.5 s) out of view, carrying the ship's velocity too.
- **Pursuit Zurds** fly to their spot by the ship at their role's `travel_speed` (70 m/s), and new
  ones spawn `pursuit_spawn_distance` (120-250 m) from the ship, out of view, wherever it went.
- The dash covers `dash_distance` (180 m); outside it the ship tops out at 18 m/s. So three dashes
  buy a few seconds, and the Zurds come back from off screen at full speed, which reads as teleporting.

Lured packs and Grazers aren't the problem: they stay with their sculpture or pack.

## The rule

A dash makes the Zurds that follow the ship **lose track of it** for `dash_lose_time` (7 s, a new
director export), counted from the latest dash, so chained dashes keep it going.

While the ship is lost (`ZurdDirector.is_ship_lost()`, `get_ship_lost_left()`):

1. **Shadows** don't swoop back and don't hold their spot by the ship. They wander where they are,
   at their own `travel_speed`, without carrying the ship's velocity.
2. **Pursuit Zurds** don't fly to their spot by the ship; they wander where they are too.
3. **Hostile Zurds of every role still go for objects they see**, measured from themselves, as now.
   So a Shadow left at your old sculpture keeps chewing it; it just doesn't follow you.
4. **No new Pursuit Zurds spawn** near the ship: the wave timer holds until the ship is found again.
5. **Ship attacks:** a Zurd flying at the ship to charge or latch on gives up, as when it loses sight
   of the ship (it waits its cooldown). Latched Zurds are already dispatched by the dash.
6. **The wanted level isn't touched.** It still decays as usual (`quiet_time`, `decay_rate`), so
   staying lost and quiet is also how it drains.

When the time is up they pick up the ship's trail again (see question 2 for how fast).

The testing HUD gets a line: "ship lost: 7 s" while it runs.

## Files

- `scenes/characters/enemy/zurd_director.gd`: `dash_lose_time`, watching the ship's
  `flight_controller.dash_count` for a new dash, `is_ship_lost`, `get_ship_lost_left`, holding the
  Pursuit wave timer.
- `scenes/characters/enemy/zurd.gd`: `_process_home` (Shadows and Pursuit Zurds wander in place
  while lost), `_update_view` (no swoop while lost), ship attacks giving up.
- `scenes/ui/hud/zurd_testing_hud.gd`: the "ship lost" line.
- `CLAUDE.md`: the dash and the director's paragraphs.

## Tests (`tests/scene/test_zurd_attacks.gd` or a new `test_dash_lose.gd`)

- After a dash, an out-of-view Shadow doesn't swoop back for `dash_lose_time`, then does.
- A Pursuit Zurd far from its spot stays put while the ship is lost.
- No Pursuit wave spawns while the ship is lost, even when one is due; it comes once it's found.
- A second dash during the window restarts it.
- A Hostile Shadow near a loose object still goes for it while the ship is lost.
- A Zurd flying at the ship to attack gives up on a dash.

## Risks

- **Too strong an escape:** with 3 chained dashes, a 10 s window from the last dash plus the dash
  time lets the players lose every follower for ~17 s. That's the point, but tune `dash_lose_time`.
- **The world may feel empty after a dash:** the Shadows are left behind until the window ends.
- **The return still looks like a teleport** if they come back at 90 m/s from off screen (question 2).

## Questions

1. Is 10 s from the latest dash about right for `dash_lose_time`?
2. When the window ends, how should they come back? (a) as now: Shadows swoop at 90 m/s, Pursuit
   Zurds at 70; (b) at a slower "searching" speed for the trip back, e.g. 40 m/s for both, so you see
   them coming and keep your head start a little longer (my recommendation); (c) not at all for the
   Pursuit Zurds: they leave, and the wave sends fresh ones later.
3. Should replacements for dispatched Shadows and Grazers (which also spawn near the ship) wait out
   the window too, like the Pursuit waves? I'd say yes.
4. Should a dash that's done in plain view of a Zurd still lose it, or only Zurds that are out of view
   or left far behind (say 150 m+) when the dash ends? Simplest: every follower, always.

## Answers (2026-12-13)

1. `dash_lose_time` **7 s**, counted from the end of the latest dash.
2. **(b)**: when the window ends, Shadows and Pursuit Zurds head back at a searching speed,
   `lost_return_speed` (40 m/s), until they reach their spot by the ship; then as usual.
3. **Yes**: replacements for dispatched Shadows and Grazers, and Zurds returning after a blast, wait
   out the window too. Nothing spawns near the lost ship.
4. **Every follower**, in view or not.

## Retuned after playtesting (2026-12-13)

- `dash_lose_time` 7 → **12 s**.
- The dash itself (`PlayerFlightController`): `dash_distance` 180 → **270 m**, `dash_speed` 90 → **110 m/s**
  (about 3.0 s per dash, was 2.6 s). The cost stays 45.
