# Powerup Bricks, the roulette card and the Tool Box tab (plan)

Status: **built 2026-12-15** on `EK_Test_Rogue_1.4` (answers 1–23 below; see "As built"). Branch `EK_Test_Rogue_1.4`.

## Goal

1. **Powerup Bricks:** turning placeholder cubes scattered over the floor of the play area, in EK
   Test only. Flying into one picks it up.
2. **Roulette card:** picking one up opens a card like the unlock card. A big letter cycles randomly
   through A–Z, fast at first and slowing down, like an item box in a kart racer. It lands on one,
   blinks a few times, and then X closes the card. The letter is the powerup (26 placeholders).
3. **Tool Box:** the Select menu gets two tabs, *Cloud Inspection* (today's screen) and *Tool Box*.
   - **Grid:** the Tool Box is the same grid of slots. Duplicates stack, shown as `x2`, `x3`… at the
     top right of the slot.
   - **Description:** on the right, where the data card is, a description of the hovered powerup.
   - **Inspecting:** X brings a powerup to the middle of the screen, larger, with its description
     beside it.
4. **Turning in both grids:** every token or cloud turns slowly. The one hovered eases round to face
   the camera and stops. This replaces today's rule, where only the selected cloud turns.

Out of scope: using a powerup (none exist yet), sounds, real art.

## 1. How many bricks

**The numbers:**
- **Play area:** the director's grazing disc, which `PlayAreaBounds` enforces. It is 1500 m around
  the origin, about **7.1 km²**.
- **Ship speed:** top speed is 70 m/s. I assumed an average of about 25 m/s over a run, since
  players spend much of it hovering near sculptures.
- **Noticing range:** a brick is noticed from about 200 m.

**The method:** flying through the disc sweeps a strip 400 m wide (200 m each side). The expected
time between encounters is the area ÷ (bricks × strip width × speed).

| Bricks at once | One comes into view about every |
|---|---|
| 4 | 3 min |
| **6 (chosen)** | **2 min** |
| 8 | 1½ min |
| 12 | 1 min |

**Decided (1):**
- **Count:** `brick_count` 6 at once.
- **Respawn:** a picked-up brick comes back elsewhere on the disc after `brick_respawn_delay`
  (60 s), out of the ship's view.

**Placement:**
- **Picking a spot:** random spots on the disc, evened out by the same sunflower spread the packs
  use, plus jitter. Each keeps `brick_spacing` (400 m) from the others.
- **Height:** a ray down onto layer 1 finds the floor. The brick hovers `brick_hover` (3 m) above
  it, turning about its upright axis and bobbing gently.
- **Blocked spots:** spots where the ray first hits something other than the terrain (a roof, a
  canopy) are skipped and another spot is tried.

**Decided (2): EK Test only.** `PowerupBricks` is placed in `ek_test.tscn`, not in
`game_systems.tscn`. The other worlds get no bricks, and their Tool Box stays empty.

## 2. The brick

**The scene:** `scenes/pickups/powerup_brick.tscn`, with `PowerupBrick` (`Node3D`).

**Look (decided, 3):** a placeholder `BoxMesh` 6 m on a side, gold, with an emissive "?" on each
face. It hovers 3 m above the floor, so it stands taller than the ship's 4 m ground clearance.

**Who collects (decided, 4):** only the ship. An `Area3D` sees only the Player layer (2), so Zurds,
objects and sculptures pass through.

**Picking up:**
- **On entry:** the brick vanishes at once (a quick shrink) and emits
  `EventBus.powerup_brick_collected(brick)`.
- **Nothing blocks a pickup:** not a dash, a dodge, exhaustion or a latched Zurd.

**No HUD marker (decided, 5).**

**`PowerupBricks`** (`scenes/world/powerup_bricks.gd`): places the bricks, respawns them and holds
the settings.

## 3. The roulette card

**The scene:** `scenes/ui/powerup_card/`, with `PowerupCard` (`CanvasLayer`, on `base_world.tscn`).
It is built like `UnlockCard`.

**What it shows:**
- **The card:** frosted glass, one huge letter in VCR OSD Mono, and the title "Powerup!".
- **After the letter lands (decided, 9):** the powerup's placeholder name ("Powerup A") and its
  description (the Hello World text, §4) appear under the letter.

**Behaviour:**
- **Pausing:** the game freezes while it's open, and the world's HUDs hide.
- **Never stacks:** it waits while the pause menu, the progress overlay, the unlock card or the game
  over screen is open, and they treat it the same way.
- **Closing:** X closes it, and the game unpauses at the end of that frame, so the press doesn't also
  launch.

**The roll:**
- **The pick (decided, 8):** evenly from A–Z the moment the brick is collected (`Toolbox.roll()`).
- **The show (decided, 6):** the letter changes every `spin_start_interval` (0.05 s), never the same
  twice in a row. It eases out to `spin_end_interval` (0.3 s) over `spin_time` (2.0 s), lands on the
  rolled letter, and blinks `blink_count` (3) times over `blink_time` (0.9 s).
- **No skipping (decided, 7):** X closes it only after the blinks.
- **Two bricks at once:** the second card opens after the first.
- **Storing:** the powerup goes into the Tool Box as the letter lands.

## 4. Holding powerups: the `Toolbox` autoload

**`Toolbox`** (`scripts/autoload/toolbox.gd`), like `CloudLog`.

**What it holds:**
- **Counts:** one count per letter.
- **Calls:** `add(id)`, `get_count(id)`, `get_entries()` (ids **A–Z**, only those held; decided, 11),
  `clear()`, and the signal `changed`.
- **Ids:** a `StringName` (`&"A"`…`&"Z"`).

**Placeholder text:** a `POWERUPS` table gives each id a name ("Powerup A"…) and the description.
For now every description is:
"Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello
World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World,
Hello World,"

**Run lifetime (decided, 14):** held in memory only. It's cleared wherever `CloudLog` is (Reset
World, Main Menu, game over), so a new run starts empty.

