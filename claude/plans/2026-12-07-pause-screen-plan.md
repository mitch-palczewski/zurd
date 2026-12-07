# Pause screen on Start

Branch `eben/tinker` (local only). Status: **built** (2026-12-07). The font's download had no readme or licence text; the user chose to use VCR OSD Mono anyway, with its README noting the licence is unconfirmed. As built, the pulse counts frame time while open rather than wall-clock time.

## Goal

**Start** on the 8BitDo (the standard gamepad) pauses the game:
- **The view:** the game behind it goes out of focus (blurred), with no desaturation.
- **The text:** **PAUSED** sits in the middle of the screen, slowly pulsing its opacity.
- **The typeface:** like the on-screen text an old CRT TV shows when you change inputs ("VIDEO 1").

Pressing Start again carries on. This is a placeholder (no menu), like the progress overlay. The
progress overlay keeps its own grey still.

## Changes

1. **Input action `pause`:**
   - **`project.godot`:** a new input action `pause` on Escape.
   - **`scripts/input/controller_profile.gd`:** `&"pause"` goes in `ACTIONS`, with Start
     (`JOY_BUTTON_START`) as its standard gamepad binding. The arcade kit learns it like any other
     control.
   - **`scenes/tools/controller_setup/controller_setup.gd`:** a new "Pause" step.
   - **`scenes/ui/menus/main_menu.gd`:** a new controls line, "pause".
   - **`player_flight_controller.gd` `get_controls()`:** `pause` doesn't end the ship's idle float, as
     with the progress button.
2. **A new pause screen** (`scenes/ui/pause_screen/pause_screen.tscn` + `pause_screen.gd`,
   `class_name PauseScreen`, a CanvasLayer on `base_world.tscn` above the HUDs):
   - **Processing:** it runs while paused (`PROCESS_MODE_ALWAYS`).
   - **`open()`:**
     - pauses the tree (and remembers if it already was);
     - hides the world's HUDs (ship HUD with the compass, testing HUD), as the overlay does;
     - shows a full-screen blur and the label.
   - **`close()`:** undoes all of that.
   - **The `pause` action** toggles it.
   - **Blur:** a new `assets/shaders/blur.gdshader` on a full-screen ColorRect. It reads the screen
     (`hint_screen_texture` with mipmaps) and averages a few taps at a coarse mip, for a soft
     out-of-focus look. Its strength is `blur_amount`, tunable.
     - The world keeps drawing (frozen, since it's paused), so no still is needed.
   - **Pulse:** the label's alpha eases between `pulse_min_alpha` (0.35) and 1 over `pulse_period`
     (2.5 s), with a sine. It runs on real time, so it pulses while paused.
   - **Label:** "PAUSED", plain white, in the CRT font, centred, at about
     8% of the screen height so it scales with the window.
3. **Font:**
   - It goes in `assets/ui/fonts/` with its licence file next to it.
   - **VCR OSD Mono** by Riciery Leal (the VCR/TV on-screen-display look), from DaFont
     (`dl.dafont.com/dl/?f=vcr_osd_mono`). DaFont labels it "100% Free" but says the label is only an
     indication and the readme in the zip is what counts.
   - **First build step:** download the zip into the scratchpad and read its readme. If it clearly
     allows bundling the font in a game, copy the `.ttf` and the readme into the repo. If it doesn't, or
     says nothing, stop and ask before going on (VT323, OFL, is the fallback).
4. **Interaction with the progress overlay:**
   - Start does nothing while the progress overlay is open, and Select does nothing while
     paused, so only one is ever up.
   - Each checks the other's `is_open()`.
5. **Docs:**
   - Repo `CLAUDE.md`: the input list, the new screen and the layout table.
   - The plan-log copy and its index row.

## Tests

New `tests/scene/test_pause_screen.gd`:
- The `pause` action pauses the game, hides the ship HUD and shows the screen. Pressing it again
  resumes and brings the HUD back. The world stands still while paused (as in the overlay's test).
- The label's alpha changes over time while paused, and stays between `pulse_min_alpha` and 1.
- Start and Select don't stack: each does nothing while the other is open.

Plus:
- **`test_controller_profile.gd`:** the standard profile binds Start to `pause`.
- **`test_ship_flight.gd`:** `pause` isn't one of the float-ending controls.

The full suite must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit, build and launch.
4. In game:
   - Press Start (and Escape): the view blurs and PAUSED pulses in the middle, in the CRT face.
   - Press Start again: it carries on.
   - Tune the blur strength and pulse speed after seeing them.

## Risks

- **Blur quality:** a cheap mip blur can look blocky at high strength. If it does, I'll switch to a
  small two-pass blur. It stays inside this plan.
- **Font licence:** a "free" font from a font site may not allow redistribution in an exported game.
  See the font step.
- **Escape:** nothing else uses it today. If something later needs it (closing a menu), it can move.

## Answers (2026-12-07)

1. Keyboard: Escape.
2. Start and Select: each does nothing while the other screen is open.
3. Font: VCR OSD Mono (licence checked as above).
4. Text: plain white.
5. Hide the compass and testing HUD (all the world's HUDs) while paused.
6. Muting: later.

No open questions.
