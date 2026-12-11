# Vertical dodge: double-tap rise or sink to dart up or down

Branch `eben/tinker` (local only). Status: **built** (2026-12-10). Answers: 1 not answered, so the default 25 m; 2 a 12° nose tilt, and the camera tips a little more (`vertical_dodge_camera_degrees` 4°); 3 the default (stop at the limit, still costs); 4 yes.
Builds on `2026-12-10-dodge-plan.md` (the sideways dodge, built and tuned).

## Goal

The sideways dodge's principles, applied up and down:
- A quick double tap of **Y** (`ship_rise`, Shift on the keyboard) darts the ship upward.
- A quick double tap of **B** (`ship_sink`, Ctrl) darts it downward.

## How it works

All the movement changes are in `PlayerFlightController`.

1. **Taps:**
   - Rise and sink get the same double-tap detection as the triggers, in the same
     `dodge_tap_window` (0.3 s).
   - Each pair uses itself up.
   - A tap of any other dodge control replaces the waiting one.
   - The taps still rise and sink a little as they do today.
2. **One dodge, any direction:**
   - `dodge()` takes a direction: right, left, up or down.
   - A new dodge replaces the one under way, as sideways dodges already do.
   - Movement, stamina cost, the field-of-view punch and the Zurd effects stay shared.
   - A dodge stays a short burst on top of normal flight.
3. **Distance and speed:** sideways stays at 45 m over 0.75 s. Vertical gets its own
   `vertical_dodge_distance` (see question 1) and uses the same time and easing.
4. **Limits:**
   - The altitude ceiling and the ground clearance still hold.
   - A dodge into either one stops at it, as the normal rise and sink already do.
5. **Lean:**
   - A sideways dodge banks the interior.
   - A vertical one tilts its nose: up while rising, down while sinking, by
     `vertical_dodge_tilt_degrees`, easing back like the bank.
   - The camera only pitches with rise and sink as it does today. See question 2.
6. **Cost:** 10 stamina, the same as a sideways dodge (`dodge_cost`). An exhausted ship can't dodge.
7. **Zurds:** a vertical dodge also shakes off a latched Zurd (left behind above or below) and makes a
   charge's bump miss.

## Tests

In `tests/scene/test_ship_flight.gd`:
- **Up and down:** a dodge up and a dodge down move the ship about `vertical_dodge_distance` without
  turning or moving it sideways. The interior's nose tilts the right way, and the camera doesn't roll.
- **Double taps:** a double tap of rise dodges up, and one of sink dodges down. Slow taps, or rise
  then sink, don't.
- **Ceiling:** a dodge up just below the altitude ceiling stops at the ceiling.
- **Stamina:** a vertical dodge costs `dodge_cost`, and an exhausted ship can't dodge.
- **Zurds:** one test in `test_zurd_attacks.gd` checks that a vertical dodge also shakes a latched
  Zurd off.

The existing sideways tests stay. The full suite must pass.

## Docs

- Update CLAUDE.md: the input line and Player → Flight.
- Update the Ship-Controls Design Doc note.
- Copy this plan to the plan log.

## Risks

- **Room to move:** the ship flies between its ground clearance and a 120 m ceiling, so a big
  vertical dodge often hits a limit. That's why question 1 offers a shorter distance.
- **Y and B while inspecting a cloud:** they zoom there. The game is paused then and flight doesn't
  run, so they can't dodge.

## Open questions

1. **Distance:**
   - The same 45 m as sideways?
   - Or shorter, e.g. 25 m (my default), since the ship has only about 120 m of height to play in?
2. **Lean and view:**
   - The interior's nose tilts into the dodge. Is 12° right? The bank is 18°, and a nose tilt reads
     stronger.
   - Should the camera also pitch a little more during a vertical dodge (it already looks up and
     down slightly with rise and sink)? Or stay as it is (my default)?
3. **At a limit:**
   - A dodge into the ceiling or the ground stops at it (my default) and still costs stamina.
   - Or should a dodge with less than half its distance of room be refused and cost nothing?
4. **The same Zurd effects and cost** as sideways (shake off, bump misses, 10 stamina)? I assume yes.
