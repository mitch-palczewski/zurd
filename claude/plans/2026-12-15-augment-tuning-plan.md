# Zurd Augment tuning, round 1 (built)

Branch `EK_Test_Rogue_1.6`. Status: **built 2026-12-15** (approved: "yes begin to build it"); see As built.

Follows the first build of the seven augments (plan `2026-12-15-first-zurd-augments`, commit `3099f90`).
After playtesting, the user asked for the changes below; everything else about the augments stays.

## Goal

1. **Disco-Tec** feels clearly faster, and the screen pulse gives way to a cockpit that shakes, vibrates
   and pops like an idling engine.
2. **Hurried Zurd** (rapid fire) and **Quad Shot** tint the screen magenta while they run; **Fly Paper**
   tints it green. In the last 4 s the tint blinks to warn the end is near.
3. **Grounded Zurd**: Zurds bounce whenever they land, and squash, stretch and wobble as they hop, so
   they're never still.
4. **Augment bricks** bob faster, further and higher.
5. **Every augment lasts 5 s longer.**

## Why Disco-Tec feels no faster today

The ship's top speed is 70 m/s (set in `player_ship.tscn`), and Disco-Tec raises it to 110: only 1.6
times as fast. It takes about 2/3 s to get there (acceleration 60 m/s²). High up, with the ground far
away and no change on screen, 1.6× doesn't read. The fix is more speed, plus something on screen that
says "fast": the dash's widened view (`dash_fov_kick`) is the obvious one.

## Changes

### 1. Durations (`scripts/autoload/toolbox.gd`, `INFO`)

| Augment | Now | New |
|---|---|---|
| Hurried Zurd | 10 s | 15 s |
| Fly Paper | 15 s | 20 s |
| Heavy Clouds | 15 s | 20 s |
| Disco-Tec | 20 s | 25 s |
| Deflation | 20 s | 25 s |
| Quad Shot | 15 s | 20 s |
| Grounded Zurd | 20 s | 25 s |

### 2. Disco-Tec speed (`player_flight_controller.gd`)

- `disco_forward_speed` 110 → **200 m/s** (Q1: 2.9× normal), `disco_acceleration` 60 → **130 m/s²**, so it
  gets there in about 1 s from 70.
- The view widens while flying fast in Disco-Tec by the **full dash amount** (`disco_fov_kick` 15°, Q2),
  scaled by how far over the normal top speed the ship is (none at 70, all of it at 200), easing back
  as it slows when it ends. A dash during Disco-Tec widens it **further**: its own 15° adds on top, as it
  already adds to a dodge's punch (90° base, up to 120° in a Disco-Tec dash).
