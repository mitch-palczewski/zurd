# Cut branches stay together as their own sculpture

Status: **built** 2026-12-13 (answers below). Branch `EK_Test_Rogue_1.3`.

## Goal

Today, when a piece holding two parts of a sculpture together is removed (a Zurd eats its last part,
the ship knocks it off, ...), the sculpture keeps its biggest connected group and **every object of the
other groups comes loose one by one** (`MassManager._settle`, Sculpture-Mass Design Doc §4.8). With the
small starting inventory, the bridges are often grown objects, and Zurds go for large objects first, so
one bite can scatter half a sculpture (2026-12-13 playtest).

New rule: **a cut-off group of 2 or more objects stays together as its own sculpture**, keeping those
objects' progress toward a cloud. Only a group of one object comes loose, as now. A sculpture left with
one object still comes loose, as now.

## How

In `MassManager._settle`, for each group after the biggest:

- **One object:** detached as a loose object, as now.
- **Two or more:** a new `SculptureMass` (`_create_mass`, at the group's middle) adopts the group's
  pieces (`SculptureMass.adopt_piece`, as merging does: shapes, visuals, links and the pieces' Zurd
  claims all carry over, since the pieces stay the same nodes). Then:
  - **Motion:** it moves with the old sculpture's velocity at its middle (`get_point_velocity`) and
    spin, plus a gentle push away from the old sculpture's centre (question 2).
  - **No instant re-merge:** two sculptures that touch merge at once today, and the halves may still be
    touching. So the two can't merge with each other for `split_merge_delay` (1 s, like
    `refuse_delay` for broken-off objects). After that a new contact merges them as usual, so pushing
    the halves back together heals the cut.
  - **Its marker:** it has `has_launched_object` if any of its pieces was launched by the players.
  - Both sculptures `refresh()` (mass, centre, cloud progress, jiggle).
- A new `EventBus.mass_split(from: SculptureMass, split_off: SculptureMass)` signal, for tests and later
  effects.

This applies wherever `_settle` runs: Zurd bites, ship and dash break-offs, growth break-offs, and an old
sculpture letting go of objects (detaching) (question 1).

## Files

- `scenes/sculpture/mass_manager.gd`: `_settle`, a `_split_off(mass, group)` helper, `split_merge_delay`,
  the merge check in `_process_merge`.
- `scripts/autoload/event_bus.gd`: `mass_split`.
- `claude/design/Sculpture-Mass Design Doc.md` §4.8 and §4.5 (the rule changes), `CLAUDE.md`.

## Tests (`tests/scene/test_sculpture.gd`)

- A chain of objects whose middle piece is eaten splits into two sculptures; the smaller one keeps all
  its pieces, and no object comes loose.
- A cut-off group of one object comes loose, as before.
- The two halves don't merge during `split_merge_delay`, even touching; after it, a new contact merges
  them.
- The split-off sculpture moves with the old one's velocity at its middle.
- A split-off holding a launched object has the HUD marker.

## Risks

- **More sculptures at once:** a sculpture can split repeatedly into several small ones. Each is lighter
  and easier to knock around.
- **Lures:** a split-off sculpture past the lure start draws its own pack (question 3), so a cut could
  bring a second pack in.
- **Detaching:** old sculptures let go of their last-added object every 20 s; if that object was a
  bridge, they now split instead of shedding a branch object by object.

## Questions

1. Should this apply everywhere objects leave a sculpture (Zurd bites, ship and dash break-offs, growth
   break-offs, detaching), or only to Zurd bites? I'd say everywhere, so the rule is one rule.
2. The push apart: the same gentle `detach_speed` (1 m/s) broken-off objects get, or none (the halves
   just carry on, separating only if they were already spinning)?
3. Lures: a split-off sculpture past the lure start (80% at first) draws its own pack, as any sculpture
   does, or should split-offs never lure? I'd keep the usual rule.
4. Is 1 s right for the halves not re-merging, and should they merge again when they touch after it
   (so a cut can heal)?

## Answers (2026-12-13)

1. **Everywhere** objects leave a sculpture: Zurd bites, ship and dash break-offs, growth break-offs,
   detaching.
2. **Keep the push:** `detach_speed` (1 m/s) away from the old sculpture's centre.
3. **Split-offs don't lure** for now: a split isn't a new sculpture reaching a stage. The split-off
   carries a `split_off` mark; a sculpture made by merging keeps it only if both halves had it.
4. **They re-merge** after `split_merge_delay` (1 s), including if they're still touching then, and
   re-merging draws no extra attention (no lure, no wanted score).
