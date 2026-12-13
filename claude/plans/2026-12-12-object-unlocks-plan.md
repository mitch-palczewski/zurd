# Start with ten objects, unlock more with each cloud; a pause menu

Branch `EK_Test_Rogue_1.2` (local only). Status: **built 2026-12-12** (answers at the end). While building: two cloud tests that wait through the whole payoff (`test_cloud_blast`, `test_sculpture`) turn the unlock card off, since it now freezes the game; the main menu's `CONTROL_LINES` moved to `ControlsText`.

## Goal

- The ship starts with only ten launchable objects:
  `Gargoyle_01`, `BT_02`, `Misc_02`, `Bush_Stock_01`, `Texture_Form_01`, `GEO_Stock_06`,
  `Gargoyle_03`, `BT_07`, `Stairs_01` and `BT_09`. All ten are already in `data/object_catalog.tres`.
- Every cloud the players form unlocks 1–3 more, picked at random from the locked ones. One is the
  most common; three at once is very rare.
- When a cloud forms, the game freezes for a moment and shows the new objects turning on a display card
  over the screen. The card is a placeholder.

## Design

### Which objects are unlocked

- **Starting set:** a new `starter: bool` on `ObjectCatalogEntry`, ticked on the ten entries above in
  the catalog. The list then lives with the objects and can be changed in the Inspector.
  - The catalog's *Sync with rigid scenes* tool adds new objects with `starter` off.
- **Holder:** the unlock state lives on `LaunchObjectComponent`, which already owns the catalog:
  - `is_unlocked(scene)`, `get_unlocked_count()`, `get_locked_entries()`;
  - `unlock_random(count) -> Array[PackedScene]`;
  - `unlock_all()`, for tests and a later dev cheat.
- **What the lock limits:**
  - random launches and the pedestal's random roll pick only unlocked objects;
  - the station's previous / next step only through unlocked objects, in catalog order.
- **What it doesn't limit:**
  - the F10 cloud keeps using the whole catalog for its own objects (but it unlocks objects like any cloud, Q4);
  - objects that break off sculptures stay as they are.
- **Station index:** the station tracks the shown object by scene, not by index, when the list grows.
  Otherwise an unlock would shift the indices under it.
- **Lasts:** for one run (Q7). Every new world, and Reset World, starts with the same ten again. Held in memory only, like
  the `CloudLog`.

### The roll

- On `EventBus.cloud_formed`, the launcher rolls how many to unlock with `unlock_weights`, a new
  export of `[75, 20, 5]` (one, two, three).
- It takes at most what's still locked. Once everything is unlocked, a cloud unlocks nothing and no
  card shows.
- Unlocks are picked evenly from the locked objects (Q6).
- It emits a new `EventBus.objects_unlocked(scenes: Array)`.
- **The pedestal jumps** to the first new object (Q5), unless the players have locked what it shows.

### The card (placeholder)

- **Scene:** `scenes/ui/unlock_card/unlock_card.tscn` (`UnlockCard`, on `base_world.tscn` beside
  the pause screen), listening to `objects_unlocked`.
- **Pausing (Q1 b):** it opens on the colour pulse's first beat and pauses the game
  (`get_tree().paused = true`), so the world stays frozen super-saturated behind the card; it hides the world's HUDs as the pause screen does. The pulse carries on once it closes.
- **Look:**
  - a frosted card in the middle of the screen, reusing the progress overlay's
    `frosted_card.gdshader`;
  - a title in VCR OSD Mono ("NEW OBJECT" / "NEW OBJECTS");
  - each new object turning in its own `SubViewport`, side by side, as a mesh-only copy (the same
    copy the launch pedestal builds; I'll move that builder into a small shared helper rather than
    duplicate it);
  - its name below each one.
- **Closing (Q2):** X (`launch_station_fire`, Space / K) closes it, with a "PRESS X" hint at the bottom of the card; it ignores X for a short `min_open_time` (0.5 s) so a launch press held through the cloud doesn't close it at once. It then unpauses and the world carries on.
- **No stacking:** it never opens while the pause screen or progress overlay is open; it waits for
  them to close. While it's open, their buttons do nothing.

## Part 2: the pause screen becomes a pause menu

Added 2026-12-12 at the user's request, in the same build.

### What it shows

`pause` (Escape / Start) still pauses the game and blurs the view. In place of the pulsing PAUSED it
shows a menu in VCR OSD Mono, in the middle of the screen, with no title (Q14):

```
> Resume
  Reset World
  Controls
  Main Menu
```

- **Choosing:** the selected line is marked and pulses with the old PAUSED pulse.
- **Resume:** closes the menu.
- **Reset World:** asks "Are you sure? Y/N" first. Yes reloads the world this run started in, from
  scratch (the same ten objects, a fresh cast and Threat Level).
- **Controls:** shows the controls (Q11), with a way back to the menu.
- **Main Menu:** asks "Are you sure? Y/N" first. Yes goes back to the main menu.
- **Confirming:** the question replaces the list, with "Yes" and "No" to pick between. It starts on No,
  so a double press can't reset by accident. No goes back to the list.

### How

