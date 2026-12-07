# Progress overlay: this session's clouds (plan)

Branch `eben/tinker` (local only, never pushed; single player). Date: 2026-12-06. **Status: built 2026-12-06.** A proof of concept: no UI design
yet.

## Goal

Pressing **Select** on the 8BitDo (Tab on the keyboard) opens an overlay of every cloud made since the
game booted:
- **The game behind it:** the game world freezes and its colours are desaturated.
- **The clouds:** shown as 3D models in one horizontal row, laid out symmetrically, five visible at
  once.
- **Selecting:** the stick moves the selection, and only the selected cloud turns.
- **Its details:** a separate data card on the right of the display (not over the models) shows the
  selected cloud's size in metres and the objects it's made of, by file name.

Pressing Select (or Tab) again closes the overlay, and the game carries on exactly where it was.

## Decisions (answers 1–14)

1. **Session:** since the game booted. The record survives going back to the main menu and into
   another world.
2. **F9 clouds** are not recorded.
3. **The overlay:** it covers the game; the game world is paused (frozen) and desaturated behind it.
4. **Each cloud is a live 3D model** in the row. Only the selected one turns; the others stand still.
5. **Five clouds visible** at once.
6. **No UI design:** just the models on the overlay, laid out symmetrically. No panels, frames or styling.
7. **Scale** is the size in metres.
8. **Objects are named by file name** (e.g. `GEO_Stock_07`). It's a proof of concept.
9. **A combined object counts as 1** in the inventory, not as the parts it was made of.
10. **Nothing else** is shown for now.
11. **The stick (and d-pad) only navigates** the row while the overlay is open; flying, launching and
    swatting do nothing. Select or Tab closes it.
12. **Tab** on the keyboard for now. The keyboard scheme gets worked out later.
13. **No other buttons** do anything in the overlay (the question was whether the A button should, e.g.
    fly you to that cloud; not now).
14. **Single player** (this branch from now on).

## Findings (what exists today)

- **Pausing:** nothing in the game pauses yet. Only the `Graphics` autoload runs while paused.
- **Select:** `JOY_BUTTON_BACK` isn't bound. Controller actions are `ControllerProfile.ACTIONS`
  (*Standard gamepad* binds them; *Arcade kit* learns them on the Controller Setup screen).
- **Clouds:** `EventBus.cloud_formed(mass)` fires once per cloud. Its `MassPiece`s hold each object's
  `source_scene_path`, meshes and parts.

## Design

1. **A new input action, `progress_screen`:**
   - **Bindings:** Tab on the keyboard, and Select (`JOY_BUTTON_BACK`) on the *Standard gamepad*
     profile.
   - **Where it goes:** added to `ControllerProfile.ACTIONS`, so the arcade kit learns it like the
     others.
2. **Recording clouds:** a new autoload, `CloudLog` (`scripts/autoload/cloud_log.gd`), so the record
   lives as long as the game does.
   - **When it records:** on `cloud_formed` it takes a snapshot of the cloud.
   - **What the snapshot holds:**
     - its number;
     - each piece's meshes with their transforms relative to the cloud's middle;
     - its size in metres, from the pieces' bounds at formation, before the 6× growth in the sky;
     - an inventory: the file name per object and how many, with a combined object counting as 1.
   - **Why a snapshot:** the overlay doesn't depend on the cloud still being there.
   - **Skipping F9 clouds:** `DevCheats` marks the mass it turns into a cloud, and the log skips marked
     clouds.
3. **The overlay** (`scenes/ui/progress_overlay/`): a `CanvasLayer` added to every world (through
   `base_world.tscn`), running while the game is paused.
   - **Opening:** it pauses the tree and shows a full-screen desaturation (a shader on the screen
     behind it). It also hides the ship HUD and the testing HUD.
   - **The row:** each visible cloud is drawn in its own small `SubViewport` with its own world, light
     and camera. Five sit side by side, centred in the space left of the card (decision 15).
   - **What moves:** only the selected cloud's view updates every frame, turning slowly. The others are
     drawn once and stay still. That keeps the cost low however many clouds there are.
   - **The selected cloud's details:** on the data card on the right (decision 16).
   - **No clouds yet:** one centred line, "No clouds yet".
   - **How clouds look:** puffy white, as in the game (decision 18).
