# Zurd independent altitude plan

Status: awaiting review. Branch: `tinker/pursuit-zurds`.

## Goal

Zurds near the player should choose their own height. When the ship rises or sinks, they should not
rise or sink with it in step.

## Cause

Godot's up axis is Y, so this is the Zurds' Y position. Two things tie Shadow and Pursuit Zurds to it:

1. `Zurd.get_ship_spot()` places their home at the ship's height plus a fixed `ship_height`.
2. `_process_home()` and `_process_pursuit()` add the ship's whole velocity to theirs as `carry`,
   including its vertical speed, so they copy every rise and sink on the same frame.

Grazers and Sentinels are not tied to the ship's height. Grazer packs do roam at one fixed height each.

## Proposed behavior

- Shadow and Pursuit Zurds still follow the ship across the map (X and Z).
- Each keeps its own `cruise_y`, a world height that belongs to that Zurd.
- Every 6–14 s (random per Zurd) it picks a new height within ±70 m of where the ship is at that moment.
- It eases toward that height at its own speed, 4–10 m/s (random per Zurd).
- If the ship gets more than 120 m above or below it, it picks a new height early, so it can't be
  left behind for good. It still climbs at its own speed and at its own moment.
- Ground clearance still applies, so no Zurd is sent into the terrain.
- Eating, hunting, swats, the cloud chase and swooping keep working. A swoop returns to the Zurd's own
  height rather than the ship's.

## Files to touch

- `scenes/characters/enemy/zurd.gd`: `cruise_y`, its update, `get_ship_spot()`, horizontal-only `carry`.
- `scenes/characters/enemy/zurd_role.gd`: the height tunables, so each role can differ.
- `data/zurd_roles/shadow.tres`, `data/zurd_roles/pursuit.tres`: their values.
- `scenes/characters/enemy/zurd_director.gd`: start `cruise_y` when a Shadow or Pursuit Zurd spawns.
- `tests/scene/test_zurds.gd`, `tests/scene/test_zurd_pursuit.gd`: update checks that assume the old
  height, and add the checks below.

## Steps

1. Confirm the tree is clean.
2. Add `cruise_y` and its update, and use it in `get_ship_spot()`.
3. Remove the vertical part of `carry` for Shadows and Pursuit Zurds.
4. Update and add tests, then run the full suite.
5. Commit to `tinker/pursuit-zurds` and export a new build with the build script.

## Tests to add

- When the ship rises, a nearby Shadow and Pursuit Zurd do not copy its vertical movement.
- They still follow the ship horizontally.
- Two Zurds choose different heights over time.
- After the ship climbs past the limit, a Zurd eventually closes the height gap.
- A Zurd's home height never falls below ground clearance.

## Risks

- Zurds may sit above or below the camera's view more often, because the camera never pitches. The
  ±70 m band may need tightening after playtesting.
- A fast climb can briefly leave Zurds behind. That is the intended feel, but it lowers pressure from
  Pursuit Zurds during climbs.

## Verification

Run the full test suite, then measure Zurd and ship height over a scripted climb and descent to confirm
they no longer move in step. The feel still needs a playtest.

## Decisions (approved 2026-11-22)

1. The height range is ±70 m around the ship.
2. Grazer packs also drift up and down slowly while roaming (±45 m around their starting height).
3. Driven-off Zurds climb or dive as they flee, a random mix of both.
