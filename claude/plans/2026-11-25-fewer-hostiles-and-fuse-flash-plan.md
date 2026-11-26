# Fewer hostile Zurds, yellow flash when an object joins: plan

Branch: `tinker/pursuit-zurds`, the experimental EK test build (not merged into `main`; see
[the branch overview](../ek_test_branch.md)).

Status: built 2026-11-25.
- Decisions: trim both; only objects the players launched flash the sculpture (meta
  `LaunchObjectComponent.LAUNCHED_META`, announced by `EventBus.launched_object_joined`); combines flash
  the whole sculpture too.
- The Threat test now asks that a higher level never allows fewer Pursuit Zurds (some steps hold), and
  that the top allows more than level 1.

## 1. Slightly fewer hostile Zurds

**Today, two things make hostile Zurds:**
- **Pursuit Zurds:** the Threat Level (0–5) sends them, at most 0, 1, 2, 3, 4 and 6 by level
  (`ZurdThreat.pursuit_caps`). Threat rises with seen launches (1.5), Zurds turning Hostile (5), stuns (8)
  and drive-offs (12).
- **The cast turning Hostile:** a Zurd turns Hostile at anger 0.5 (`hostile_threshold`, lowered from
  0.6 on 2026-11-24). Anger rises from mess in view, seen launches and swats.

The longer knock-back means more stuns and drive-offs land, so Threat climbs faster than before.

**Proposal: trim both a little.**
- Pursuit caps go from 0, 1, 2, 3, 4, 6 to **0, 1, 1, 2, 3, 4**. Levels 1–3 add one fewer Pursuit Zurd,
  and the top level adds 4 instead of 6.
- `hostile_threshold` goes from 0.5 to **0.55**, halfway back to the old 0.6.

## 2. The building sculpture flashes yellow when an object joins

**Today:** an object fusing onto a sculpture gives that object a small swell, and only on that object.
Matching objects that combine flash yellow, also only on that object.

**Proposal:** whenever an object joins a sculpture that isn't a cloud yet, the **whole sculpture** turns
yellow for 100 ms, then snaps back. This covers:
- an object fusing on
- two loose objects fusing into a new sculpture
- an object combining with a matching piece on the sculpture

It uses the sculpture's existing flash (`SculptureMass.flash`, which already flashes white when masses
merge and red when a Zurd bites).

## Files

- `scenes/characters/enemy/zurd_threat.gd`: `pursuit_caps`.
- `scenes/characters/enemy/zurd.gd`: `hostile_threshold` default.
- `scenes/sculpture/sculpture_fx.gd`: on `object_fused`, and on `objects_combined` for a fused piece, flash
  the mass in `join_flash_color` (yellow) for `join_flash_time` (0.1 s).
- `scenes/sculpture/sculpture_mass.gd`: let `flash` hold a colour for a time (on, then off), besides
  blinking.
- `tests/`:
  - A check that a joining object flashes its sculpture yellow and that the flash clears after about
    0.1 s.
  - The Threat unit tests read the caps from the class, so they should need no change.

## Risks

- If many objects join quickly, the sculpture flickers yellow. That's probably fine, since each flash is
  feedback.
- A bite's red flash or a merge's white flash can cut off a yellow flash, or the other way round. Only
  one shows at a time.

## Verification

The tests, then the full suite, then a build to play.

## Questions

1. Should I trim **both** sources of hostile Zurds (fewer Pursuit Zurds, and the cast slower to turn
   Hostile), or only one? I'd do both, by the small steps above.
2. Should any object joining count, or only the players' launched ones? An object knocked loose and
   bumped back on would flash too. I'd count any object, since telling them apart adds complexity for
   little gain.
3. A combine with a matching piece already flashes that object yellow. Should the whole sculpture flash
   as well? I'd say yes, so every join looks the same.
