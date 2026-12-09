# Inspect: strafe with the triggers, deeper zoom, a fainter card

Branch `eben/tinker` (local only). Status: **built 2026-12-09**.

## Goal

Three changes the user asked for on 2026-12-08, after the jiggle / colour / frosted card build
(`5f53855`):

1. **A fainter data card:** lower the card's opacity further.
2. **More zoom:** Y should zoom in further on an inspected cloud.
3. **Strafing:** while a cloud is inspected, the triggers (LT / RT) slide the view left and right, so
   you can look along the collection of objects instead of always looking at the cloud's middle.

## 1. A fainter card

- `card_frost` (how far the view behind the card is washed toward white) goes from 0.35 to
  **0.15**.
- The blur stays, so the card still reads as frosted glass, only clearer. The text stays black.
- Question 1 asks whether to lower the blur too.

## 2. More zoom

- **Today:** `zoom_max` (1.5) does two jobs. It's the zoom limit, and the rest size is worked out so
  that full zoom fills the space beside the card snugly. Raising it alone would make the cloud
  *smaller* at rest.
- **The split:**
  - A new `inspect_fit_zoom` (1.5) takes over the second job: at this zoom the cloud fills the
    space beside the card snugly, as full zoom does now. The cloud's size at rest doesn't change.
  - `zoom_max` becomes only the limit: **4.0**, so Y now zooms to about 2.7× the snug fit. Parts of
    the cloud then go off screen, which is what strafing is for.
- `zoom_speed` (0.6 doublings per second) stays. Getting from rest to the new limit then takes about
  3.3 s of holding Y instead of about 1 s. Question 3 asks.

## 3. Strafing with the triggers

- **Actions:** while inspecting, `ship_strafe_left` / `ship_strafe_right` slide the cloud sideways
  across the view. These are the ship's own strafe actions:
  - On the standard gamepad layout, **RT is `ship_strafe_left` and LT is `ship_strafe_right`**, as
    the ship uses them today. Question 2 asks whether RT should slide the view right here instead.
  - On the keyboard they are Z / C.
- **How it moves:**
  - It moves the cloud in screen space: left and right on screen, whichever way the cloud is turned
    or tilted.
  - The speed eases up and down like the turn (`inspect_turn_ease`).
  - The slide speed is `strafe_speed`, a share of the space's width per second (0.6), so it feels
    the same at any zoom.
- **How far:** up to the cloud's own half-width at the current zoom (as it faces you now), so either
  end of the collection can come to the middle of the view but no further. Zooming out pulls the
  slide back inside the new limit.
- **Turning while slid:** turning and tilting still spin the cloud around its own middle. The slide
  is a shift of the view, so turning a slid cloud swings it. Question 4 asks whether it should turn
  around the point in the middle of the view instead.
- **Going back:** on A (going back to the grid) the slide eases back to 0 with the drift home, as the
  tilt and zoom already do. Select closes everything at once.
- **Where it's read:** only while inspecting, like the other inspect controls. The grid ignores the
  triggers.

## Files

- `scenes/ui/progress_overlay/progress_overlay.gd`: `card_frost`, `inspect_fit_zoom`, `zoom_max`,
  `strafe_speed`, the slide, and `get_inspect_strafe()` for tests.
- `tests/scene/test_progress_overlay.gd`.
- `CLAUDE.md`: the progress overlay paragraph.
- This plan, its plan-log copy and index row.

## Tests (rules, not tuning)

- **Strafing:**
  - Holding `ship_strafe_right` moves the inspected cloud right on screen (its projected middle
    moves right); `ship_strafe_left` moves it left.
  - Held long, it stops at its limit.
  - After A, it's back at 0 once home.
- **Zoom:** the rest size doesn't depend on `zoom_max`. The size at `inspect_fit_zoom` matches
  today's snug fit, and the zoom can go past `inspect_fit_zoom` up to `zoom_max`.
- **Card:** its frost is below 0.35. The existing check (between 0 and 0.5) already holds.

## Verification

1. Run the full suite.
2. Take windowed screenshots at full zoom, slid left and slid right.
3. Commit, build and launch.

## Questions

1. Card: lower only its white wash (0.35 → 0.15) and keep the blur, or also blur less?
2. Triggers: should RT slide the view right and LT left (what most games do), even though RT
   strafes the ship *left* in flight? Or keep the ship's mapping?
3. Zoom: is about 2.7× the snug fit (a limit of 4) the right depth? And should holding Y get there
   faster than the ~3 s it would take at today's zoom speed?
4. While slid, should turning spin the cloud around its own middle (simpler; the cloud swings across
   the view), or around the point in the middle of the view (like orbiting what you're looking at)?
5. Should up / down also slide (a vertical pan), or stay as tilt only?

## Answers (2026-12-09)

1. Same blur strength; only the white wash drops (0.35 → 0.15).
2. Follow the flight controls: `ship_strafe_left` (RT, Z) moves the view left, so the cloud slides
   right on screen; `ship_strafe_right` (LT, C) the other way.
3. A limit of 4 is right, and holding Y gets there faster: `zoom_speed` 0.6 → 1.2 doublings per
   second (about 1.6 s from rest to the limit).
4. Orbit what you're looking at. The view keeps a **focus point** on the cloud (in the model's own
   space) at the middle of the view: strafing moves it along the screen's left-right, and turning,
   tilting and zooming all happen around it. It stays inside the cloud's own box, so either end can
   come to the middle but no further. On A it eases back to the cloud's middle with the drift home.
5. Up / down stay as tilt only.

Tests then check: strafing right moves the cloud left on screen and left the other way; held long,
it stops at the cloud's edge; the focus stays at the middle of the view while turning; after A the
cloud is centred again; the rest size doesn't change with `zoom_max`.