## 5. The Select menu with two tabs

### Navigating (decided, 10; details in follow-ups 17–20)

**The tab bar:**
- **Where it sits:** two names along the top of the space left of the card, *Cloud Inspection* and
  *Tool Box*, in VCR OSD Mono.
- **While it has focus:** the highlighted tab is white and underlined, and the other is dim.
- **Switching tabs:** the stick left / right (`ship_turn_left` / `ship_turn_right`) moves between
  them, and the grid below shows that tab's contents straight away.

**Moving between the tab bar and the grid:**
- **Down once** (`ship_reverse`) enters the highlighted tab's grid, selecting its first item (top
  left).
- **Inside the grid,** the stick moves as today.
- **Up from the top row** goes back to the tab bar (follow-up 17).

**The mouse:** clicking a tab name switches to it.

### The *Tool Box* tab

**Grid:**
- **Layout:** the same 4 × 3 grid, slots, sizes, halo and stepping rules.
- **Tokens (decided, 12):** a placeholder gold coin (`CylinderMesh`) with the letter on both faces,
  in its own `SubViewport` like the clouds.
- **Glow:** the same glow as the clouds when selected.
- **Order:** A–Z (decided, 11).

**Stack badge:** a 2D label (`x2`, `x3`…) at the slot's top right, hidden at 1.

**Description card:** the right-hand card keeps the frosted look and shows the hovered powerup's
name, its count and its description.

**Empty:** "No tools yet" in the middle.

**Inspecting a powerup (decided, 13):**
- **Opening:** X (`launch_station_fire`) takes the selected token out of its slot. It grows and
  drifts to the middle of the screen over `inspect_time`, as a cloud does.
- **The card:** the right-hand card fades away.
- **The description:** shown on the screen next to the token, in place of the card (details in
  follow-up 21).
- **Behind it:** the grid blurs and dims as for clouds.
- **Going back:** A puts the token back in its slot.

**Code:** `progress_overlay.gd` is already 1,070 lines. The grid, its stepping and the halo move into
a shared `SlotGrid` helper (`scenes/ui/progress_overlay/slot_grid.gd`) that both tabs use.
- **The fly-out:** the grow-and-drift to the middle is shared too, since both tabs now use it.
- **Cloud-only controls:** zoom, tilt and slide stay with the cloud tab.