4. **Navigation:** the stick or d-pad left / right moves the selection by one. Select or Tab closes.
   The overlay reads the input actions, like the rest of the game, not raw buttons.
5. **Docs:** `CLAUDE.md` (the input action, the autoload, the overlay) and the private notes.

## Tests

- **The log:**
  - A formed cloud is recorded with its size and its inventory (the counts add up to its objects,
    each combined object as 1).
  - An F9 cloud isn't recorded.
  - The record outlives the world (it's in the autoload).
- **Pausing:** opening the overlay pauses the world (Zurds and physics stop), and closing it resumes it.
  The test always unpauses, so a failure can't freeze the tests after it.
- **Navigation:**
  - Right / left move the selection and stop at the ends.
  - Only the selected cloud turns.
- **Input:** `progress_screen` is in `ACTIONS` and bound to Select on the standard profile, and to Tab.
- **Controller Setup:** the existing tests still pass with one more action to learn.

## Risks

- **The cloud look outside the sky:** the cloud shader darkens by world height and uses a ridge and
  puff setup made for the sky. Copying it into a small separate world may take some fitting; if it
  doesn't fit quickly, I'll ask before falling back to something plainer.
- **Many clouds:** each cloud gets a small viewport. Still ones are drawn only once, so it stays cheap
  even with dozens of clouds, but memory grows with every viewport kept. Only the five visible exist at
  a time.
- **Pausing:** anything that must keep running while paused (the overlay, the frame-rate counter) needs
  to be set to run while paused; everything else freezes.

## Decisions (answers 15–19)

15. **The row has ends:** left / right move the selection one cloud at a time and stop at the first and
    last. The row stays centred in its area. The selection moves along it, and once there are more than
    five clouds the row scrolls so the selected one stays visible.
16. **A data card to the right:** all the selected cloud's data is on a separate card on the right of the
    display, like its own small monitor, not drawn over the models:
    - the cloud's number;
    - its size in metres;
    - its inventory.

    The row of models is laid out symmetrically in the space to the card's left. It's plain for now:
    a dark card with default text.
17. **Every cloud fills its slot;** the card gives its real size.
18. **Puffy white clouds, as in the game:** the cloud look (`sculpture_cloud.gdshader`), the ridge lines
    and the `CloudPuffs` on each object.
    - **What gets copied:** the overlay rebuilds them from the snapshot's meshes. The ridge and puff
      tables are cached per mesh, so they're ready by then.
    - **The puffs that come and go** (`CloudWisps`) are left out unless they copy over easily.
    - **The light:** each view gets its own light set like the sky's.
19. **Behind the overlay:** the ship HUD and testing HUD are hidden while it's open. Only the game view
    is desaturated.

## As built (2026-12-06)

- **Files:**
  - `scripts/autoload/cloud_log.gd` (autoload `CloudLog`)
  - `scripts/progress/cloud_record.gd` (`CloudRecord`)
  - `scenes/ui/progress_overlay/` (`ProgressOverlay`, on `base_world.tscn`)
  - `assets/shaders/desaturate.gdshader`
  - `MassManager.form_cloud_near` marks F9 clouds.
- **Bindings:** the action is `progress_screen` (Tab in Project Settings; Select on the standard
  gamepad). The Controller Setup screen asks for it last, and the main menu's controls label lists it.
- **The idle float:** the overlay's button doesn't count as a control that ends the ship's idle float,
  because it pauses the game instead. `PlayerFlightController.get_controls` leaves it out.
- **The frozen view:** once the still is taken, the world stops drawing (`disable_3d`) until the
  overlay closes, so only the selected cloud's small view costs anything.
- **Not tested:** that a combined object counts as one in the inventory. The code counts pieces, so it
  holds, but no test builds a combined object for it.
- **Tests:** `tests/scene/test_progress_overlay.gd` (6 tests). The full suite passes: 315 tests.
