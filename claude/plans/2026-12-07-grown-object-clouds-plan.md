# A grown object can become a cloud; the progress card counts its copies

Branch `eben/tinker` (local only). Status: **built** (2026-12-07; open questions answered with the defaults: same 25-part threshold, just ×N on the card).

## What the user saw

1. They launched far more than enough of one asset to make the first cloud, and no cloud formed. One
   object of another asset added to it made the cloud form at once.
2. The progress overlay's card listed `Tree_Stock_01 ×1`, though many copies went into that cloud.

## Why

- **The benchmark:**
  - The first cloud needs **25 parts** (`cloud_threshold_count` 25 in `game_systems.tscn`).
  - Each later cloud needs **3 more** (`cloud_threshold_step`): 25, 28, 31…
  - A grown object counts as all its parts.
- **Only sculptures are checked** (`SculptureMass.refresh`).
  - Copies of one asset never make a sculpture: they **combine** into one bigger *loose* object
    (`MassManager._combine_loose`), and nothing checks a loose object against the threshold.
  - It can hold 40 parts and never turn into a cloud.
  - The first different object fuses with it, which makes a sculpture. That sculpture is counted at
    once, already past 25, so it turns into a cloud straight away.
  - The Sculpture-Mass Design Doc §4.10 already says a combined object counts "for cloud progress …
    whether it is loose or in a mass", so this is a gap in the code.
- **The card's ×1:**
  - `CloudRecord.from_mass` counts each object in the cloud once (`inventory += 1` per piece).
  - A grown object of 30 copies is one piece, so it shows ×1.
  - `object_count` has the same problem.

## Changes

1. **A grown object turns into a cloud on its own** (`scenes/sculpture/mass_manager.gd`):
   - **When it triggers:** after `_combine_loose`, if the grown object holds at least
     `get_cloud_threshold()` parts.
   - **What happens:** the manager makes a one-object sculpture of it in place (`_create_mass` +
     `_fuse(body, mass, null)`, as `_start_mass` does for two). Its `refresh()` then turns it into a
     cloud with the whole payoff: the white burst, the puff-up, the blast, the rise to the sky and the
     log entry.
   - **Nothing changes for players** until the object reaches the threshold. Below it, the grown object
     stays loose as today.
   - It counts as a real cloud: it raises the next threshold by 3 and shows in the progress overlay.
2. **The card counts copies** (`scripts/progress/cloud_record.gd`):
   - `inventory[name]` and `object_count` add each object's **parts**, not 1 per object.
   - A 30-copy grown tree shows `Tree_Stock_01 ×30`, and "objects" is the true total.
   - `object_count`'s comment changes to match. The overlay's card code itself doesn't change.
3. **Docs:**
   - Repo `CLAUDE.md`: the sculpture-masses and progress-overlay notes.
   - The Sculpture-Mass Design Doc §4.10: add a line that a loose grown object reaching the threshold
     becomes a cloud.
   - The plan-log copy and its index row.

## Tests

- **`tests/scene/test_cloud_threshold.gd`:**
  - A loose object grown from one asset to the threshold becomes a cloud by itself (`cloud_formed`
    fires, `is_cloud`).
  - One part short, it stays loose.
- **`tests/scene/test_progress_overlay.gd`:**
  - A cloud holding a grown object records it with all its copies (a 3-part slab plus 1 other gives
    `{slab: 3, other: 1}`, `object_count` 4).
  - The existing check that the inventory adds up to `object_count` still holds.

The full suite must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit, build and launch.
4. In game:
   - Launch one asset again and again. Once the grown object reaches 25 copies, it becomes the first
     cloud by itself.
   - Open the progress overlay (Select): the card shows that asset ×25 (or however many).

## Risks

- **Clouds come sooner for one-asset spam.** One asset is now as good as a mix. That's what the design
  doc said all along, and the tough-chewing change makes growing one object a real strategy.
- **The cloud is one big object.** Its puffs and ridges cover one model, scaled up. It may look
  plainer than a mixed cloud. It's a look question for later.

## Open questions

1. **Should a single grown object become a cloud at all?** Proposed: yes, at the same 25-part threshold
   (the design doc's rule). The alternatives:
   - **Only mixed sculptures make clouds.** Then the bug is only that the overlay was confusing, and
     instead the grown object would need some other payoff.
   - **A higher threshold for one asset alone.**
2. **The card:** besides ×N per asset, do you want the line to show that it was one grown object (for
   example "Tree_Stock_01 ×30 (grown)")? Proposed: just ×N for now.
