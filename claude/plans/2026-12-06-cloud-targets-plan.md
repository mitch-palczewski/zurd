# Cloud targets: a second target that turns a sculpture into a cloud

Status: **built** (2026-12-07).

## Built differently from the plan

- `cloud_target.tscn` is a standalone copy of the shape target's scene (cyan), not an inherited
  scene, and `cloud_target.gd` has no class name: a new class isn't known to game-mode runs (the
  tests) until the editor rescans. The shaper and tests treat it as a `SculptureTarget`.
- The misses export is `cloud_target_hide_misses` (2), not `cloud_target_misses`, which is the
  sculpture's own count (`SculptureMass.cloud_target_misses`).
- The shaper's switches are `shape_targets_on` / `cloud_targets_on` (taken from `Difficulty` as the
  world starts), replacing the static `targets_on`.
- A hit on the cloud target sets `SculptureMass.cloud_wanted`; `refresh()` makes the cloud once the
  sculpture isn't `cloud_held`.
- F10 hits the nearest ring of either kind (measured to the ring, not the sculpture).
- The gauge asks the keeper `shows_cloud_size()`, which reads `MassManager.clouds_by_size`. Nothing is built yet.

## Goal

A second kind of target, the **cloud target**, separate from today's shape targets. After every
5 launched objects join a sculpture, it gets one. A launched object that flies through it turns
the sculpture into a cloud at once, whatever its size. It works like the shape target
(`SculptureTarget`: a ring floating in front of the sculpture toward the camera, at a random spot
over it, rocking, hit by fresh launches only) but looks different: cyan, with triangles around the
ring. Shape targets and cloud targets are two features that may clash, so the main menu turns
each on or off by itself.

## How it will behave (from the answers; follow-ups marked)

- **Two separate features.** Shape targets work exactly as today. Cloud targets have their own
  count, their own ring, their own misses. Each counts its own misses as if the other weren't
  there (answer 14). The one link: an object launched through the shape ring is a launched join,
  so it counts toward the next cloud target, and it isn't a cloud-target miss (answer 13).
- **The count.** Each sculpture counts **launched objects joining it** (bodies carrying
  `LaunchObjectComponent.LAUNCHED_META` that fuse or combine into it; one join is one count,
  whatever its parts), from `EventBus.object_joined`. The count runs only while the sculpture has
  no cloud target. At `cloud_target_every` (5) the sculpture gets a cloud target and the count
  goes to 0. There is no minimum sculpture size: a new sculpture qualifies as soon as 5 launched
  objects have joined it (answer 3). A new sculpture (two loose objects fusing) counts as **1**
  if either object was launched (answer 15): `MassManager._start_mass` emits `object_joined` once
  for it, so the shaper sees one join (a brand-new sculpture has no shape target, so no shape miss
  can come of it).
- **Merges** (answer 18): the sculpture that's kept keeps its own count and cloud
  target; the absorbed one's count and ring go with it.
- **Where.** The same placement as the shape target (`SculptureShaper._place_target`): in front of
  the sculpture toward the camera, at a random spot in a disc over it, rocking and bobbing. When the
  sculpture also has a shape target, the cloud target keeps `cloud_target_gap` from it on screen, so
  the two rings don't overlap.
- **The hit.** A fresh launch (launched within `target_hit_window`, 10 s, as today) flying through
  it joins the sculpture (`MassManager.join_now`) and the sculpture becomes a cloud
  (`SculptureMass.force_cloud`). If a shape step is gliding then, the cloud forms when the glide
  ends (`cloud_held`), as a shape hit already does. The ring pops. New signal
  `EventBus.cloud_target_hit(mass)`; no extra effect beyond the usual cloud forming (answer 10).
- **Misses** (answer 4). A fresh launch joining the sculpture without going through the cloud ring
  is a miss. After `cloud_target_misses` (2) misses the ring hides (a grey pop, as a shape target's
  does) and the count starts again from 0: 5 more launched joins bring a new one.
- **No clouds by size while cloud targets are on** (answer 5). With the *Cloud targets* box ticked,
  a sculpture becomes a cloud only through a cloud target (or the F9 cheat), never by reaching the
  cloud size. With it unticked, clouds form by size as today. A cloud-target cloud counts like any
  other for the round's score and for Progression (the Zurds step up with each one) (answer 12).
  The cloud size (dropdown or Progression's) does nothing then, so the cockpit's round gauge
  doesn't show the next cloud size while cloud targets are on.
- **It always comes back** (answer 17): misses only ever hide it until 5 more launched joins; it
  never ends for good.
- **Zurds ignore cloud targets** (answer 11). The fashion show doesn't mention them (answer 9).

## Look (placeholder, like the shape target)

- A new scene `scenes/sculpture/cloud_target.tscn`, inheriting `sculpture_target.tscn`: the same
  ring in cyan `Color(0.2, 0.9, 1.0)`, plus `triangle_count` (8) small flat triangles around the
  outside, **pointing out**, turning slowly around the ring (`triangle_spin_period`, 6 s). They
  rock with the ring.
- Unshaded, no shadows, the same pop as a shape target.

```
      ▲   ▲
   ◀ .-~~~-. ▶
     (       )      cyan ring, 8 triangles pointing out,
   ◀ '-___-' ▶      slowly turning around it
      ▼   ▼
```

## Main menu

Two checkboxes under the round's rows (answer 7):

- **Sculpture targets** (the shape targets, as today; on by default)
- **Cloud targets** (new)

**Both are off by default** (answer 16) on a computer with nothing saved. That changes today's
game: shape targets are on at every start now; after this, they're on only once ticked (and then
stay on, saved).

