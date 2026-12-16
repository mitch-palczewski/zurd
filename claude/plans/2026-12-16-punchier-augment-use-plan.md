# Punchier augment use (plan 2026-12-16-punchier-augment-use)

Status: **built** (answers in 2026-12-16). Branch `EK_Test_Rogue_1.7`.

## Goal

Using a Zurd Augment should hit harder:

1. **Back to the game at once.** Answering Yes on "Use Augment?" closes the progress overlay straight
   away. The game runs again and the augment starts.
2. **A burst over live play.** The world first goes **dramatically super-saturated for 1 s**, held. Then
   it plays **the cloud payoff's pulses for 2 s more**. All of this happens over free gameplay, not
   behind the blurred, paused menu.

The way it works today goes away: the overlay stays open, the world is drawn live behind the blur, it
pulses while paused for 2.4 s, and only then does the overlay close by itself.

## Files to touch

- `scenes/sculpture/sculpture_fx.gd`:
  - A new **Augment Burst** export group:
    - `burst_hold_time` (1.0 s)
    - `burst_saturation` (5.0; the cloud beats peak at 3.0)
    - `burst_brightness` (1.25)
    - `burst_contrast` (1.2)
    - `burst_pulse_time` (2.0 s)
  - A new `augment_burst()` that runs on the same payoff tween and environment copy as a cloud:
    1. Snaps to the burst peak (over `payoff_edge_time`) and holds it for 1 s.
    2. Plays cloud-style beats that fill `burst_pulse_time`.
    3. Ends at the normal look.
  - It runs only while the game runs (not while paused), so it is seen over play.
  - `_set_payoff` gets the peak values as arguments, so one setter serves both effects.
  - It counts as `is_payoff_playing()`, so the unlock card waits for it as it waits for a cloud's.
  - A cloud forming meanwhile replaces it, as cloud payoffs already replace each other.
- `scenes/ui/progress_overlay/progress_overlay.gd`, in `answer_use(true)`:
  1. Uses the token and queues its augment.
  2. Asks `SculptureFx` for the burst.
  3. Closes the overlay at once. The game unpauses at the end of that frame (`set_deferred`, as the
     unlock card does), so the X press that answered Yes doesn't also fire a launch.
  - Removed: `_pulse_world`, `_close_left`, `is_closing_by_itself`, `DEFAULT_USE_CLOSE_TIME` and the
    "world drawn live behind the blur" step. `is_world_live` stays: it is now always false while the
    overlay is open, so I'll remove it if nothing else uses it.
  - Also removed: "the last token used goes back to the tab bar". The overlay closes anyway, and it
    always reopens on the tab bar.
- `SculptureFx.pulse_world_while_paused` stays: the ship ability card's spin still uses it, unchanged.
- **Docs:**
  - `CLAUDE.md`: the progress overlay's *Zurd Augments* paragraph and the *Zurd Augments* bullet.
  - A plan-log copy of this plan and an index row.

## Steps

1. Add `augment_burst()` and its exports to `SculptureFx`.
2. Rewrite `answer_use(true)` and remove the close-by-itself path.
3. Update the tests (below), then the docs.
4. Run the full suite, commit, build `ek-test-rogue-1-7` and launch.

## Tests (`tests/scene/test_progress_overlay.gd`)

The existing use test becomes **"Yes uses the token, closes the overlay at once and bursts the world"**.
It checks that:

- B is used and C moves up a socket. This is kept from the existing test.
- Within a couple of frames, the overlay is closed and the game runs.
- The augment is active.
- The X press didn't launch anything: the number of objects and the launch stamina are unchanged.
- About 0.5 s in, the saturation is at the burst's peak, above the cloud beats' peak.
- Between 1 s and 3 s it dips below the peak and rises again: the pulses.
- After about 3.2 s it is back to normal (saturation 1).

`test_using_the_last_token_goes_back_to_the_tab_bar` becomes **"using the last token closes the
overlay, and it reopens on the tab bar"**.

