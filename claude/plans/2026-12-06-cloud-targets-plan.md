# Cloud targets: a second target that turns a sculpture into a cloud

Status: **draft, waiting for review** (2026-12-06). Nothing is built yet.

## Goal

A second kind of target, the **cloud target**. It shows up on a sculpture after every 5 hits
(meaning to be settled, question 1). A launched object that flies through it turns the
sculpture into a cloud at once, whatever its size. It works like today's shape target
(`SculptureTarget`: a ring floating in front of the sculpture toward the camera, at a random
spot over it, rocking, hit by fresh launches only), but it looks different: another colour,
with triangles around the ring. The main menu decides which targets a round has, so cloud
targets can replace shape targets or come with them.

## How it will behave (proposed; see the questions)

- **When it shows up.** Each sculpture counts its *hits* (question 1). Each time the count
  reaches a multiple of `cloud_target_every` (5), the sculpture gets a cloud target unless it
  already has one. The first one can come only once the sculpture holds `target_min_parts` (5).
- **Where.** The same placement as the shape target (`SculptureShaper._place_target`): in front
  of the sculpture toward the camera, at a random spot in a disc over it, rocking and bobbing.
  When the sculpture also has a shape target, the cloud target takes a spot at least
  `cloud_target_gap` away from it on screen, so the two rings don't overlap.
- **The hit.** A fresh launch (launched within `target_hit_window`, 10 s, as today) flying
  through it joins the sculpture (`MassManager.join_now`), then the sculpture turns into a cloud
  (`SculptureMass.force_cloud`). If a shape step is gliding then, the cloud forms when the glide
  ends, as a shape-target hit already does (`cloud_held`). The ring pops. `EventBus` gets a new
  signal `cloud_target_hit(mass)`, and `SculptureFx` flashes the hit.
- **How long it lasts** (question 4): proposed, until it's hit or the sculpture becomes a cloud
  some other way. No misses rule for it.
- **The ordinary cloud count stays** (question 5): a sculpture that reaches the round's cloud
  size still becomes a cloud. The cloud target is a shortcut to an early, smaller cloud.
- **Everything after a cloud forms is unchanged.** The cloud blast, the round's count, the
  fashion show stats and Progression's next cloud size all take it like any other cloud. Its
  stats might get a new entry, "cloud target", so the show can say how the cloud was made
  (question 9).

## Look (placeholder, like the shape target)

- A new scene `scenes/sculpture/cloud_target.tscn`, an inherited copy of `sculpture_target.tscn`:
  the same ring in a different colour (proposed cyan `Color(0.2, 0.9, 1.0)`, question 6), plus
  `cloud_target_triangles` (4) small flat triangles outside the ring, pointing in at it and
  turning slowly around it (`triangle_spin_period`, 6 s). The triangles rock with the ring.
- Unshaded, no shadows, the same pop as a hit shape target.

```
        ▼
     .-~~~-.
  ▶ (       ) ◀      cyan ring, triangles pointing in,
     '-___-'         slowly turning around it
        ▲
```

## Main menu

The *Sculpture targets* checkbox becomes a dropdown row, **Targets**, like the round's rows above
it (question 7):