## 6. Turning: everyone turns, the hovered one faces you (decided, 15–16)

This applies in both tabs:
- **Every model turns:** each one in view turns at `idle_turn_speed` (0.3 rad/s).
- **The selected one:** it eases the short way round to face the camera (its yaw 0, as set up in
  its slot) over `face_time` (0.35 s), then holds still.
- **Moving off:** the old one starts turning again from where it is.
- **While the tab bar has focus,** nothing is selected, so everything turns.

**Inspecting a cloud** starts from that front-facing yaw, and A puts it back facing front.

**Performance:** unselected slots redraw every `idle_redraw_frames` (3rd) frame. I'll check the frame
time with 12 clouds (F10) on the dev machine before committing.

## Files

**New:**
- `scenes/pickups/powerup_brick.tscn` and `.gd`
- `scenes/world/powerup_bricks.gd`
- `scenes/ui/powerup_card/powerup_card.tscn` and `.gd`
- `scripts/autoload/toolbox.gd`
- `scenes/ui/progress_overlay/slot_grid.gd`
- tests

**Changed:**
- `project.godot` (the autoload)
- `event_bus.gd` (`powerup_brick_collected`)
- `ek_test.tscn` (the bricks)
- `base_world.tscn` (the card)
- `progress_overlay.gd` / `.tscn` (tabs, the Tool Box, inspecting powerups, turning)
- `unlock_card.gd`, `pause_screen.gd`, `game_over_screen.gd` (the never-stack check, clearing
  `Toolbox`)
- the progress overlay tests (opening focus, turning)
- `CLAUDE.md`

## Tests (rules, not tuning)

**Unit:**
- **`Toolbox`:**
  - counts and stacks duplicates;
  - lists ids A–Z;
  - clears.
- **The roulette:**
  - never shows the same letter twice in a row;
  - lands on the rolled letter;
  - takes `spin_time` + `blink_time`.

**Scene (EK Test for the bricks, World 01 for the menu):**
- **Placement:** `brick_count` bricks inside the play area, `brick_spacing` apart, above the floor.
- **Collecting by flying in:**
  - the brick is gone;
  - the card opens and the game is paused;
  - after the blinks X closes the card;
  - the Tool Box holds one more of the rolled letter.
- **Too early:** X before the blinks end doesn't close the card.
- **Passing through:** a Zurd or a launched object passing through a brick doesn't collect it.
- **Respawning:** a collected brick returns after `brick_respawn_delay`, out of view, somewhere
  else.
- **Waiting:** the card waits while the pause menu is open.
- **Worlds:** World 01 has no bricks.
- **Tabs:**
  - the stick left / right on the tab bar switches tabs;
  - down enters the grid with the first item selected;
  - up from the top row returns to the tab bar.
- **The Tool Box:**
  - a duplicate shows `x2`;
  - the tokens are in A–Z order;
  - the card shows the hovered powerup's name;
  - X inspects (the token is centred and larger, and the description is beside it);
  - A puts it back.
- **Turning, in both tabs:**
  - the selected model ends facing front and still;
  - the others' yaw changes;
  - moving off starts the old one turning.
- **Reset World:** empties the Tool Box.

## Risks

- **Redrawing 12 slots** on the integrated GPU. If staggering isn't enough, unselected slots could
  render at half resolution.
- **Refactoring the overlay:** splitting out `SlotGrid` touches tested code, and the opening focus
  changes a tested rule (it always opened with the top-left cloud selected).
- **Two cards in a row** (a brick right after a cloud) may feel like a lot of pausing.

## Verification

1. Clean tree.
2. Full suite.
3. Commit, build `ek-test-rogue-1-4` and launch.
4. In EK Test:
   - fly ~10 minutes and note how often a brick turns up;
   - pick up several, a duplicate among them;
   - watch the roulette;
   - in Select, switch tabs with the stick, enter each grid and inspect a powerup;
   - check the turning and the frame rate (F3) with 12 clouds (F10).

## Answers

