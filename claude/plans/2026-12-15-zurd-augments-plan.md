# Zurd Augments: names, an automatic Use prompt, the full pulse, and one row of six — plan

Status: built 2026-12-15 (branch `EK_Test_Rogue_1.5`)

## Goal

1. **Roulette title:** the card's title "POWERUP!" becomes "ZURD AUGMENT!".
2. **Automatic question:** inspecting a token asks "Use …?" by itself. There's no second X.
3. **Full pulse:** using a token pulses the world like a new cloud or the roulette (the
   super-saturated payoff), not the light flash on the frozen still.
4. **Tab name:** "Tool Box" becomes "Zurd Augments" (changed from "Ship Augments" with the answers).
5. **No data card on that tab:** with the card gone, the six sockets fit across the display evenly.

## How it works today

- `ShipAbilityCard` builds its title as "POWERUP!". The rolled token's name comes from
  `Toolbox.get_display_name` ("Ship Ability X").
- `ProgressOverlay` takes a still of the world when it opens and turns 3D drawing off
  (`_freeze_backdrop`, `disable_3d`). A world pulse can't be seen behind it, which is why using a token
  flashes the still instead.
- The Tool Box: sockets 3 × 2 in the space left of the card. The card shows the hovered token's name.
  An inspected token sits left of the middle, its description to the right. A second X asks.

## Changes

1. **`ship_ability_card.gd`:** the title becomes "ZURD AUGMENT!".
2. **`progress_overlay.gd`:**
   - **Tab name:** `TAB_NAMES` [1] becomes "Zurd Augments".
   - **Automatic question:** it comes up once the token has settled in the middle (after `inspect_time`),
     starting on No. X answers. No, or A, sends the token back to its socket (questions 4–5).
   - **Full pulse:** using a token turns the world's drawing back on behind the overlay (the live view,
     blurred as on the pause screen) and plays `SculptureFx.pulse_world_while_paused` for the cloud's
     `payoff_beats` (3) beats. Then it takes a fresh still and stops drawing the world again. The
     backdrop flash (`use_flash_color`, `use_flash_time`) goes.
   - **No card on Ship Augments:** the card stays hidden on that tab. The sockets lay out across the
     full width between the margins (question 6), evenly spaced. The hovered token's name shows as
     question 7 decides.
3. **`toolbox.gd`:** the display name follows question 1.
4. **Tests:**
   - the card's title reads "ZURD AUGMENT!";
   - the tab reads "Ship Augments";
   - inspecting asks by itself, and No / A sends the token back;
   - using one pulses the world (`SculptureFx.get_payoff_saturation()` > 1.5 while the overlay is
     open);
   - no card on the tab, and the sockets span the width evenly.
5. **`CLAUDE.md`:** the overlay and Ship Ability Bricks text.

## Risks

- **Cost of the pulse:** the world is drawn while the pulse plays (about 2 s), as on the pause screen.
  It's frozen again after, so the Select menu's usual cost comes back.
- **Fresh still:** the still taken after the pulse shows the world as it is then (the game is paused,
  so nothing has moved).

## Verification

1. Run the full suite.
2. Commit, build `ek-test-rogue-1-5` and launch.
3. In EK Test:
   - collect a brick: the card reads ZURD AUGMENT!;
   - open Select, go to Ship Augments, inspect a token: the question comes up by itself;
   - answer Yes: the world pulses as for a cloud.

## Open questions (a recommendation in each)

### Names

1. A token's name: today "Ship Ability A". Should it become "Zurd Augment A" (as the card's title) or
   "Ship Augment A" (as the tab)? **Recommended: "Zurd Augment A"**, the same as the roulette that hands
   it over.
2. The question: "Use Ability?" becomes "Use Augment?" **Recommended: yes.**
3. The code names stay "ShipAbility…" (just renamed) and only the text on screen changes? **Recommended:
   yes.** Renaming again now churns every file. Rename the code once the name is settled.

### The automatic question

4. The stick picks Yes / No (left / right), so it no longer turns or tilts the token. It turns slowly
   on its own instead. **Recommended: yes.** Otherwise the stick does two things at once.
5. No (or A) sends the token back to its socket, since the question is the inspection. Or does No keep
   it in the middle (A sends it back)? **Recommended: No sends it back**, the same as A.

### Layout without the card

6. The six sockets: one row of six across the whole width? Or still two rows of three, now centred on
   the full screen? You said "fit across the display evenly", which reads as one row of six.
   **Recommended: one row of six.**
7. With no card, where does the hovered token's name show? **Recommended: plain white text centred
   below the row**, in the menu's font.
8. Inspecting a token: it sits left of the middle with its description and the question to its right,
   as now? **Recommended: yes.**

## Answers (2026-12-15)

1. No. Token names stay "Ship Ability A" for now; each will get its own name later.
2. Yes: "Use Augment?".
3. Yes: the code names stay.
4. Yes.
5. Yes.
6. No: two rows of three, centred, filling the full width now the card is gone.
7. Yes.
8. Yes.

The tab is **"Zurd Augments"**, not "Ship Augments".

## As built

- **Card title:** "ZURD AUGMENT!" (`ShipAbilityCard.get_title` for the test).
- **Tab and question:** the tab is "Zurd Augments" and the question "Use Augment?". Token names stay
  "Ship Ability X".
- **Automatic question:** it comes up once the inspected token has settled (`_inspect_amount` reaches 1).
  - The token turns at `idle_turn_speed` by itself, and the stick only picks.
  - No and A both send it back.
- **Full pulse, one change from the plan:** after a token is used, the world stays drawn live behind the
  blur until the overlay closes (`is_world_live`), instead of a fresh still being taken after the pulse.
  - A fresh still would need the overlay hidden for a frame (a visible flicker), because the still is
    taken from the screen.
  - The cost is the pause screen's: the world drawn behind a blur.
  - Closing brings the still back for the next opening.
  - `use_flash_color` / `use_flash_time` are gone.
- **No card:**
  - the card is hidden on Zurd Augments;
  - the sockets (still 3 × 2) are centred across the full width, with 64 px kept below them;
  - the hovered token's name shows there, in white (`get_tool_name`).
