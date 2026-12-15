# Ship Abilities: rename, a six-token cap, and a six-socket Tool Box — plan

Status: built 2026-12-15 (branch `EK_Test_Rogue_1.5`)

## Goal

1. **Rename:** "Powerup" becomes **Ship Ability** (a collected one is a *Ship Ability token*).
2. **At most six:** the map's bricks and the tokens held always add up to six.
   - Collecting a brick takes it off the map.
   - It only comes back once a token is used.
3. **Tool Box shows the cap:** the *Tool Box* tab frames six slots, evenly spaced.
   - The layout suggests that six is the most, without saying so in words.

A later step, not this plan: designing what each ability does, with distinct placeholder models for
each.

## How it works today

- **`PowerupBricks`** (EK Test only) keeps 6 bricks on the map. A collected brick returns after 60 s,
  whatever is held.
- **`Toolbox`** (autoload) counts powerups per letter, A to Z, with no limit. Nothing can be used
  yet: tokens only pile up.
- **The *Tool Box* tab** uses the cloud grid: 4 across, 3 rows. It shows one coin per letter held,
  with an `x2` / `x3` badge for duplicates.

## Changes (pending the answers below)

1. **Rename**, in what players see:
   - the card's and the Tool Box's names become "Ship Ability A" … "Ship Ability Z";
   - any other "Powerup" text on screen.

   Whether the code is renamed too is question 1.
2. **The cap:**
   - The `Toolbox` gets a `MAX_TOKENS` (6) and `get_total()`, counting every copy.
   - The bricks node keeps `brick_count − held tokens` bricks on the map.
   - A collected brick stays away until a token is used. Then a brick comes back after
     `brick_respawn_delay`, out of view, as returns do today.
   - Reset World and Try Again clear the Toolbox, so six bricks again.
3. **Using a token (placeholder):** a new `Toolbox.use(id)` removes one token and fires a `used`
   signal. How players trigger it for now is question 2.
4. **The Tool Box tab:**
   - it gets its own layout: six sockets, evenly spaced, centred in the space left of the card;
   - empty sockets show as faint outlined frames, so a row of six frames with some filled says
     "six at most" without words;
   - the Cloud Inspection grid stays as it is.
5. **Tests** (`test_toolbox.gd`, `test_powerup_bricks.gd`, `test_progress_overlay.gd`):
   - the names read "Ship Ability";
   - the bricks on the map and the tokens held always add up to six;
   - a collected brick stays away until a token is used, then comes back;
   - the Tool Box shows six sockets, filled in order, the rest empty;
   - using a token empties its socket.
6. **`CLAUDE.md`:** the Powerup Bricks and progress overlay text.

## Risks

- **No way to use tokens yet:** with no real abilities, the cap means a run fills its six tokens and
  then no more bricks come. The placeholder use (question 2) is what keeps the loop testable until
  abilities exist.
- **Code names drifting from the game's names** if only the visible text is renamed (question 1).

## Verification

1. Run the full suite.
2. Commit, build `ek-test-rogue-1-5` and launch.
3. In EK Test:
   - collect bricks and watch the map's count go down;
   - open the Tool Box and see six sockets filling;
   - use a token and see a brick come back after 60 s.

## Open questions (a recommendation in each)

### The name

1. Rename only the text on screen, or the code too: the `Toolbox` autoload, `PowerupBrick`,
   `PowerupCard`, the `powerup_brick_collected` signal, files and folders? **Recommended: both.** Rename
   the code to `ShipAbility…` (for example `ShipAbilityBrick`, `ShipAbilityCard`, `ShipAbilities`
   for the bricks node), so code and game don't drift apart. It's more files touched, but all mechanical.
   The tab stays "Tool Box"?

### Using a token (placeholder until abilities are designed)

2. How is a token used for now? **Recommended: in the Tool Box, inspect a token (X), then press X again
   to use it** (it leaves its socket and a brick comes back after 60 s). Alternatives:
   - a dev key;
   - a flight button that uses the first token held. The designed abilities will probably want one
     later, but which button is a design question.
