# Slightly more latches

**Status:** built 2026-12-14. Approved: "build all three, we can dial back change three after if it proves to be too aggressive". Question 2 unanswered: Shadows only, as proposed.

## Goal

A latch is the only way to lose a run: it drains the arsenal, and an empty arsenal ends the run. So the
threat should be a little more present, but not constant.

## Today

A latch needs all of these:
- **Level:** wanted level 4 or 5.
- **The Zurd:** Hostile, can see the ship, nothing to eat in sight, and off its cooldown. The cooldown is
  `latch_cooldown`, 12 s after it last let go.
- **Room:** a free latch slot. Level 4 has 1 latcher at a time; level 5 has up to 9, though only 6 Zurds may
  attack the ship at once, so 6 in practice.

Every `ship_attack_roll_interval` (2 s), each eligible Zurd attacks with `ship_attack_chance` (50%). If it
attacks and latching is allowed, the attack is a latch with `latch_chance` (50%); otherwise it's a charge.

**Why latches are rare:** while there's food in sight, a Hostile Zurd always eats instead of attacking.
While the players are building, objects float everywhere, so the Zurds near them rarely have nothing to
eat.

## Changes (proposed)

1. **More of the attacks are latches:** `latch_chance` 0.5 → **0.65**. At levels 4–5, about two in three
   ship attacks become latches instead of one in two. Charges still happen.
2. **A shorter wait after letting go:** `latch_cooldown` 12 → **9 s**. A Zurd shaken off comes back a little
   sooner. Since dodges and swats still free the ship, this keeps pressure on without trapping the
   players.
3. **Shadows sometimes choose the ship over food:** a new `Zurd.ship_over_food_chance`, **0.25**.
   - **Who:** Shadows only, by role (`ZurdRole.ship_over_food_chance`, 0 for Grazers and Pursuit Zurds).
   - **When:** each time a Shadow at level 4 or above would pick an object to eat, it first rolls this
     chance. If it wins, it skips food for that look (`look_interval`) and may roll a ship attack instead.
   - **Why Shadows:** they hover near the players and see 350 m. This is what makes a latch possible
     *while building*, not only once the area has been eaten clean.

Unchanged:
- the level-4 cap of one latcher;
- the 2 s roll and the 50% attack chance;
- how a latch ends;
- the drain times (5 s at level 4, 3 s at 5).

Together that's a modest rise: one latch at a time at level 4, a bit more often, and Shadows able to
reach the ship mid-build.

## Files

- `scenes/characters/enemy/zurd.gd`: `latch_chance`, `latch_cooldown`, and the food-or-ship roll in
  `_choose_target`.
- `scenes/characters/enemy/zurd_role.gd` and `data/zurd_roles/shadow.tres`: `ship_over_food_chance`.
- `CLAUDE.md`: the ship-attack lines.

## Tests

- **A Shadow can pick the ship over food:** at level 4, with `ship_over_food_chance` 1 and an object in
  sight, a Shadow goes for the ship, not the object.
- **Food still wins below level 4:** at level 3 it goes for the object.
- **Food still wins for a Grazer** (chance 0).
- Existing latch and charge tests set `latch_chance` themselves and are unaffected.

## Verification

1. Run the full suite.
2. Build and launch.
3. Playtest at levels 4–5 while building: expect an occasional latch, not a steady stream.

## Risks

- Change 3 is the strongest of the three. If latches become too common, set `ship_over_food_chance` to 0
  first; changes 1 and 2 alone are a very small rise.

## Open questions

1. Build all three, or only 1 and 2 (the gentlest rise)?
2. Shadows only for change 3, or Pursuit Zurds too? (They're sent by the wanted level at 3–5.)

## As built

- **Rolled on the attack clock, not on every look.** Change 3 isn't rolled each time the Zurd looks for food.
  Looks come every 0.25 s, so a 25% roll per look would skip food almost every second. Instead it rolls once
  per `ship_attack_roll_interval` (2 s) in `Zurd._update_food_skip`:
  - **Who rolls:** only a Hostile Zurd at a level that unlocks latching, that the director allows another
    attacker, that can see the ship, and that isn't eating, holding a caught object or stealing.
  - **A win:** skips food for 2 s and rolls the ship attack at once. If that starts an attack, food stays
    skipped until the attack ends.
- **Rough odds:** an eligible Shadow with food in sight starts a ship attack about 1 time in 8 per 2 s
  (25% × 50%), and about two in three of those are latches. That's roughly one latch attempt per Shadow
  every 25 s at levels 4–5, with one latcher at a time at level 4.
- **Tests** (`test_zurd_attacks.gd`):
  - at level 4 a Shadow with the chance at 1 goes for the ship while food is still in sight; this test fails
    without the change;
  - at level 3 it doesn't attack while the food lasts;
  - the Grazer role's chance is 0.