- Reverse, strafe, rise / sink and turn scales stay (2×, 2×, 1.5×).
- **A dash stacks on Disco-Tec** (Q3): a dash already *adds* its 110 m/s on top of the ship's forward
  speed (it doesn't replace it), so a dash at Disco-Tec speed reaches about 310 m/s, about 1.5× the
  Disco-Tec top speed, as recommended. No change needed; a test proves it stacks.

### 3. Disco-Tec look: idling engine instead of the pulse

- Remove the Disco-Tec world pulse (`SculptureFx._disco_tween`, `is_disco_pulsing`, `_set_disco`;
  cloud payoffs keep their pulse).
- New `CockpitRumble` script on the ship (`scenes/characters/player/cockpit_rumble.gd`), driving
  `Cockpit/Interior` (the ship's bottom and the launch pedestal) while Disco-Tec runs:
  - **Vibrate:** a fast, small jitter of position (`rumble_amount`, about 2–3 cm, at about 25 Hz,
    from noise so it doesn't look like a sine).
  - **Shake:** a slower, larger sway on top (about 3 Hz), like an engine's idle rock.
  - **Pop:** every `pop_interval` (random 0.4–1.2 s) a quick kick: the interior jumps up a few cm
    and swells 2–3% for 0.1 s, easing back, like a backfire.
  - Eases in over 0.3 s and out over 0.5 s.
  - Only the interior moves. The camera never shakes or rolls (Q4: yes).
  - It adds to the interior's existing lean / bank / dodge tilt rather than replacing it: the
    rumble is applied as an offset the flight controller's tilt code leaves alone (a child pivot
    `Interior/Rumble` holding the bottom and pedestal, or an offset added after the lean is set; I'll
    pick whichever keeps the lean code untouched).
- The 2D HUD (compass, wanted pips) doesn't move (Q5: no).

### 4. Screen tint for Hurried Zurd, Quad Shot and Fly Paper (`scenes/ui/hud/ship_hud.gd`)

- A full-screen rect on the ship HUD, **an even wash over the whole screen** like classic Doom's
  power-up tints (Q7), under the red exhaustion vignette and the HUD's marks (Q13).
- Colours: magenta `#FF20E0` for Hurried Zurd and Quad Shot, green `#40FF40` (the Fly Paper aura's
  green) for Fly Paper. One `augment_tint` setting per augment, so any augment can be given a tint
  later (Heavy Clouds, Deflation, Grounded Zurd and Disco-Tec have none; Q6: yes).
- **Strength:** `augment_tint_alpha` **15%** over the whole screen (Q12). Fades in over 0.3 s when the
  augment starts and out over 0.3 s when it ends.
- **Ending warning:** from `augment_warn_time` (4 s) left, the tint blinks: it dips to
  `augment_blink_low` (35% of its strength) and back, `augment_blink_rate` (3 a second, steady, Q8: as recommended),
  soft (a smooth wave, not on / off).
- Reads `ZurdAugments.get_active()` / `get_time_left()` each frame. The clock already stops in menus,
  so the tint holds still while paused (the HUD is hidden then anyway).
- If the red exhaustion vignette is up at the same time (Hurried Zurd starts with the meter empty, but
  the meter can fill again), both draw, red over the tint.

### 5. Grounded Zurd (`scenes/characters/enemy/zurd.gd`)

- **Bounce on every landing:** drop the "settled" rule (after the first landing, hops land dead).
  Every landing bounces by `grounded_bounce` (0.7 for the fall from the sky), and a hop's landing by
  `hop_bounce` (**0.45**, Q11: as recommended), so a hop ends in one or two small bounces before the next hop. A bounce
  smaller than `grounded_rest_speed` still ends it (so it doesn't buzz on the ground forever).
- **Squash and stretch** (the mesh only, never its collision shapes, like the sculpture jiggle):
  - Landing: squashes flat (`land_squash`, about 30% shorter and 15% wider) for 0.15 s, springing
    back with a little overshoot, harder for harder landings.
  - Take-off: stretches tall (about 20%) for 0.12 s.
  - In the air: eases back to round.
  - On the ground between hops: a gentle wobble (a breathing squash of 4–6% at about 2 Hz, each Zurd
    at its own phase), so it's never completely still.
- Works with Deflation at the same time: the squash multiplies the shown size.
- When Grounded Zurd ends, the squash eases back to round.

### 6. Augment bricks (`scenes/pickups/ship_ability_brick.gd`)

- `bob_height` 4 → **8 m** each way (16 m in all), `bob_period` 6 → **4 s** (Q9: yes).
- Higher travel means the brick's lowest point is lower, so placement (which already measures from
  the lowest point of the bob, `min_height` 3 m over the ground) keeps it out of the ground; no
  change needed there. A brick's highest point rises to 150 + 16 m.
- `turn_speed` 0.8 → **1.2 rad/s** (Q10: yes).

## Files to touch

- `scripts/autoload/toolbox.gd` (durations)
- `scenes/characters/player/player_flight_controller.gd` (speed, FOV), new
  `scenes/characters/player/cockpit_rumble.gd` and `player_ship.tscn` (the rumble node)
- `scenes/sculpture/sculpture_fx.gd` (remove the Disco-Tec pulse)
- `scenes/ui/hud/ship_hud.gd` (the tint)
- `scenes/characters/enemy/zurd.gd` (bounces, squash and stretch)
- `scenes/pickups/ship_ability_brick.gd` (bob)
- `CLAUDE.md` (the Zurd Augments and bricks bullets)
- Tests (below)

## Tests

- `tests/unit/test_toolbox.gd`: the "lasts 10 to 20 s" check becomes 15 to 25 s.
- `tests/scene/test_zurd_augments.gd`:
  - Disco-Tec: the ship gets well past its normal top speed and the view widens; the world no longer
    pulses; the cockpit interior moves while it runs and is back at rest after it ends; the camera
    doesn't move with it.
  - Tint: Hurried Zurd and Quad Shot show a magenta tint, Fly Paper a green one, the others none; in
    the last 4 s the tint's strength changes over time (blinks), before that it's steady; none after
    it ends.
  - Grounded Zurd: a Zurd bounces after a hop's landing (rises again before the next hop); its mesh
    scale changes while on the ground (never static) and its collision shapes don't.
- `tests/scene/test_ship_ability_bricks.gd`: unchanged (it checks against `bob_height` and
  `bob_period`, whatever they are).

## Verification

1. Run the full suite; commit; build `ek-test-rogue-1-6`; launch.
2. In EK Test, F11 to each augment and try it: Disco-Tec should feel fast and the cockpit should
   rumble; magenta and green tints show and blink for the last 4 s; Grounded Zurds bounce and wobble;
   bricks bob visibly.

## Risks

- **160 m/s near the edge of the play area:** the area is 1500 m around the middle, so the ship
  crosses it in under 20 s; the play-area edge already stops it.
- **Rumble and the lean code:** both move the interior. Keeping the rumble on its own child node
  avoids a fight.
- **Bouncy Zurds on slopes** may bounce downhill further than they hop; friction stays, so it should
  settle. Watch for it.

## Questions

1. Disco-Tec top speed: 160 m/s (2.3× normal)? Or higher, 200 (2.9×)?
2. Widen the view in Disco-Tec like a dash does (yes recommended), and by how much: **half the dash's
   kick** at full Disco-Tec speed (recommended, so a dash still feels bigger), or the full kick?
3. A dash during Disco-Tec is slower than Disco-Tec flight. Should a dash during Disco-Tec still dash
   at its own speed (it would slow the ship down), or **dash at Disco-Tec speed plus a boost**
   (recommended: the dash's speed becomes 1.5× the Disco-Tec top speed while it runs)?
4. Shake only the cockpit interior (the ship's bottom and the launch pedestal), **not the camera**
   (recommended: the camera shaking would shake the whole projected view)?
5. Also jiggle the 2D HUD (compass, wanted pips, testing readout) with the rumble? Recommended **no**.
6. Only Hurried Zurd, Quad Shot and Fly Paper get a tint for now (as asked), the other four none?
   Recommended **yes**.
7. Tint shape: an **edge vignette** like the exhaustion red, clear in the middle (recommended, so the
   view stays readable), or an even wash over the whole screen? And strength **25%** at the edges?
8. Blink in the last 4 s: **3 a second**, dipping to 35% (recommended), or slower (2 a second)? And
   should it speed up as the end gets closer (recommended **no**, keep it steady)?
9. Bricks: "faster, longer and higher": **8 m each way (16 m in all), a full rise and fall every 4 s**
   (now 4 m each way every 6 s)? That's twice as high and 1.5× as fast.
10. Bricks: turn faster too? Recommended **yes, 0.8 → 1.2 rad/s**.
11. Grounded Zurd hops: a hop lands with **one or two small bounces** (`hop_bounce` 0.45), recommended;
    or bouncier (0.6, three or four bounces)?

## Answers (2026-12-15)

1. 200 m/s.
2. The full amount; a dash during Disco-Tec widens the view even more.
3. Yes, make it stack. (A dash already adds its speed on top of forward flight, so it does: about
   310 m/s.)
4. Yes, only the cockpit.
5. No.
6. Yes.
7. No: a full-screen overlay for now, like classic Doom.
8. As recommended: 3 a second, dipping to 35%, steady.
9. Yes: 8 m each way, every 4 s.
10. Yes: 1.2 rad/s.
11. As recommended: `hop_bounce` 0.45.

## Follow-up questions

12. A tint over the whole screen for 15–25 s is a lot stronger than one at the edges. Strength
    **15%** (recommended: clearly magenta or green, the world still readable), or stronger, 25%?
13. Draw it over the world but **under the HUD's marks** (compass, wanted pips, sculpture markers,
    the testing readout), so they keep their own colours (recommended), or over everything?

## Answers to the follow-ups (2026-12-15)

12. 15%.
13. Yes: over the world, under the HUD's marks.

Nothing is open.

## As built (2026-12-15)

All of it, in one commit. Full suite: 438 tests, 2949 checks, PASS (one test rewritten, one added).

- **Durations:** 15, 20, 20, 25, 25, 20, 25 s (`Toolbox.INFO`); the toolbox test's range is now 15 to 25 s.
- **Disco-Tec:** `disco_forward_speed` 200, `disco_acceleration` 130, `disco_fov_kick` 15° scaled by
  `get_overspeed()` (forward speed between 70 and 200), added to the dash's and a dodge's widening. The
  test checks a dash during Disco-Tec goes past 255 m/s and widens the view further. The world pulse code
  is gone from `SculptureFx` (`_disco_tween`, `_set_disco`, `_apply_payoff`, `is_disco_pulsing`); the
  cloud payoff is back to its single strength.
- **Cockpit rumble:** `CockpitRumble` (`scenes/characters/player/cockpit_rumble.gd`), a node on the ship
  pointed at `Cockpit/Interior`. It sets the interior's position and scale only (the flight controller
  sets its rotation), so no extra pivot node was needed. Simplex-noise vibration (2.5 cm, rate 25), a
  sine rock (4 cm up and down at 3 a second, 2 cm side to side at half that), and pops every 0.4–1.2 s
  (6 cm up, 3% swell, 0.12 s).
- **Tint:** a `ColorRect` (`AugmentTint`) added first on the ship HUD, so the exhaustion vignette and
  the marks draw over it; the Zurd testing HUD is its own layer above. The blink is a cosine wave
  timed by the augment's own clock, so it freezes with it.
- **Grounded Zurd:** the "settled" rule is gone. The wait for the next hop runs from the first touch
  of the ground through the bounces, and the hop leaves from the ground. Squash is a damped spring
  (5 wobbles a second, damping 0.3) on the mesh's scale, along the Zurd's own axes (a Zurd that
  tumbled as it fell squashes along its tilt). A landing squashes it by up to `land_squash` (30%),
  in proportion to its speed into the ground up to 15 m/s.
- **Bricks:** 8 m each way, every 4 s, turning at 1.2 rad/s. **Fixed on the way:** the first brick
  placed measured its height with a built-in 4 m bob and 3 m half-size (there was no brick yet to read
  them from). With an 8 m bob, the first brick could have sat 4 m too low. `ShipAbilityBricks` now reads
  both from the brick scene's own settings (`_get_brick_settings`).

**After playtesting (2026-12-15):** the tint was too subtle at 15%; `augment_tint_alpha` is now 25%.
