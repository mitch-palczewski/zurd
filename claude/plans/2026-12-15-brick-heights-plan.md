# Powerup Bricks at random heights — plan

Status: built 2026-12-15 (branch `EK_Test_Rogue_1.5`)

## Goal

Bricks no longer all hover just over the floor. Each one is placed at a random spot on the play area
(as now) **and at a random height**, so some sit low and some float high in the air.

## How it works today

`PowerupBricks` (`scenes/world/powerup_bricks.gd`):
- `_random_point()` picks a spot evenly over the play disc.
- `_hover_over()` casts a ray down (layer 1) and puts the brick's middle `brick_hover` (3 m) plus half
  its size above the first solid thing below.
- Spacing is measured flat, across the ground.
- The ship has no real height limit (`altitude_ceiling` is 10,000 m on the ship).

## Changes

1. **`scenes/world/powerup_bricks.gd`:**
   - New exports:
     - `min_height` (3 m): the brick's lowest gap above the ground. This is today's `brick_hover`,
       renamed.
     - `max_height` (150 m): its highest.
   - Each placement rolls a height between the two (evenly), above the first solid thing below the spot.
   - **Not inside scenery:** at the chosen spot, a box overlap check (the brick's size, on layer 1).
     If it overlaps anything (a tree, an arch, a flute section), that try is thrown away and another
     spot is picked. This uses the existing `placement_attempts`.
   - Spacing stays flat (bricks stay spread over the map, whatever their heights). Out of the ship's
     view and `respawn_min_distance` stay as they are.
2. **`tests/scene/test_powerup_bricks.gd`:** the placement test checks:
   - each brick is between `min_height` and `max_height` above the floor below it;
   - none overlaps solid scenery;
   - with `max_height` well above `min_height`, the heights aren't all the same (they vary).
3. **`CLAUDE.md`:** the Powerup Bricks text.

## Risks

- **High bricks may be missed:** a brick 150 m up is above where the ship usually flies, so it may be
  seen less often. The ~2-minute rate assumed every brick sits on the ship's usual level, so
  encounters may thin out. `max_height` is the knob for this.
- **A brick could hover over a tall thing:** placement measures from the first solid thing straight
  below. Over a mega tree's top, or the canopy if it ever gets a collider, the brick would sit
  above that. The canopy is backdrop only (no collider), so it's ignored.

## Verification

1. Run the full suite.
2. Commit, build `ek-test-rogue-1-5` and launch.
3. In EK Test, look for bricks at different heights.

## Open questions (a recommendation in each)

1. The height range: from 3 m to 150 m above the ground below. Recommended: 3–150 m. Give other numbers
   if you have a feel for how high you usually fly.
2. Heights spread evenly over that range, or favouring low (most low, a few high)? Recommended: evenly.
3. Skip spots inside scenery (trees, arches) and try another spot? Recommended: yes.
4. A returning brick also gets a fresh random height? Recommended: yes.
5. Keep the count at 6? Recommended: keep 6. High ones are seen from further away, which roughly
   balances the ones above your usual height.

## Answers (2026-12-15)

1. 3–150 m.
2. Evenly.
3. Yes.
4. Yes.
5. Keep 6.

## As built

As planned. `get_floor_height(point)` is public so the test measures each brick's gap the same way.
