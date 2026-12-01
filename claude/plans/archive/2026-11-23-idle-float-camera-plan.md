# Idle float camera plan

Status: approved. Branch: `tinker/pursuit-zurds`.

## Goal

When nobody is flying, the ship should feel like a beach ball floating on still water: slowly turning,
rising and falling a little, and tracing its own loose orbit, so the view takes in more of the world.
Any control hands the ship straight back to the player.

## Cause of the backward movement

`PlayerFlightController._get_drift_velocity()` computes the hover drift in world directions, and its
Z wave starts near full strength toward world +Z. The ship starts out facing -Z, so an idle ship at its
starting heading drifts almost straight backward for about the first 17 seconds. The view never turns
during this, so nothing disguises it.

## Proposed behavior

- **Settling:** after the stick is released the ship coasts to a stop and hovers with its small bob and
  no sideways drift. The old world-direction drift is removed.
- **Entering idle float:** after 20 s without input, the float eases in over 3 s.
- **Rotation:** the view turns slowly left or right at 2–5 degrees per second. The rate wanders, and the
  direction occasionally eases through a stop and reverses, so it never looks like a turntable.
- **Orbit:** the ship follows a loose loop with a radius of about 30 m, at up to 1.2 m/s. The loop's
  size and centre change slowly, so it doesn't repeat. Its travel direction is separate from where the
  view points, like a ball turning as it drifts.
- **Swell:** the cockpit bob grows from 0.2 m to about 0.6 m and uses two overlapping waves.
- **Level view:** no pitch or roll, as the Ship-Controls Design Doc requires for the projected room.
- **Taking back control:** any flight, launch, selection or swat control ends the float immediately and
  eases it out in 0.5 s. The ship stays where it is and does not return to where the float began.
- **Safety:** float speed stays below `min_impact_speed` (2 m/s), so a floating ship can't break objects
  off a sculpture. It still slides against terrain and scenery, and it keeps its ground clearance.

This is an early version of the "Idle vista" in Ship-Controls Design Doc §5.5. It does not yet aim at
sculptures.

## Files to touch

- `scenes/characters/player/player_flight_controller.gd`: idle timer, float rotation, orbit, swell,
  removal of the old drift.
- `tests/scene/test_ship_flight.gd`: replace the old drift checks and add the checks below.

## Steps

1. Confirm the tree is clean on `tinker/pursuit-zurds`.
2. Replace the drift with the settle and float stages.
3. Update and add tests, then run the full suite in the build checkout.
4. Commit to the tinker branch and export a new build.

## Tests to add

- An idle ship does not move until the idle delay has passed.
- Once floating, its heading changes and its position traces a path that stays near the orbit.
- It never pitches or rolls, and never reaches `min_impact_speed`.
- Each kind of control ends the float at once.
- The float keeps the ship at or above its ground clearance.

## Risks

- Zurd Shadows keep their spots relative to the ship's heading, so they will sweep around as it turns.
- Objects launched just after the float ends go where the view points, which may have changed since the
  player last looked.
- Continuous turning on large projected walls can feel stronger than on a monitor, so the rates may need
  lowering after playtesting.

## Verification

Run the full test suite, then measure heading, position and speed over several minutes of idle time.
The feel still needs a playtest.

## Decisions (approved 2026-11-23)

1. The float begins after 20 s without input, replacing the 4 s proposed above.
2. The view stays level.
3. Launching, selecting and swatting end the float too.
4. This goes on the current EK build (`tinker/pursuit-zurds`), with no separate branch.
