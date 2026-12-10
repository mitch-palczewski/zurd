# Dodge: double-tap a trigger to bank and dart sideways

Branch `eben/tinker` (local only). Status: **built** (2026-12-10). Answers in the two rounds below; round 2: 7 a dodge costs 5,
8 blocked while exhausted, 9 yes and yes (no stun; a charge's bump misses while dodging), 10 (b) a
field-of-view punch (`dodge_fov_kick` 8°, `dodge_fov_time` 0.45 s).

**Retuned after playtesting (2026-12-10):** the user asked for a longer, more sustained dodge and a
less dramatic bank. It is now 45 m over 0.75 s, holding its speed and easing out at the end
(sin(t·π/2) in place of 1 − (1 − t)²). The bank is 18° and the field-of-view punch lasts 0.8 s. Then the dodge cost was doubled to 10 (2026-12-10).

## Goal

Double-tapping a strafe trigger quickly makes the ship dart a short distance in that trigger's
direction, banking hard as it goes, then settle back into normal flight.

It follows the strafe mapping (Ship-Controls Design Doc §6.1):
- **RT** (`ship_strafe_left`) dodges left.
- **LT** (`ship_strafe_right`) dodges right.
- On the keyboard, Z dodges left and C right.

## How it works

All the changes are in `PlayerFlightController`
(`scenes/characters/player/player_flight_controller.gd`).

1. **Detecting the double tap:**
   - A tap is the action going from released to pressed (`Input.is_action_just_pressed`). The
     triggers are analog, so this counts the trigger crossing its action deadzone.
   - Two taps of the same action within `dodge_tap_window` (0.3 s) start a dodge.
   - Tapping the other trigger in between cancels the pair.
   - The second tap still strafes as it does today. The dodge adds to that, not in place of it.
2. **Moving the ship:**
   - A dodge moves the ship `dodge_distance` (30 m) sideways over `dodge_time` (0.35 s).
   - It goes fast at first and eases out, so it reads as a snap, not a slide.
   - It's added to the velocity like the Zurds' knocks, so `move_and_slide` still stops it at walls
     and ground.
   - It is sideways only, relative to the ship's facing when the dodge started.
3. **Banking:**
   - The cockpit interior rolls `dodge_bank_degrees` (40°) toward the dodge, then eases back over
     `dodge_bank_return` (0.4 s).
   - This adds to the turn and strafe banks.
   - **The camera never rolls.**
4. **No cooldown:** dodges can be spammed. Each costs stamina, and a dodge shakes off a latched
   Zurd (see questions 7–9).
5. **Idle float:** a dodge ends the ship's idle float, like any control.
6. **Exports:** a new *Dodge* group holds every number above. They are starting points for playtesting.

## Tests

In `tests/scene/test_ship_flight.gd`:
- **A double tap dodges:**
  - A quick double tap of strafe right moves the ship clearly more to its right than one tap of
    the same length does.
  - It doesn't turn the ship, and the camera doesn't roll.
  - The interior leans right.
  - The ship ends at about `dodge_distance` beyond a plain strafe.
  - Left dodges left.
- **Slow taps don't:** two taps further apart than `dodge_tap_window` don't dodge.
- **Mixed taps don't:** a left tap then a right tap don't dodge.
- **Spamming:** back-to-back double taps each dodge, each paying stamina.
- **Exhausted:** an exhausted ship follows answer 8.
- **Shaking off:** a dodge makes a latched Zurd let go.

The full suite must pass.

## Docs

- Update `CLAUDE.md`: the input line and Player → Flight.
- Add a dated note to the Ship-Controls Design Doc.
- Copy this plan to the plan log.

## Verification

1. Run `git status`: the tree should be clean.
2. Build it and run the full suite.
3. Commit locally and make a build.
4. Launch it and try it on the 8BitDo and the keyboard.

## Risks

- **Tap feel on analog triggers:** a light pull may never cross the deadzone, and a fast one may
  bounce. If double taps are missed or doubled, tune the deadzone or the window.
- **Strafe and dodge together:** strafe is 50 m/s at full pull, so a 12 m dodge on top of a held
  strafe may hardly show. See question 1.
- **The arcade kit:** a learned layout must bind both strafe actions to buttons for the arcade kit
  to dodge.

## Answers (2026-12-10)

1. **Make it significant and noticeable.** New guess: `dodge_distance` 30 m over `dodge_time`
   0.35 s. That peaks near 170 m/s, more than three times full strafe.
2. **The camera never rolls.** Only the interior banks, more dramatically: `dodge_bank_degrees` 40°.
3. **Yes, it costs launch stamina.** The amount is question 7.
4. **It shakes off a latched Zurd.** How it lets go is question 9.
5. **Asked what a "camera kick" is.** Answered in chat; the choice is question 10.
6. **Dodges can be spammed.** No cooldown. After a dodge the tap count starts again, so four quick
   taps make two dodges. Only stamina limits it.

## Open questions (round 2)

7. **Stamina per dodge:** a swat costs 6 and a launch 13; the meter holds 100 and drains 15 a
   second. I'd make a dodge 8, so about a dozen quick dodges exhaust the ship. Is that right?
8. **While exhausted:** should dodging be blocked (my default), or still allowed for free with a
   wait, like swats (one every 0.75 s)?
9. **Shaking off a Zurd:**
   - A dodge throws a latched Zurd off the ship's far side at `let_go_speed`, and it waits its
     usual `latch_cooldown` before attacking again.
   - **Proposed:** no stun and no extra anger, because it isn't a swat. Is that right?
   - Should a dodge also make a charging Zurd's bump miss?
10. **Camera kick:** should the dodge add one, and if so which?
    - (a) None.
    - (b) A brief widening of the field of view, like a speed rush (my suggestion).
    - (c) The camera lagging a few metres behind the dodge and catching up.
    - (d) Both (b) and (c).