- It stays one script (`PauseScreen`, `scenes/ui/pause_screen/pause_screen.gd`), built in code as
  now, with three pages: the list, the question and the controls.
- **Reset World:** `SceneChanger.change_scene_async` to the current world's own scene path
  (`get_tree().current_scene.scene_file_path`), unpausing first.
- **Main Menu:** `SceneChanger.change_scene_async` to the main menu (`uid://68dobhnbf23d`), unpausing
  first.
- **Controls page:** a text list built from the live input map, as the main menu's controls label is.
  I'll move the main menu's builder into a small shared helper so both read the same.
- The progress overlay's rule stays: the two never stack.

## Files to touch

| File | Change |
|---|---|
| `scripts/objects/object_catalog_entry.gd` | `starter` flag |
| `data/object_catalog.tres` | `starter = true` on the ten |
| `scenes/characters/player/launch_object_component.gd` | unlock state, roll, signal |
| `scenes/characters/player/launch_station.gd` | step through unlocked only; keep the shown scene |
| `scenes/characters/player/launch_preview.gd` | builder moved to the shared helper |
| `scripts/autoload/event_bus.gd` | `objects_unlocked` |
| `scenes/ui/unlock_card/` (new) | the card scene and script |
| `scenes/world/base_world.tscn` | add the card |
| `scenes/ui/pause_screen/pause_screen.gd`, `scenes/ui/progress_overlay/progress_overlay.gd` | don't open over the card |
| `scenes/ui/pause_screen/pause_screen.gd` (part 2) | the menu, its pages and confirmations |
| `scenes/ui/menus/main_menu.gd` (part 2) | controls text moved to a shared helper |
| `CLAUDE.md`, `tests/README.md` | describe both |

## Tests

**Unit** (`tests/unit/`): the catalog has exactly the ten starters, and every one has a scene.

**Scene** (`tests/scene/`):
- A fresh world's launcher has the ten unlocked. Random launches and the pedestal's rolls are only
  ever starters.
- The station steps only through unlocked objects.
- A cloud unlocks 1–3 locked objects and emits `objects_unlocked`. The new ones are random but are
  never already unlocked.
- With weights `[1, 0, 0]` exactly one unlocks, with `[0, 0, 1]` three.
- With everything unlocked, a cloud unlocks nothing and no card opens.
- An unlock makes the pedestal show the first new object, unless it is locked; locked, it keeps its object.
- The card opens, pauses the game and shows one turning copy per new object, then closes and
  unpauses.
- It doesn't open over the pause screen, and the pause screen doesn't open over it.

- Part 2:
  - The menu opens on Resume; down / up move the selection, stopping at the ends; choosing Resume
    closes it and unpauses.
  - Reset World and Main Menu ask first, starting on No. No goes back to the list with nothing
    changed.
  - Yes on Reset World asks `SceneChanger` for the same world. The test checks the request, not a
    real reload.
  - Controls shows a line for every control, and going back returns to the list.

**Existing tests:** tests that step or launch through the whole catalog call `unlock_all()` first.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit locally, build `ek-test-rogue-1.2` and launch it.
4. In the build, the pedestal should only ever show the ten objects. Form a cloud (or press F10): the
   world pulses, the card shows 1–3 new objects turning, and they then turn up on the pedestal.

## Risks

- **Pausing during the payoff:** the world-colour pulse and the cloud's white burst run on tweens and
  processes that stop while the game is paused. With Q1 b they freeze mid-pulse until the card closes,
  then carry on. The check: nothing jumps or replays when it unpauses.
- **Card cost:** up to three `SubViewport`s while the card is open. That's cheap, and only while it's
  open.

- **Reset World and the `CloudLog`:** the log is an autoload and lasts the whole game, so a reset
  keeps earlier clouds in the progress screen unless we clear it (Q12).

## Questions

### Answered (part 1)

1. b: freeze on the pulse's first beat.
2. b: X closes it.
3. Yes: 75% / 20% / 5%.
4. Yes: the F10 cloud unlocks objects too.
5. Jump to the new object.
6. Evenly, for now.
7. Yes: every new run starts with the same ten.

### Answered (part 2)

8. Yes: up / down move, X chooses, A goes back.
9. Yes: Start resumes at once from any page.
10. Yes: left / right pick Yes or No, X chooses; on the keyboard Y and N work too.
11. All three: the 8BitDo (the standard gamepad), the keyboard and the Xbox controller. The Xbox one has
    no layout yet, so its section reads "Not mapped yet" (my reading of "currently unmapped").
12. Yes: Reset World and Main Menu both clear the `CloudLog` (`CloudLog.clear()`).
13. Yes: the mouse works too: hovering selects a line, clicking chooses it.
14. No PAUSED title: just the list over the blurred view.
15. Yes: Start does nothing while the unlock card is open.

## Addendum (2026-12-12, after playtesting)

- The card interrupted the cloud's payoff too much: it now waits for the colour pulses to play out in
  full (`SculptureFx.is_payoff_playing`), then `open_delay` (0.5 s), before it opens. This replaces Q1 b.
- The card is bigger: each object's view is `view_height` 40% of the screen's height (was 26%), with
  larger text, padding and corners.
