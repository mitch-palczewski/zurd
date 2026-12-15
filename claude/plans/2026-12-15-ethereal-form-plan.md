# Ethereal form toggle while inspecting a cloud — plan

Status: built 2026-12-15 (branch `EK_Test_Rogue_1.5`)

## Goal

While a cloud is being inspected on the Select menu's *Cloud Inspection* tab, LB or RB
(`launch_station_prev` / `launch_station_next`, J / L on the keyboard) switches it between two forms:

- **True colours:** what inspecting shows today. Each object is in its own colours, with no puffs or ridges.
- **Ethereal:** the white cloud look it has in its grid slot and in the sky, with its puffs and ridges.

## How it works today

`ProgressOverlay._update_inspect` calls `_set_model_colour(_inspect_model, eased)` every frame.
`eased` is the drift amount: 0 in the slot, 1 in the middle. So the cloud fades from white into its
own colours as it drifts out, and back to white as it drifts home. `_set_model_colour` sets the
cloud material's `own_colour` and the puffs' and ridges' `opacity`, and hides the puffs and ridges
once they're fully faded.

## Changes

1. **`scenes/ui/progress_overlay/progress_overlay.gd`:**
   - New consts `FORM_PREV_ACTION := &"launch_station_prev"` and `FORM_NEXT_ACTION := &"launch_station_next"`.
   - New export `form_time` (0.5 s): how long the switch between forms takes to fade.
   - New state `_ethereal: bool` and `_true_colour: float`. `_true_colour` eases toward 0 (ethereal)
     or 1 (true colours) at `1 / form_time` per second.
   - In `_update_inspect`, while inspecting a cloud (not a powerup), a fresh press of either button
     flips `_ethereal`. The colour becomes `eased * _true_colour`, so the drift home still ends white
     whichever form it's in.
   - Every inspection starts in true colours (`_ethereal = false`, `_true_colour = 1`). Closing the
     overlay resets it.
   - Getters for the tests: `is_ethereal()` and `set_ethereal(on)`.
2. **`tests/scene/test_progress_overlay.gd`:** a new test,
   `test_lb_rb_switch_an_inspected_cloud_between_true_colours_and_ethereal`:
   - Inspected, the cloud is in true colours (`get_model_colour` is 1).
   - A press makes it ethereal: after `form_time` the colour is 0.
   - Another press brings the true colours back (1).
   - A next inspection starts in true colours again.
   - In the grid (not inspecting) the buttons do nothing.
3. **`CLAUDE.md`:** one sentence in the progress overlay's *Inspecting* part.

## Risks

- **The ship hears the presses:** LB / RB also step the launch station. The game is paused while the
  overlay is open and the station doesn't run while paused, so the pedestal won't change. The test
  checks the shown object stays the same.
- **Holding the button:** holding still locks the object in flight. In the overlay a press only toggles,
  and holding does nothing more.

## Verification

1. Run the full suite.
2. Commit, build `ek-test-rogue-1-5` and launch.
3. In the build: form a cloud with F10, open Select, enter the grid, press X, then LB / RB a few times.

## Open questions (a recommendation in each)

1. Only while inspecting? In the grid the clouds stay white (the ethereal form). Recommended: yes, inspecting only.
2. Each inspection starts in true colours, as today, rather than remembering the last form? Recommended: start in true colours.
3. An eased fade over `form_time` (0.5 s) rather than an instant switch? Recommended: eased.
4. Both buttons do the same thing (toggle), rather than LB = ethereal and RB = true colours? Recommended: both toggle.
5. No on-screen hint ("LB / RB: ethereal") for now, since the overlay has no UI design yet? Recommended: no hint.
6. In the Tool Box, LB / RB do nothing while inspecting a powerup? Recommended: nothing.

## Answers (2026-12-15)

1. Only while inspecting.
2. Start in true colours.
3. Fade.
4. Both switch.
5. No hint.
6. Nothing.

## As built

As planned, except there is no `set_ethereal`: the test presses the buttons instead. The test also
checks that the launch pedestal never changes (`launch_selection_changed` never fires).