The "no other token while its augment waits to start" check in the grey-token test needs a new set-up,
because the overlay is no longer open while an augment waits. I'll queue the augment directly instead.

## Risks

- **Mixing with the screen tints.** A magenta or green tint (Hurried Zurd, Quad Shot, Fly Paper) fades
  in over the burst. Saturation at 5 will make the tint colours scream for that first second.
  Probably good; it can be tuned.
- **Readability.** Saturation at 5 with brightness 1.25 may blow out bright scenery for a second. It is
  a tunable.
- **A cloud forming during the burst** cuts it short, because the cloud's own payoff takes over. That
  seems fine.

## Open questions

1. **"Cloud pulse colour shifts":** today the cloud payoff only pulses saturation, brightness and
   contrast; there is no hue shift. Do you mean those beats? *Recommendation: yes, the same beats.* If
   you want real colour shifts (the hue cycling through, say, the halo's purple, gold, sky blue and
   white), say so and I'll add that.
2. **Beat timing in the 2 s:** the cloud's beats are 0.4 s on and 0.4 s off, which makes 2½ beats in
   2 s. *Recommendation: 3 beats of 0.33 s on and 0.33 s off, ending cleanly at 2 s.*
3. **The 1 s hold's strength:** saturation 5 (cloud beats are 3), brightness 1.25, contrast 1.2.
   *Recommendation: start there and tune after a playtest.*
4. **Extra punch:** also kick the view out a little (a field-of-view punch like a dodge's, about 8°,
   easing back over the 1 s hold)? *Recommendation: yes. It sells the impact without touching the
   HUD.*
5. **The augment's clock:** it starts as the game resumes, so the burst plays over its first 3 s.
   *Recommendation: yes, no extra time added.*
6. **The ship ability card** (when a brick is collected) keeps its paused pulse behind the card,
   unchanged? *Recommendation: yes. It isn't part of this request.*

## Answers (2026-12-16)

1. Real colour cycling: the world's colours turn round the hue wheel during the 2 s of pulses.
2. Three beats of 0.33 s on, 0.33 s off.
3. Start at saturation 5, brightness 1.25, contrast 1.2.
4. Yes, an 8° view punch.
5. Yes, the augment's clock starts at once.
6. Yes, the ship ability card is unchanged.

## As built

- `SculptureFx.augment_burst()` (on `EventBus.augment_used`, a new signal): a 1 s hold at
  `burst_saturation` 5 / `burst_brightness` 1.25 / `burst_contrast` 1.2, then `burst_beats` (3) beats
  filling `burst_pulse_time` (2 s), on the same tween as the cloud payoff (`is_payoff_playing`). A second
  tween turns the hue `burst_hue_turns` (1) full turn over those 2 s, so it starts and ends on the true
  colours. The hue shift is `assets/shaders/hue_shift.gdshader` (a rotation round the grey axis of the
  screen texture) on a `ColorRect` in its own `CanvasLayer` (layer -2, under the dash blur and the HUDs),
  made the first time it's needed and hidden whenever the hue is a whole turn (`get_hue_shift`).
  `_stop_payoff` kills both tweens, so a cloud forming meanwhile takes over.
- `PlayerFlightController`: `augment_fov_kick` (8°) over `augment_fov_time` (1 s), out quickly (12% of
  the time) and easing back (`get_augment_punch`).
- `ProgressOverlay.answer_use(true)`: uses the token, queues the augment, `close(true)` (the game unpauses
  deferred) and emits `augment_used`. `_pulse_world`, `_close_left`, `is_closing_by_itself`,
  `is_world_live` and `DEFAULT_USE_CLOSE_TIME` are gone.
- Tests: the use test checks the instant close, no launch from the press, the augment starting, the view
  punch, the hold above a cloud's peak with no hue shift, then the pulses with the hue turning, and the
  normal look after 3 s; the last-token and grey-token tests reopen the overlay. Full suite: 438 tests,
  2944 checks, PASS.