3. Should using one do anything visible for now? A short flash or pulse would confirm it.
   **Recommended: the world pulse the roulette uses, short (1 beat).**

### The cap

4. Do duplicates count one each toward the six? Holding B, B, C is three. **Recommended: yes.** Six
   bricks means six tokens.
5. While six are held, no bricks are on the map at all? **Recommended: yes.** That's the rule as you
   described it.
6. When a token is used, the brick comes back after the usual 60 s, out of view? Or at once?
   **Recommended: after 60 s.**

### The Tool Box

7. Layout of the six sockets: one row of six, two rows of three, or three rows of two?
   **Recommended: two rows of three.** The slots are bigger than in a row of six, and the frame looks
   like a set.
8. One token per socket, so a duplicate takes two sockets (no `x2` badge any more), or stacked with
   the badge as now? **Recommended: one per socket.** Six sockets then always means six tokens, which
   is what makes the cap readable. The badge goes.
9. Sockets fill in the order picked up, left to right, a used one closing the gap? Or A to Z?
   **Recommended: in pickup order, closing gaps.**
10. Empty sockets: faint outlined frames (the beveled look, dimmer) and not selectable? The selection
    moves only between filled ones. **Recommended: yes.**
11. The card beside it keeps showing the hovered token's name. Should it also show the count, as
    "Ship Abilities 3 / 6"? **Recommended: no.** You asked for the cap to be suggested, not stated.
    The card shows the name only.

## Answers (2026-12-15)

1. Yes: rename the code too. The tab stays "Tool Box" (read as given).
2. Inspect a token with X. Then the question "Use Ability?" comes up with a yes / no answer.
   - Read as: a second X asks it, Yes / No, starting on No.
   - The stick picks, X answers, the Y / N keys work too, and A means No.
3. Yes: one beat of the world pulse.
4. Yes.
5. Yes.
6. Yes.
7. Two rows of three.
8. Yes, and the x2 badge goes.
9. Sockets fill in pickup order. A used token's socket closes the gap (read as given).
10. Yes.
11. No count.

## As built

**Rename:**
- `ShipAbilityBrick`, `ShipAbilityBricks`, `ShipAbilityCard` and `EventBus.ship_ability_brick_collected`
  replace the old names, with their files and folders.
- The test file is now `test_ship_ability_bricks.gd`.
- The `Toolbox` autoload keeps its name (it matches the tab).

**`Toolbox`:**
- Tokens are kept in pickup order.
- `MAX_TOKENS` 6; `add` returns how many fit.
- New `use_at`, `get_total` and `get_tokens`, and a `used` signal. `get_entries` is gone.

**Bricks:**
- A collected brick waits in `_away` until `Toolbox.used`. Then the one collected first gets the usual
  return timer.
- `place_all` stows as many bricks as tokens already held (`ShipAbilityBrick.stow`).

**Tool Box:**
- Its own layout on the shared slots: 3 × 2, centred, `socket_gap` / `socket_padding`.
- A `BeveledPanel` socket frame behind each slot, faint when empty.
- Item keys are `"place:id"` (`ProgressOverlay.tool_of`), so a duplicate has its own model. Models no
  longer held are freed.
- The `x2` badges are gone.
- The card shows the name only.
- "No tools yet" no longer shows: the six faint frames say it.

**The question:**
- It's a box below the description (`use_prompt_y`).
- The flash is played on the frozen view behind (`use_flash_color`, `use_flash_time`), because the world
  isn't drawn while the overlay is open.
- Using the last token goes back to the tab bar.

**Tests:**
- `test_toolbox.gd`: pickup order, the cap of six, using closes the gap.
- `test_progress_overlay.gd`: six sockets filled in pickup order; using asks first, then frees its socket;
  empty sockets with no words.
- `test_ship_ability_bricks.gd`: the bricks on the map and the tokens held add up to six; a collected brick
  stays away until a token is used.