Both are saved per computer (answer 8) in `user://game_config.json` with the round's other choices,
by the `Difficulty` autoload (`get_shape_targets` / `set_shape_targets`,
`get_cloud_targets` / `set_cloud_targets`). `SculptureShaper.targets_on` goes; the shaper reads
`Difficulty` instead. A world takes them as it starts.

## Changes

| File | Change |
|---|---|
| `scripts/autoload/difficulty.gd` | The two target choices, loaded, saved and in `settings_changed` |
| `scenes/sculpture/sculpture_shaper.gd` | `targets_on` replaced by the two `Difficulty` choices, taken as the world starts (`shape_targets_on`, `cloud_targets_on`; tests set them). A second dictionary of cloud targets, the count and misses, placement that keeps the two rings apart, the hit (join, then cloud). New exports under *Cloud targets*: `cloud_target_scene`, `cloud_target_every` (5), `cloud_target_misses` (2), `cloud_target_gap`. F10 hits the nearest target of either kind |
| `scenes/sculpture/cloud_target.gd` (new) | Extends `SculptureTarget`: builds and turns the triangles |
| `scenes/sculpture/cloud_target.tscn` (new) | Inherits `sculpture_target.tscn`, cyan, `cloud_target.gd` |
| `scenes/sculpture/sculpture_mass.gd` | `cloud_target_count`, `cloud_target_misses`; `refresh()` skips the size cloud while clouds by size are off (a flag the shaper sets on the `MassManager`, e.g. `clouds_by_size`) |
| `scenes/sculpture/mass_manager.gd` | `clouds_by_size` (default true) |
| `scripts/autoload/event_bus.gd` | `signal cloud_target_hit(mass)` |
| `scenes/ui/menus/main_menu.gd` | The *Cloud targets* checkbox; both boxes go through `Difficulty` |
| `scenes/sculpture/mass_manager.gd` (also) | `_start_mass` emits `object_joined` once, with a launched body if either was |
| `scenes/characters/player/interior/` round gauge (and `RoundKeeper` if the text comes from it) | No "next cloud size" while cloud targets are on |
| `CLAUDE.md` | Targets and shapes section, the menu, the saved choices |

## Tests

- New `tests/scene/test_cloud_targets.gd`:
  - no cloud target before the 5th launched join; non-launched joins don't count; one after it;
  - a fresh launch through it joins and turns the sculpture into a cloud;
  - an old launch or a broken-off object through it does nothing;
  - 2 misses hide it, then 5 more launched joins bring a new one (joins while it's up don't count);
  - during a shape glide, the cloud waits for the glide to end;
  - a new sculpture from two launched objects counts 1; a launch through the shape ring counts and
    isn't a cloud-target miss;
  - with cloud targets on, a sculpture at the cloud size stays a sculpture; off, it becomes a cloud;
  - the round counts a cloud-target cloud, and the gauge hides the next cloud size;
  - both on: two rings, apart; each box alone gives only its own kind; both off: none;
  - F10 hits the nearest target of either kind.
- `tests/unit/test_main_menu.gd`: two checkboxes, each sets its `Difficulty` choice.
- `tests/unit/test_difficulty.gd`: the two choices save and load, both off with no file, and bad
  values fall back.
- Existing shape-target tests switch from `SculptureShaper.targets_on` to the new switch.

## Risks

- **Rings crowding** a small sculpture when both are on; the gap stops overlap, not clutter.
- **No size cap** with cloud targets on: a sculpture whose players keep missing grows without
  limit. Shape tests and growth break-off still apply as today.
- **Shape targets off by default** changes today's game: the team must tick the box once on each
  computer. Tests that rely on shape targets set the switch themselves.

## Answers (2026-12-07)

1. (b): only objects the players launched joining the sculpture count.
2. Shape targets and cloud targets are separate features; toggle each on or off alone or together.
3. No minimum size: separate features.
4. 2 misses hide it, then the 5 count resets.
5. No: with cloud targets on, sculptures don't become clouds by size.
6. Cyan; 8 triangles, pointing out, turning.
7. Two checkboxes.
8. Saved per computer.
9. No mention in the fashion show.
10. No extra effect.
11. Zurds ignore them.

## Answers (2026-12-07, second round)

12. Yes: cloud-target clouds count for the score and Progression; the gauge drops the next cloud size.
13. An object through the shape ring counts toward the 5 (and isn't a cloud-target miss).
14. Each feature counts its own misses separately.
15. A new sculpture from two launched objects counts 1.
16. Both off by default.
17. It always comes back after 5 more joins.

## Answers (2026-12-07, third round)

18. Merges: the kept sculpture keeps its own count and cloud target; the absorbed one's are lost.

## Questions asked (second round)

12. With cloud targets on, clouds come only from cloud targets. Does such a cloud count like any
    other for the round (the score), and for Progression (the Zurds step up per cloud)? The cloud
    size (dropdown or Progression's) then does nothing; should the cockpit's round gauge stop
    showing "next cloud size" while cloud targets are on?
13. Both on: an object launched through the **shape** ring joins the sculpture. Does it count
    toward the 5 for the next cloud target? Is it a cloud-target miss while a cloud ring is up?
    I'd suggest: it counts toward the 5, and isn't a miss (it hit a target).
14. Both on: does a launch that joins near a cloud ring but misses it also count as a shape-target
    miss, as today? I'd suggest yes: each feature counts its own misses as if the other weren't there.
15. A new sculpture starts when two loose objects fuse. If both were launched, does that count as
    2 (I'd suggest yes: two launched objects joined it)?
16. Default for a computer with no saved choice: Sculpture targets on, Cloud targets off?
17. Should the misses hide the cloud ring for good after some number (as the shape target's 11th
    miss does), or always come back after 5 more joins?