- **Shape** (today's game, the default)
- **Cloud**: cloud targets only, no shape targets
- **Shape + Cloud**: both
- **Off**: no targets

Like the checkbox today, it's held in memory only, not saved (question 8). It applies to the next
world, not a running one.

## Changes

| File | Change |
|---|---|
| `scenes/sculpture/sculpture_shaper.gd` | `targets_on: bool` becomes `static var target_mode` (an enum: `SHAPE`, `CLOUD`, `BOTH`, `OFF`), with `shape_targets_on()` / `cloud_targets_on()`. A second dictionary of cloud targets per sculpture, the hit counting, placement that keeps the two rings apart, and the hit (join, then cloud). New exports under a *Cloud targets* group: `cloud_target_scene`, `cloud_target_every` (5), `cloud_target_gap`. F10 hits the nearest target of either kind |
| `scenes/sculpture/sculpture_target.gd` | Nothing, or a small hook for the triangles if the inherited scene needs it |
| `scenes/sculpture/cloud_target.gd` (new) | Extends `SculptureTarget`: builds and turns the triangles |
| `scenes/sculpture/cloud_target.tscn` (new) | Inherits `sculpture_target.tscn`, its own colour, `cloud_target.gd` |
| `scenes/sculpture/sculpture_mass.gd` | A per-sculpture count of hits toward the next cloud target (`cloud_target_hits`) |
| `scripts/autoload/event_bus.gd` | `signal cloud_target_hit(mass)` |
| `scenes/sculpture/sculpture_fx.gd` | A flash for the cloud-target hit (colour of the ring) |
| `scenes/ui/menus/main_menu.gd` | The checkbox becomes the *Targets* dropdown |
| `scripts/sculpture/sculpture_stats.gd`, fashion show card | Only if question 9 is yes |
| `CLAUDE.md` | Targets and shapes section, the menu |

## Tests

- `tests/scene/test_sculpture_shapes.gd` (or a new `test_cloud_targets.gd`):
  - no cloud target before the 5th hit; one after it, and a second only once the first is gone
    and 5 more hits came;
  - a fresh launch through it joins and turns the sculpture into a cloud below the cloud size;
  - an old launch or a broken-off object through it does nothing;
  - during a shape glide, the cloud waits for the glide to end;
  - Cloud mode: no shape targets; Shape mode: no cloud targets; Both: two rings, apart; Off: none;
  - F10 hits the nearest target of either kind.
- `tests/unit/test_main_menu.gd`: the *Targets* dropdown replaces the checkbox test, each choice
  sets `SculptureShaper.target_mode`.
- Existing shape-target tests set `target_mode = SHAPE` instead of `targets_on = true`.

## Risks

- **Progression climbs much faster.** Each cloud steps the Zurds up and raises the next cloud
  size, so clouds made at 5 parts make the Zurds Hard after 4 small clouds. (Question 5.)
- **Small clouds blast nothing.** The blast calm grows with size and is none at 5 parts or fewer,
  so early cloud-target clouds give no breather. Probably fine, but worth watching.
- **Two rings on one small sculpture** may crowd it or cover each other; `cloud_target_gap`
  handles the overlap, not the clutter.
- **The menu test and the shape tests** depend on `targets_on`; all of them change in the same
  step.

## Questions

### What counts

1. "Every 5 hits to a sculpture": which hits count?
   (a) **objects joining it** (any object fusing or combining into it, counted in parts),
   (b) only **objects the players launched** joining it,
   (c) **shape-target hits** (every 5th ring hit brings a cloud target; only in Shape + Cloud mode),
   (d) something else?
   I'd suggest (b): it rewards the players' own building and ignores loose junk drifting in.
2. Does the count restart when a cloud target appears, so the next comes 5 hits after that one
   (whether or not it was hit)? Or every 5th hit on the running total (5, 10, 15…), skipped when
   one is still up? (Both give the same timing in most cases; this decides the edge case.)
3. Should the first cloud target wait for `target_min_parts` (5 parts in the sculpture), or can
   it come on a 5-hit count alone? (With (b) in question 1 these are nearly the same.)

### How it behaves

4. How long does a cloud target last: until hit (my suggestion), a time limit, or until the next
   N joins? Should misses hide it as they hide a shape target?
5. While cloud targets are on, should sculptures still become clouds on their own at the round's
   cloud size? Or only through a cloud target? And should a cloud-target cloud count for
   Progression like any other (faster Zurd ramp, see Risks), or not raise the next cloud size?
6. Colour: is cyan right, or another colour? And how many triangles (3 or 4), pointing in or out,
   turning or still?

### Menu

7. Is one *Targets* dropdown (Shape / Cloud / Shape + Cloud / Off) what you want, or keep the
   *Sculpture targets* checkbox and add a second *Cloud targets* checkbox?
8. Should the choice be saved per computer (like the round's choices in
   `user://game_config.json`) or reset to Shape each time the game starts, as the checkbox does?

### Extras

9. Should the fashion show say a cloud was made by a cloud target (a line on its card)?
10. Should a cloud-target hit get a bigger effect than a shape hit (say the payoff pulse starts
    at the hit), or is the cloud forming effect enough?
11. Any Zurd reaction: e.g. should Zurds care about cloud targets (guard them, steal objects aimed
    at them), or leave them alone for now? I'd leave them alone.