1. 6 at once, each back elsewhere after 60 s.
2. EK Test only.
3. Yes, the placeholder cube.
4. Yes, only the ship collects.
5. No HUD marker.
6. Yes.
7. No skipping.
8. All letters equally likely.
9. Yes, name and description once it lands.
10. The stick left / right switches tabs; pushing down once enters the highlighted tab, selecting its
    first item.
11. A–Z.
12. Yes.
13. X inspects: the token grows and is centred like cloud inspection, with the description on the
    screen beside it, not on the side card. The text is the Hello World placeholder.
14. Yes, a new run empties it.
15. Yes.
16. Yes.

## Answers to the follow-ups

17. Yes: up from the top row and A both return to the tab bar.
18. Opens with the tab bar in focus, *Cloud Inspection* highlighted, nothing selected.
19. Yes, X on the tab bar enters the grid.
20. The side card is hidden while the tab bar has focus.
21. The description goes to the token's right (the pair centred). Its look wasn't chosen: plain white text, to read as "on the screen", easy to change.
22. Yes, the stick turns an inspected token; no zoom or slide.
23. No: the side card shows only the name and count; the description shows only when inspecting.

## Questions asked (answered above)

17. **Getting back to the tabs:** pushing up from the grid's top row returns to the tab bar? And
    does A (back) in the grid also return to the tab bar? I recommend both.
18. **Where Select opens:** on the tab bar with *Cloud Inspection* highlighted and nothing in the
    grid selected (so everything turns)? Today it opens with the top-left cloud selected. Or should
    it open on the tab you were last on?
19. **X on the tab bar:** should it enter the grid too, like down? I recommend yes. It does nothing
    while the tab is empty ("No clouds yet").
20. **The side card while on the tab bar:** with nothing selected, should it be hidden, or show the
    first item? I recommend hidden.
21. **The inspected powerup's description:**
    - **Where:** to the token's right, with the token shifted left of centre so the pair sits
      centred on the screen (recommended)? Or below it?
    - **Look:** plain white text, or the same frosted glass as the card?
22. **Handling an inspected powerup:** does the stick turn the token by hand as it does a cloud? I
    recommend yes, but with no zoom or slide (Y / B, triggers) for tokens.
23. **The grid's side card:** should it show the same Hello World description too (under the name
    and `Count: 2`)? I recommend yes, so both places read the same table.

## As built (2026-12-15)

- **No `SlotGrid` helper.** The overlay's one grid now serves whichever tab is shown (`get_items()`:
  the clouds or the powerups held), so the existing grid, halo, stepping and inspect code is shared
  as it stands, with less churn than splitting it out.
- **Placement** doesn't skip spots under a roof or canopy. A brick hovers over the first solid thing
  straight below. EK Test (World 01's terrain) has no roofs.
- **The inspected powerup's description** is plain white text, as answer 21's look was left open.
- **The redraw cost with 12 clouds** isn't measured yet: it needs the build on the dev machine (F10
  for clouds, F3 for the frame rate).
- **Tests** (418 pass):
  - `tests/unit/test_toolbox.gd` and `tests/scene/test_powerup_bricks.gd` are new.
  - `test_progress_overlay.gd`:
    - the tests that assumed a cloud is selected on opening now enter the grid first;
    - "the selected cloud turns, the others stand still" became "faces front, the others turn";
    - new tests for the tab bar, the Tool Box and inspecting a powerup.
  - `test_pause_screen.gd`: Reset World empties the Tool Box.

## Follow-up after the first playtest (2026-12-15)

- **A longer roulette:**
  - `spin_time` 2 → 4 s;
  - `spin_end_interval` 0.3 → 0.45 s;
  - `blink_time` 0.9 → 1.2 s.
- **The world pulses behind the card:** while it spins and blinks, the world behind it pulses
  super-saturated, as for a new cloud (`SculptureFx.pulse_world_while_paused`: the payoff tween, set to
  play on while the game is paused).
- **The tab bar stands out more:**
  - The shown tab is bigger (32 px) than the other (24 px, dimmer).
  - While the tab bar has the focus, the shown tab eases up to 42 px, is marked `>`, and has a thicker
    pulsing line.
- **New checks:**
  - the world pulses during the spin;
  - the tab sizes and the `>` mark.
