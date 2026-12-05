# Sculpture shape targets plan (2026-12-03)

Status: **built 2026-12-04** on `mitch/iteration-01`. The first F5 check asked for changes: see
*Playtest round 1* (built 2026-12-04) and *Playtest round 2* (built 2026-12-04, waiting for an F5 check) at the end.

## Goal

Give the players a reason to aim at a sculpture. Once a sculpture holds 5 objects, a **yellow spinning
ring** (a target) sits just outside it, turning with it. Hitting the target with a launched object
joins that object to the sculpture at once and makes the sculpture **rearrange itself one step toward
a random simple shape** (a T, L, V, + or U). Each hit moves every object a bit further; after the 5th
hit the sculpture has the shape. The steps are gentle glides, not snaps.

The shapes aren't letters to be read, just distinct outlines, so sculptures stop all looking like
heaps. They stay ordinary sculptures: they spin, roll, get pushed by physics and Zurds, shed and get
eaten. The arrangement is loose, with some randomness, not a neat grid.

This is a first look to judge by playing: whether it reads on the walls, and whether it's too overt.
Later we might give each shape its own target colour so the players choose which shape to build,
finishing a shape should do something, and a sculpture may need more than one target. This plan
leaves room for these but builds none of them: one yellow target per sculpture, the shape picked at
random, and finishing it only blinks and fires a signal.

## How it plays

1. A sculpture reaches 5 objects (combined objects count all their parts, as for clouds). A target
   appears just outside it, on the side facing the ship, and turns with the sculpture.
2. A launched object flies into the target. It **joins the sculpture at once**, the target pops, the
   sculpture flashes yellow and, the first time, picks a random shape. Every object glides (about
   1 s) a fifth of the way from where it is toward its place in the shape, turning as it goes.
3. A new target appears after a short pause. Each hit moves every object further: a quarter of the
   remaining way on the 2nd hit, a third on the 3rd, half on the 4th, all of it on the 5th.
4. After the 5th hit every object is in its place: the shape is done. The sculpture blinks yellow and
   no more targets appear on it. (A later build decides what a finished shape earns.)
5. Everything else about sculptures stays as it is: they spin and drift, keep growing toward a
   cloud, Zurds still eat them, settled ones still shed objects, and new objects can still fuse in. A
   sculpture that becomes a cloud keeps its shape.

## Approach

### The shapes (`SculptureShape`, data in `data/sculpture_shapes/`)

A resource per shape, tunable in the Inspector like the Zurd roles: a name, its **strokes** (line
segments in a flat 2D frame, e.g. a T is one bar across the top and one down the middle) and a
`target_color` (yellow for all of them now; the hook for coloured targets later). Five files:
`t.tres`, `l.tres`, `v.tres`, `plus.tres`, `u.tres`. The shaper picks from a list of them, so adding
or removing a shape is a data change.

### Laying out a shape (`ShapeLayout`, a plain class, unit-tested)

Given a shape and the sculpture's objects (each with the length of its longest edge), it returns one
place per object, a position and a rotation:
- **Position, by real length:** the objects are shared out over the strokes so each stroke's total
  length matches its share of the shape, and on each stroke they're laid **end to end by their
  longest edges** (`shape_spacing`, 1.0 = touching). So neighbours touch or nearly touch, a big
  (combined) object takes more room just by being longer, and the shape grows with the sculpture.
  A stroke that starts at a joint starts just past the objects already there. Every stroke gets at
  least one object when there are enough of them, so even 5 objects show the shape. It's a simple
  estimate from each object's box (`MassPiece.get_shape_bounds`), not an exact contact check: some
  neighbours will be a little apart or overlap a little, especially where strokes meet or objects
  are odd shapes.
- **Rotation:** each object turns so its **longest edge lies along its stroke** (on a horizontal line,
  horizontal), turning as little as it can to get there. It's never exact: each object gets a
  **random tilt** of up to `shape_tilt` (12°) away from the stroke, rolled once when it first gets a
  place and kept, so it doesn't wobble from step to step.
- **Matching, with shuffling:** on each hit, objects are matched to places nearest-first from where
  they are then. Objects may trade places from one hit to the next, which reads as the sculpture
  reorganising itself.

The shape is fixed **in the sculpture**, centred where the sculpture's centre was when the shape was
picked, in the sculpture's own vertical plane (its local X and Y), whichever way that faces. It
turns, rolls and drifts with the sculpture.

### Moving the objects (no remembered start)

Nothing about where an object started is stored. On each hit, with *k* hits still needed including
this one, every object glides over `step_time` from where it is now **1/k of the way** to its place,
in position and turned the same fraction toward its rotation (1/5, then 1/4, 1/3, 1/2, then all the
way). The layout is worked out fresh at each hit, from the objects the sculpture holds then.

- **Between hits nothing moves.** An object that fuses, combines or is eaten changes the sculpture
  as today and waits for the next hit to be pulled along.
- **Once the shape is done,** any change to the sculpture (an object joining, combining, being eaten
  or shed) re-lays the shape and everything glides all the way into place.

A fused object is its visuals (a `MassPiece`) plus its collision shapes on the mass; both move and
turn together around the object's middle (`MassPiece.set_layout_transform`), outside physics
callbacks, in the mass's own space, so the glide works while the sculpture spins. The body's centre
of mass is refreshed at the end of each glide.

**Gliding never combines objects.** Combining only happens when a loose object joins a sculpture or
two sculptures merge; objects inside one sculpture don't touch each other as far as the physics is
concerned, so two matching objects gliding side by side stay two objects at their own size. A test
holds this.

**Growing never bumps objects off a shaped sculpture.** Today, an object that grows by combining
knocks off the neighbours it now pushes into (growth break-off, Design Doc §4.10). In a sculpture
with a shape, it doesn't: the overlap stays until the next step (at once on a target hit, or once the
shape is done), which lays the grown object out by its new length and moves the neighbours aside.
Sculptures without a shape keep today's break-off.

The objects' structure links (what falls off with what, Design Doc §4.8) aren't touched: an object
that falls off is simply gone from the shape.

### The target (`scenes/sculpture/sculpture_target.tscn`)

- A yellow ring (`TorusMesh`, unshaded, a little glow), about `target_size` (1.5×) the average
  object length in the sculpture, spinning like a coin about its own axis (`target_spin_speed`, 1
  turn a second). Drawn like anything else (hidden when behind the sculpture).
- **One per sculpture.** It's a child of the sculpture at a fixed point in the sculpture's frame:
  out from the sculpture's centre toward the ship (as it was when the target appeared), just past the
  sculpture's outer edge (the farthest object's reach) plus `target_gap`. It moves only with the
  sculpture. When the sculpture grows or shrinks, the point is pushed out or pulled in along the same
  direction. After a hit the next target picks a new point, toward the ship again.
- An `Area3D` (sphere a bit larger than the ring) on the objects' layer. A **hit** is a loose object
  launched from the ship within `target_hit_window` (10 s) entering it, at any speed, bounced or not.
  The launch time is stamped on each object as it's launched (from `EventBus.object_launched`);
  objects that broke off a sculpture are new copies without it, so they never count. Sculptures and
  Zurds are ignored.
- On a hit the object **joins the sculpture at once** (no hit count, no launch no-stick time). If it
  **touches** a matching object it combines with it, as any join does; otherwise it fuses right where
  it is (at the ring it usually touches nothing, so it usually fuses). Being a normal join, it resets
  the sculpture's detach timer and fires the usual join flash and HUD marker. The step it triggers
  then pulls it in with the rest.

### The shaper (`SculptureShaper`, a node in `game_systems.tscn`)

Holds the tunables and runs everything, like the `MassManager`. Every physics frame it looks at each
live sculpture (not clouds): adds a target when one has at least `target_min_parts` (5) and isn't
done, removes it below that (hits kept), takes hits (queued from the area callback, applied in its
`_physics_process`), asks the `MassManager` to join the hitting object (`request_join(body, mass)`,
a new public request), picks the shape, runs the steps and glides, and re-lays a done shape when the
sculpture changes (noticed by part count and piece list, as detaching does).

The state lives on the sculpture: `SculptureMass.shape`, `shape_hits`, `is_shape_done()`, and each
`MassPiece`'s tilt. **Merges need no code:** the bigger sculpture survives a merge already, so it
keeps its own shape and hits; the smaller one's are dropped, and its objects get places at the next
step.

**Turning it off:** an `enabled` export on the node, and a *Sculpture targets* checkbox on the main
menu next to the Difficulty dropdown (on by default, not saved).

### Events and effects

- `EventBus.sculpture_target_hit(mass, hits)` and `EventBus.sculpture_shape_done(mass)` (the hook
  for what a finished shape earns later).
- `SculptureFx` (placeholders, like the rest): the target pops (scale up and fade), the sculpture
  flashes yellow on a hit (`flash_hold`, as when a launched object joins) and blinks a few times
  when the shape is done.
- The mass's debug label adds the shape and hits (`12/60 T 3/5`).
- **F10 cheat** (`dev_target_hit`, in `DevCheats` like F9): counts a hit on the nearest sculpture
  with a target, without an object.

### Tunables (on `SculptureShaper`)

| Name | Start value | What |
|---|---|---|
| `enabled` | true | the whole feature |
| `shapes` | the five files | shapes picked from at random |
| `target_min_parts` | 5 | objects a sculpture needs before a target appears |
| `hits_to_complete` | 5 | hits from heap to finished shape |
| `step_time` | 1.0 s | glide per step |
| `shape_spacing` | 1.0 | spacing along a stroke (× the objects' longest edges; 1 = touching) |
| `shape_tilt` | 12° | most an object's longest edge is tilted off its stroke |
| `target_respawn_delay` | 1.5 s | pause before the next target |
| `target_size` | 1.5 | ring size, × the sculpture's average object length |
| `target_spin_speed` | 1 turn/s | the ring's spin |
| `target_gap` | 0.5 | how far the ring floats past the sculpture's edge (× average object length) |
| `target_hit_window` | 10 s | how long after launch an object still counts |

## Files

| File | Change |
|---|---|
| `scripts/sculpture/sculpture_shape.gd` | new resource class |
| `data/sculpture_shapes/*.tres` | the five shapes |
| `scenes/sculpture/shape_layout.gd` | new plain class: the shape's places |
| `scenes/sculpture/sculpture_shaper.gd` | new node: target, hits, steps, glides |
| `scenes/sculpture/sculpture_target.tscn` + `.gd` | the ring and its area |
| `scenes/world/game_systems.tscn` | add `SculptureShaper` |
| `scenes/sculpture/mass_manager.gd` | `request_join`: join an object to a given sculpture now; no growth break-off in a shaped sculpture |
| `scenes/sculpture/sculpture_mass.gd`, `mass_piece.gd` | shape state, tilt, `set_layout_transform` (moves and turns a piece with its shapes), debug label |
| `scenes/sculpture/sculpture_fx.gd` | hit and done effects |
| `scripts/autoload/event_bus.gd` | the two signals |
| `scenes/ui/menus/main_menu.gd` | the checkbox |
| `scenes/world/dev_cheats.gd`, `project.godot` | F10 cheat: a new `dev_target_hit` action |
| `tests/unit/test_shape_layout.gd`, `tests/scene/test_sculpture_shapes.gd`, `tests/unit/test_main_menu.gd`, `tests/scene/test_dev_cheats.gd` | tests |
| `CLAUDE.md`, `claude/ONBOARDING.md`, `tests/README.md`, Sculpture-Mass Design Doc (new §4.11) | describe it |

## Steps

1. `git status` on `mitch/iteration-01`; ask about anything uncommitted before starting.
2. `SculptureShape`, the five shapes and `ShapeLayout`, with the unit tests.
3. `request_join`, the target scene, `SculptureShaper`, the mass and piece state, the signals, with
   the scene tests.
4. Effects, the debug label, the main-menu checkbox and the F10 cheat.
5. Docs. Full test run. Then an F5 check by you: do the shapes stand out, and is it too overt?

## Tests

Rules, not tuning (`tests/README.md`):

**`tests/unit/test_shape_layout.gd`**
- Every shape file loads, has strokes, and the names differ.
- For each shape and 1 to 40 objects of mixed lengths: one place per object, every centre on a
  stroke, neighbours on a stroke about their half-lengths apart (touching), and a longer object
  taking more room.
- With at least as many objects as strokes, every stroke gets one.
- Each object's longest edge lies along its stroke within `shape_tilt`, and not exactly along it.
- An object keeps its tilt from one layout to the next.

**`tests/scene/test_sculpture_shapes.gd`** (in `zurd_world01.tscn`)
- No target on a sculpture of 4 objects; one appears at 5, also when a combined object brings it to 5.
- The target stays outside the sculpture and turns with it; after a hit the next one appears after
  the delay.
- A launched object into the target joins that sculpture at once and counts one hit. A slow launched
  object that bounced still counts; an object that broke off a sculpture doesn't, nor one launched
  longer ago than the window.
- Each hit moves every object 1/k of the way to its place (k = hits still needed), gliding (no jump
  in one frame), while the sculpture is free to spin. Between hits a newly fused object stays put.
- Two matching objects gliding next to each other never combine; no object changes size while gliding.
- The object that hits a target combines with a matching object it touches and no object breaks off;
  touching no match, it fuses.
- After `hits_to_complete` hits every object is in its place, `sculpture_shape_done` fired once and
  no target appears again. An object joining a done shape then glides all the way into a place.
- Falling below 5 objects removes the target and keeps the hits.
- A sculpture turning into a cloud loses its target, and its objects stop gliding.
- `enabled` off: no targets at all.

**`tests/unit/test_main_menu.gd`**: the checkbox shows the current setting, and toggling it sets it.

**`tests/scene/test_dev_cheats.gd`**: F10 counts one hit on the nearest sculpture with a target.

## Risks

- **The shape is bigger than the heap.** Spreading the objects out can push into the terrain or
  another sculpture; the physics pushes the sculpture out, and touching another sculpture merges
  them, as any growth does today. Slow glides keep it gentle.
- **Few objects make crude shapes.** 5 objects is the least that can show a T, L, V, + or U; big
  combined objects make lumpy ones. To judge at F5.
- **Touching is approximate:** laid end to end by box sizes, odd-shaped objects (an arch, a long
  diagonal piece) will leave small gaps or overlap a little. Accepted: no exact contact solving.
- **Overlaps wait for the next step:** before the shape is done, an object that grows by combining
  (without a target hit) overlaps its neighbours until the next hit, since break-off is off.
- **A shaped sculpture can't shed by growing:** with growth break-off off, a sculpture of many
  combined objects grows long shapes instead. Zurds and detaching still take objects away.
- **Spinning hides shapes.** Seen edge-on a shape is a line. They needn't be read, only look
  distinct; to judge at F5.
- **Fusing at the ring:** the object sticks where the ring is, a little outside the sculpture, until
  the step it triggers pulls it in (within the same second).
- **Objects pass through each other while gliding and shuffling** (they're one body), which may look
  odd for a moment.
- **Moving collision shapes every frame of a glide** makes the physics rebuild the sculpture's shape
  each frame for about a second. Fine at normal sizes; if a big sculpture stutters, the shapes can
  jump once at the end while only the visuals glide.

## Answered (2026-12-03, 2026-12-04)

1. A sculpture holding at least 5 objects, combined or not.
2. One target per sculpture for now; more will probably be needed later.
3. It doesn't jump around (see 23).
4. Around the sculpture (see 22).
5. The object that hits it joins the sculpture immediately.
6. The rule is there so random objects don't count; a launched object that bounced and slowed must
   still count (see 24).
7. Yellow alongside the HUD markers and join flash is fine.
8. 5 hits.
9. T, L, V, + and U; distinct shapes, not necessarily letters.
10. Picked at random on the first hit.
11. No rotation lock: the shaped sculpture spins, rolls and is moved by physics and Zurds.
12. Not too organised: objects line up with some randomness.
13. About 1 s per step.
14. Nothing more for now; a later build gives a finished shape a purpose.
15. New objects take a place in the shape, also after it's done.
16. A hit counts as a normal join; shaped sculptures act like any other and can be destroyed.
17. On a merge, the surviving (bigger) sculpture keeps its shape (simplified in review F).
18. Below 5 objects the target goes and the hits are kept.
19. Clouds keep the shape; it needn't be readable.
20. No change to the Zurds.
21. Yes to a main-menu toggle.
22. A small ring like a target, outside the sculpture.
23. It turns with the sculpture and doesn't move otherwise.
24. Any object from the ship, at any speed, within 10 s of its launch.
25. Objects line up along the shape, touching, each object's longest edge along its stroke but never
    exactly, with a random tilt so it looks organic. Moving into the shape never combines objects
    or scales them up.
26. Keep it simple: the sculpture's own plane, whichever way it faces.
27. A *Sculpture targets* checkbox next to the Difficulty dropdown, on by default, not saved.
28. Yes to an F10 cheat that counts a hit on the nearest sculpture's target.
29. Build on `mitch/iteration-01`.
30. The object that hits a target can combine, and nothing gets bumped off: the others just move.
    Objects in the shape touch or nearly touch, without heavy contact code.
31. It combines only when it actually touches a match.
32. No growth break-off for any combine in a sculpture that has a shape.

**Review (2026-12-04):** A: no remembered start; each hit moves objects 1/k of the remaining way.
B: lay out by real length (no spots per part). C: keep nearest-first matching each hit, for the
shuffling. D: the target sits at a fixed point in the sculpture's frame. E: structure links left as
they are. F: the bigger sculpture keeps its shape on a merge. G: one target, no count setting.

## Open questions

None.

## Build results (2026-12-04)

Built as planned, with these differences and details:
- **`MassManager.join_now`** instead of a queued `request_join`: the shaper checks hits in its own
  `_physics_process` (outside physics callbacks), so it joins the object at once and the step that
  follows includes it, in the same frame.
- **The object that hits a target goes all the way to its place** in that step, while the others
  move their 1/k. Moving it only 1/k left it hanging at the ring, a few metres off the sculpture,
  until the last hit. It's one line in `SculptureShaper.hit_target` if it should move with the rest.
- **Sharing out:** each stroke gets a number of objects by its length (at least one each when there
  are enough), then they're laid end to end by their real lengths, so a stroke holding big objects
  simply runs longer.
- **Joints:** a stroke starting at an earlier stroke's end starts where that stroke's objects
  ended; one starting elsewhere on an earlier stroke starts at that point; both leave half an
  object's thickness clear. A stroke no other stroke starts from is centred on its middle (the T's
  bar, the +'s bar). The five shapes are written to suit this (`data/sculpture_shapes/`).
- **The ring** sits beyond the farthest object along its direction (projected), so it hugs the
  side it's on; it's sized from the average longest edge of the sculpture's objects.
- **State:** `SculptureMass.shape`, `shape_origin`, `shape_hits`, `shape_done` (a field, not
  `is_shape_done()`), `MassPiece.shape_tilt`. Tilts lean 30–100% of `shape_tilt`.
- **Main-menu switch:** `SculptureShaper.targets_on`, a static held in memory (on at start).
- **Effects:** `SculptureFx` exports `target_hit_flash_*` and `shape_done_blink*`; the target's own
  pop (swell and fade) is in `SculptureTarget`.
- **A target hit shoves the sculpture** like any fuse: the world's `fuse_push` (7.15) and
  `fuse_spin` (3.25) apply, so a fast hit knocks and spins it. Unchanged on purpose (a hit is a
  normal join), but worth watching at F5.
- **Tests added:** `tests/unit/test_shape_layout.gd` (8), `tests/scene/test_sculpture_shapes.gd`
  (14), one in `tests/scene/test_dev_cheats.gd` (F10) and one in `tests/unit/test_main_menu.gd` (the
  checkbox).
- **Checked by eye** (windowed screenshots in the scratchpad, not committed): the layouts of all five
  shapes at 5, 8 and 14 objects, and in world 1 a heap of 8 objects with its ring, then each of the
  5 steps into a +.
- **Not done here:** the F5 check by you: do the shapes stand out, is the ring easy to hit, and is it
  too overt?


## Playtest round 1 (2026-12-04)

Mitch's F5 feedback:
- The yellow target shouldn't spin. It should face the player (billboarded) and be much smaller. It
  should move with the sculpture but always be visible to the player.
- The shapes are too thin. They should look like a mass of objects, not objects spelling out a
  letter.

### Changes (answers 33–40 below)

**The target**
- **No spin; faces the camera.** The ring always faces the active camera (a billboard), so it reads
  as a flat yellow circle. `target_spin_speed` goes.
- **A fixed size, about a third of today's ring:** `target_size` becomes a size in metres, **6 m**
  across, the same on every sculpture. (Today's ring was 1.5× the sculpture's average object
  length: objects are about 3 m long in the catalog and launched 1–7× that, so a typical ring was
  about 18 m across.)
- **A fixed spot facing the player:** each frame the ring sits on the line from the sculpture's
  centre toward the camera, just past the sculpture's near side (its farthest object that way, plus
  `target_gap`). It follows the sculpture's position but not its spin, so it always sits on the
  sculpture's middle as the player sees it. It's no longer turned with the sculpture: the target
  stays a child of the sculpture (so it goes when the sculpture does) but is placed in world space
  (`top_level`). Launching straight at a sculpture will usually hit it; that's accepted for now.
- **Drawn normally:** being in front of the sculpture, the sculpture never hides it; Zurds,
  objects and scenery in front of it still can.
- **Hit area matches the ring:** a sphere the ring's radius (3 m), so a hit needs real aim.
- **No marker** for targets off screen.

**Globs with a shape tendency**
- **Each stroke becomes a thick bar,** so the finished shape is a stubby glob of objects that only
  leans toward a T, L, V, + or U. On each stroke the objects are laid in several **lanes** side by
  side (across the stroke, in the shape's plane) and in **layers** front to back (out of the plane),
  each lane end to end by real length as now, staggered like bricks.
- **Proportions:** lanes are worked out from the object count so each bar is about
  `stroke_boldness` (0.7) as wide as the longest stroke is long; layers are about as many as the
  lanes (`layer_share`, 0.75 of the lanes, at least one), so the glob is about as deep as it is wide
  and doesn't vanish edge-on. Every stroke has the same width and depth. More objects make a bigger
  glob with the same proportions; few objects make a small stubby pile.
- **Packed tight:** neighbours overlap a little (`shape_packing`, 0.85 = 15% overlap) so the glob
  reads as one mass.
- **Loose:** the tilt goes up from 12° to **40°** (`shape_tilt`; each object leans 30–100% of it), and
  each object keeps a small random **offset** within its spot (`shape_jitter`, up to 20% of its size),
  rolled once and kept like its tilt.
- **Joints:** a stroke that starts at or on another starts half a bar width past it, so the bars
  meet without piling into each other.
- Unchanged: objects turn their longest edge along their stroke (now loosely, with 40° of tilt);
  matching stays nearest-first (the shuffling); a combined object takes more room in its lane by
  being longer; every stroke gets at least one object when there are enough.

### Files
- `scenes/sculpture/sculpture_target.gd` / `.tscn`: no spin; billboard material; `top_level`.
- `scenes/sculpture/sculpture_shaper.gd`: places the ring toward the camera each frame (the
  viewport's camera, or the ship when there is none); `target_size` in metres (6), the hit sphere the
  ring's size; `target_spin_speed` removed; new `stroke_boldness`, `layer_share`, `shape_packing`,
  `shape_jitter`; `shape_tilt` 40; rolls each piece's offset with its tilt.
- `scenes/sculpture/shape_layout.gd`: lanes and layers per stroke, brick stagger, packing, offsets.
- `scenes/sculpture/mass_piece.gd`: `shape_offset` kept beside `shape_tilt`.
- Docs: CLAUDE.md (Targets and shapes), ONBOARDING, Sculpture-Mass Design Doc §4.11, this plan's
  Build results.

### Tests
- `tests/unit/test_shape_layout.gd`: *lined up end to end* becomes *each lane runs end to end along
  its stroke*; new: *more objects make more lanes and layers*, *every stroke has the same width*,
  *objects fill layers out of the plane*; *never pile onto one spot*, *a longer object takes more
  room*, *centred* and *already in place stays* stay; the tilt test allows the offset.
- `tests/scene/test_sculpture_shapes.gd`: new *the ring sits between the sculpture and the camera,
  past its near side, and keeps its size as the sculpture grows*; the hit tests keep working.
- No test on tuning (lane counts, sizes).

### Risks
- A glob may lean so little toward its shape that nobody sees one. `stroke_boldness` is the dial
  (lower is thinner); I'll check all five shapes by eye at 10, 15 and 20 objects before handing over.
- A 6 m ring on a far, huge sculpture may be hard to see. It's the size you asked for; a minimum
  size on screen could come later.
- The ring right in front of the sculpture's middle makes hits easy; it was chosen to try first.

### Answered (2026-12-04)
33. A fixed spot facing the player (not travelling around the rim).
34. A third of today's ring, and the same size on every sculpture.
35. Not drawn over everything: it's drawn on the sculpture like anything else.
36. The hit area matches the small ring.
37. No marker off screen.
38. A small stubby pile of objects, never a pencil-thin line.
39. Yes, layers too: a glob of objects with a slight T (or other) tendency.
40. Yes, and more: a 40° tilt (plus the offset and the 15% overlap).

### Round 1 build results (2026-12-04)

Built as approved, with these details:
- **No `shape_packing`:** the existing `shape_spacing` already sets the room each object takes; it now
  applies across the lanes too, and its default went from 1.0 to 0.85 (the 15% overlap).
- **The ring** faces the camera in `SculptureTarget.face_camera` (called every frame and on each
  placement); a pop swells it through its own factor, since its scale is its width. `target_gap` is
  now in metres (1 m). The hit sphere's radius is the ring's (0.5 of its width).
- **Lanes:** `ShapeLayout.get_grid` picks the grid from the stroke holding the most objects; the
  middle lanes fill first; odd lanes shift half an average length along the stroke (brick stagger).
- **Checked by eye** (scratch images, not committed): all five shapes at 10, 15 and 20 objects at
  boldness 0.4, 0.55 and 0.7 (little difference between them; 0.7 kept as approved). T, L, V and U
  still lean toward their shapes; **the + reads weakest**, as a vertical stack with a short cross
  bar. In world 1, a heap of 16 large objects with its small ring facing the camera, then the 5
  steps into a lumpy U.
- **Tests:** `test_shape_layout.gd` gains 4 (bold lanes end to end, lanes and layers growing with
  the objects, every stroke filled across and front to back, offsets) and checks bold layouts for
  piling; `test_sculpture_shapes.gd`'s first test now checks the ring in front of the sculpture
  toward the camera, at its own size, facing the camera, while it spins, drifts and grows.

## Playtest round 2 (2026-12-04)

Mitch's F5 feedback:
1. The ring shouldn't always sit on the sculpture's middle: it should be placed at random in the
   sculpture's area, e.g. in a circle around the sculpture's centre that grows with the sculpture.
2. No more "5 hits and it's done, then every new object goes into the shape by itself". Once a
   sculpture holds 5 objects there should always be a yellow ring. A launch that misses the ring
   fuses normally (and stays where it fused); one that hits it moves the objects closer to the shape.

### Changes (answers 41–44 below)

**1. A ring anywhere over the sculpture**
- Each new ring picks a random point in a disc (spread evenly over it), kept for that ring's life.
- The disc faces the camera, centred on the sculpture's centre, with a radius of `target_spread`
  (0.7) times how far the sculpture's objects reach sideways from its centre as the player sees it,
  so it grows and shrinks with the sculpture and the ring stays over the sculpture.
- The point is kept relative to the view (say up and left of the centre as the player sees it), not
  to the sculpture's spin, so the ring is always on the near side and visible. It sits just in front
  of the objects there (in front of the nearest object overall, as now, so it's never hidden inside
  the sculpture).

**2. Always a ring, each hit a step**
- A sculpture with a shape never stops getting rings: after each hit, the next ring comes after the
  pause, for as long as it holds 5 or more parts (below that, no ring, the hits kept, as now).
- A finished shape is **no longer re-laid out by itself** when objects join, combine, are eaten or
  shed: objects that fuse on without hitting a ring stay where they fused, until the next hit.
- **Each hit moves every object a fifth of the remaining way** to its place (`step_share`, 0.2),
  the same every time. The shape gets closer with each hit and is never exactly reached: after 5
  hits the objects are about two thirds of the way (1 − 0.8⁵ ≈ 67%), after 10 about 89%. The object
  that hits the ring still goes all the way to its place.
- **No finished moment:** `hits_to_complete`, `SculptureMass.shape_done`, the
  `sculpture_shape_done` signal and `SculptureFx`'s finished blink (`shape_done_blinks`,
  `shape_done_blink_time`) go. `shape_hits` still counts hits (the debug label and the hit signal
  show it). Each hit still flashes yellow.
- Unchanged: the first hit picks the shape; the object that hits a ring joins at once and goes all
  the way to its place; growth break-off stays off in a sculpture with a shape; F10 hits the nearest
  ring.

### Files
- `scenes/sculpture/sculpture_shaper.gd`: the ring's disc point (`target_spread`), rings forever,
  no automatic re-layout (drops `_done_states`, `_lay_out_again_if_changed`), `step_share` in place
  of `hits_to_complete`.
- `scenes/sculpture/sculpture_mass.gd`: drops `shape_done` (debug label shows the hits).
- `scenes/sculpture/sculpture_fx.gd`, `scripts/autoload/event_bus.gd`: drop the finished blink and
  `sculpture_shape_done`.
- `scenes/sculpture/sculpture_target.gd`: keeps its disc point.
- Tests: `test_sculpture_shapes.gd` (the ring within the disc, still in front; rings keep coming
  after 5 hits; a missed launch fuses and stays put, and nothing glides until the next hit; each
  hit moves every object a fifth of the remaining way) and the CLAUDE.md,
  ONBOARDING and design doc §4.11 text.

### Answered (2026-12-04)
41. (b), at a fifth: every hit moves everything a fifth of the remaining way.
42. No finished moment, so no finished blink.
43. Yes: no ring below 5 parts; the sculpture has to be big enough before it shapes itself.
44. The ring's point is kept relative to the view.

### Round 2 build results (2026-12-04)

Built as approved, with these details:
- **The disc's radius** is `target_spread` times the sculpture's silhouette radius as the camera sees
  it: the farthest any object's middle lies sideways from the centre, plus half its longest edge.
  The ring's spot is a point in a unit disc (`SculptureTarget.spot`, x right, y up on screen, with
  world up as screen up, since the view never pitches or rolls), spread evenly and kept for that
  ring's life.
- **Removed:** `hits_to_complete`, `SculptureMass.shape_done`, `EventBus.sculpture_shape_done`,
  `SculptureFx.shape_done_blinks` / `shape_done_blink_time`, and the shaper's automatic re-layout
  of finished shapes. The debug label shows the shape and its hits.
- **Tests:** `test_sculpture_shapes.gd`: the step test runs 6 hits at `step_share` each and checks the
  targets keep coming; *a missed ring fuses where it lands* (after 5 hits an object fusing on stays
  put, and the next hit moves it `step_share` of the way in); new *each ring sits at its own spot
  over the sculpture* (6 rings, each within the disc at its own spot, in front, facing the camera;
  not all in the middle); the ring checks allow for the one physics step between placing and
  checking.
- **Not done here:** the F5 check by you.

## Playtest round 3 (2026-12-04): a smaller, swaying ring

Mitch: make the ring slightly smaller and have it sway like a boat on water. A small change he
spelled out, built directly:
- `target_size` 6 m → **5 m** (the hit sphere shrinks with it).
- **Sway:** the ring (not its hit sphere) rocks gently around facing the camera: a tilt side to side
  (about the vertical: a circle rolled around the view axis looks the same, so a roll wouldn't show)
  and a smaller pitch toward and away, on slightly different periods so it never repeats exactly,
  plus a bob up and down twice per rock and a little drift side to side with the tilt. Each ring
  starts at a random phase, so rings on different sculptures don't move in step. Tunables on
  `SculptureShaper`: `target_sway_degrees` (20°, the tilt; the pitch is 60% of it; 10° barely showed
  on a flat ring), `target_sway_period` (3.5 s; the pitch's period is 1.3× it) and
  `target_bob_height` (0.25 m; the drift is half of it).
- Test: the ring's tilt changes over time, never past the sway angle, while the target still faces
  the camera.

## Playtest round 4 (2026-12-04): built, waiting for an F5 check

Mitch's feedback:
1. When a hit makes the sculpture a cloud, the object that hit the ring has no chance to glide to
   its spot: the cloud forms at once and freezes everything where it is.
2. As globs, some shapes are hard to recognise (a U was tough). Keep only the most distinct ones. L,
   l, T and X are definitely good; maybe 3D shapes too (a pyramid, a diamond, a cube).

### Changes (answers 45–49 below)

**1. The glide finishes before the cloud forms.** While a sculpture's objects glide, it doesn't turn
into a cloud: `SculptureMass` gets a `cloud_held` flag that `refresh()` respects; the shaper holds the
cloud for the length of each glide and lets go when it ends, and the refresh at the end of the glide
makes the cloud (with the usual burst and puff). So on the hit that makes the cloud, the hitting
object reaches its spot and the rest finish their step before the cloud forms. Anything else that
reaches the cloud count during a glide (a miss that fuses on, a merge) waits for the glide too. A
sculpture reaching the cloud count with no glide under way turns into a cloud at once, keeping its
objects where they are (as now). F9's `force_cloud` is unchanged.

**2. Steps of a quarter.** `step_share` 0.2 → **0.25**: the hitting object all the way, the rest a
quarter of the remaining way (about 76% of the way after 5 hits, 94% after 10).

**3. Seven shapes, equally likely.** The flat ones: **l** (one straight bar), **L**, **T**, **X**
(the old + turned 45°). V, U and + go. The 3D ones: a **jack** (three bars crossing at right angles),
a **pyramid** (a square base and four edges up to a point) and a **diamond** (two pyramids base to
base, without the middle square). Files: `bar.tres` (l; Windows can't hold `l.tres` and `L.tres`
side by side), `l.tres`, `t.tres`, `x.tres`, `jack.tres`, `pyramid.tres`, `diamond.tres`.
- **3D strokes:** a shape's strokes become 3D points (`PackedVector3Array`; the flat shapes keep
  z = 0). For a 3D stroke the lanes' "across" and "front to back" are worked out from its direction;
  for flat strokes they stay as now (across in the plane, front to back along Z).
- **Outlines:** the pyramid and diamond are edges, each a thin line of objects (a filled pyramid
  would read as a heap, as discussed). Edges meet at corners where several strokes end, so for them
  every stroke's objects are centred on the edge's middle, with edges a little longer than their
  objects so corners don't pile up (`SculptureShape.outline`, `corner_room` 1.25).
- **Boldness per shape:** `SculptureShape.boldness_scale` (1 by default) times the shaper's
  `stroke_boldness`: **0.4 for l**, so it stays a bar rather than a brick (one bar at 0.7 would be
  barely longer than wide), and **0 for the pyramid and diamond** (thin edges).
- Before handing over I'll draw every shape at 10, 15 and 20 objects from a few angles, and say
  which read well. If the pyramid or diamond don't, I'll tell you rather than tune them forever.

### Answered (2026-12-04)
45. The usual step: the hitting object all the way, the rest a quarter (was a fifth).
46. A shaped sculpture tipped into a cloud without a hit keeps its shape as it is: no extra glide.
47. Yes: l, L, T, X; V, U and + go.
48. The jack, a pyramid and a diamond.
49. Each shape equally likely.

### Files
- `scenes/sculpture/sculpture_mass.gd` (`cloud_held`), `sculpture_shaper.gd` (holds the cloud
  during glides; `step_share` 0.25; shape list), `shape_layout.gd` (3D strokes, outlines,
  boldness per shape), `scripts/sculpture/sculpture_shape.gd` (3D strokes, `outline`,
  `boldness_scale`), `data/sculpture_shapes/` (seven files; `v.tres`, `u.tres`, `plus.tres` go).
- Tests: `test_shape_layout.gd` (the seven shapes load; the layout tests run on 3D shapes too;
  the plane check only for flat shapes; outlines centred per edge), `test_sculpture_shapes.gd` (a hit
  that makes a cloud: the hitting object reaches its place before the cloud forms).
- Docs: CLAUDE.md, ONBOARDING, design doc §4.11.

### Round 4 build results (2026-12-04)

Built as approved, with these details:
- **Cloud hold:** `hit_target` holds the cloud before the hitting object joins (joining is what
  reaches the count), `_step` keeps it held, and the glide's end lets go and refreshes. A hit with no
  glide (a sculpture that just became empty, say) lets go at once.
- **The diamond** is 2.6 tall and 2.4 wide with `corner_room` 1.5: at first (2.8 by 2,
  `corner_room` 1.25) the objects at its top and bottom points crowded onto each other.
- **Files:** `v.tres`, `u.tres` and `plus.tres` are gone; the new files have no uid in their
  header yet (the editor adds one on its next save).
- **Checked by eye** (scratch image of every shape at 10, 15 and 20 objects, front, side and
  oblique; not committed): **L** and the **jack** read best, from every angle; **T** reads from the
  front; **l** reads as a thick bar (about 2.5 times as long as wide at 10 objects); **X** reads as
  a lumpy diagonal more than an X; the **pyramid** and **diamond** read only at 15–20 objects, as
  hollow outlines (a ring of objects for the diamond), and are a jumble at 10.
- **Tests:** `test_shape_layout.gd`: the seven shapes load and no others; the layout tests run on
  the 3D shapes too (the plane check only on flat ones); new *an outline centres each edge and
  leaves its corners clear*; the outlines stay thin at any boldness. `test_sculpture_shapes.gd`: new
  *a hit that makes a cloud lets the step finish first*.

## Playtest round 5 (2026-12-04): clearer shapes, built, waiting for an F5 check

Mitch: the shapes are still hard to tell apart. Of the causes listed:
1. Tumbling: leave it; sculptures spin a lot, so the players see the shape from many sides.
2. Objects only part of the way there: move them further per hit.
3. Messiness: cut it (tilt about 20° or less); the overlap may be enough to sell the glob.
4. Very different object sizes swamping an arm: ideas wanted.

### Proposed changes (pending the questions below)
- **Bigger steps:** `step_share` 0.25 → **0.4** (about 78% of the way after 3 hits, 92% after 5).
- **Less mess:** `shape_tilt` 40° → **15°**; `shape_jitter` 0.2 → **0** (no random offset); the
  overlap (`shape_spacing` 0.85) and the brick stagger stay.
- **Oversized objects form the core:** an object much longer than the sculpture's usual one (over
  `core_size` (2×) the median longest edge, e.g. a big combined object) doesn't take a spot on an
  arm: it sits at the shape's middle (or where its strokes meet), and the arms are laid out from the
  rest, matched nearest-first as now (the shuffling stays). The arms then keep even proportions, and
  a big object reads as the shape's heart rather than one oversized arm. Several oversized objects
  share the middle, the biggest first, nudged apart.

- **Thinner arms (to try; may be reverted):** `stroke_boldness` 0.7 → **0.45**. To go back, set
  it to 0.7 on the `SculptureShaper` node.
- Old values, for reverting any of these: `step_share` 0.25, `shape_tilt` 40°, `shape_jitter` 0.2,
  `stroke_boldness` 0.7; `core_size` 0 turns the core off.
- **Where the core goes:** the point most strokes meet at (the T's and X's crossing, the L's corner,
  the jack's middle), or the middle of an outline or a single bar (`SculptureShape.get_core_point`).
  Several oversized objects stack front to back there, biggest first.
- Tests: the core (oversized objects at the shape's joint, the arms laid from the rest, several
  stacked apart, none with `core_size` 0).

### Answered (2026-12-04)
50. Try thinner arms (0.45), maybe to be reverted.
51. Yes: oversized objects (over 2× the usual length) form the core.
52. Yes: 0.4 per hit and 15° tilt.

### Round 5 build results (2026-12-04)
- Built as approved: `step_share` 0.4, `shape_tilt` 15°, `shape_jitter` 0, `stroke_boldness`
  0.45, `core_size` 2 (`ShapeLayout.get_core_items`, `SculptureShape.get_core_point`; core objects
  have stroke -1 in the layout, and their longest edge lies along the first stroke).
- **Checked by eye** (scratch image, every shape at 10, 15 and 20 objects with one object three
  times the usual size, front, side and oblique): the arms are much straighter; L, T, X and the
  jack read better than in round 4. The oversized object sits at the crossing, but one that big still
  covers the middle of a 10-object shape.
- **Test:** `test_shape_layout.gd` gains *oversized objects form the core* (none with `core_size`
  0; the arms laid out as without them; the biggest at the core, on both of the T's lines; the next
  stacked front to back beside it).

## Playtest round 6 (2026-12-04): misses hide the target, built, waiting for an F5 check

Mitch: if you miss a sculpture's targets in a row, its target disappears for 1 hit; miss 5 in a row
and it disappears for 3 hits; miss more than 10 and that sculpture gets no more targets.

### Proposed (pending the questions below)
- Each sculpture keeps a **miss streak** (`SculptureMass.target_misses`). A **miss** is a launched
  object (launched within `target_hit_window`, so a fresh launch, not a broken-off object) that joins
  the sculpture while it has a target, without going through the ring. A target hit resets the
  streak to 0.
- When the streak reaches a step, the target pops (a grey pop, so it reads as a penalty, not a hit)
  and stays away for the next few objects that join the sculpture:
  - `miss_steps` (a list, tunable): 2 misses → away for 1 join; 5 → away for 3 joins; 11 (more than
    10) → no more targets on that sculpture, for good.
  - Joins while the target is away don't count as misses (there's nothing to miss), so the streak
    carries on once it's back: misses 3 and 4 after the first pause, then 5 hides it for 3 joins, then
    misses 6 to 10, then the 11th ends it.
- The streak and the ban belong to the sculpture: a merge keeps the surviving sculpture's; a
  sculpture that drops below 5 parts and comes back keeps them.
- Tests: misses counted only for fresh launches joining without the ring; each step hides the target
  for its joins; a hit resets the streak; the 11th miss ends targets on that sculpture.

### Questions (numbering continues)
53. **What counts as a miss:** a fresh launched object that **joins the sculpture** without going
    through the ring (my proposal)? An object that flies past the sculpture and joins nothing can't be
    told apart from one aimed somewhere else, so it wouldn't count. Or do you want near misses (an
    object passing within some distance of the sculpture) to count too?
54. **The first step:** "miss in a row → gone for 1 hit": how many misses in a row? I've put 2. (1
    would hide the target after every single miss.)
55. **"Gone for N hits":** with no target there's nothing to hit, so I've read it as "for the next N
    objects that join the sculpture". Or should it be time instead (say 10 s, 30 s)?
56. **Feedback:** a grey pop when a miss streak hides the target, so the players see why it went?
    Anything when the sculpture's targets end for good?
57. **Does a hit reset the streak to 0,** or only lower it?

### Answered (2026-12-04)
53. Yes: a fresh launch that joins the sculpture without going through the ring.
54. 2 misses in a row hide the target for 1 join.
55. Yes: for the next N objects that join.
56. Try the grey pop (may not keep it). Not answered for targets ending for good: built with the same
    grey pop.
57. A hit resets the count to 0.

### Round 6 build results (2026-12-04)
- `EventBus.object_joined(mass, body)`, fired by `MassManager._join_mass` after any loose object
  joins (fused or combined); the shaper ignores the join a target hit makes. Any object joining counts
  down a hidden target, launched or not.
- `SculptureShaper.miss_steps` (`[(2, 1), (5, 3), (11, -1)]`: misses, joins hidden; under 0 is for
  good), `target_miss_color` (grey); `SculptureMass.target_misses`, `target_hidden_joins`,
  `targets_ended`; `SculptureTarget.pop` takes an optional colour.
- Tests: *only fresh launches joining without the ring are misses* (and a hit resets the count) and
  *miss streaks hide the target, then end it*. The second first failed at random: its misses combined
  with a matching object and the growth knocked objects off, so the sculpture fell below 5 parts; the
  test now gives the sculpture a shape first (no growth break-off) and passed three runs in a row.

## Playtest round 7 (2026-12-05): a steady ring, built, waiting for an F5 check

Mitch: while a sculpture spins, the ring jitters distractingly, because its spot is worked out again
every frame. It should sit on the sculpture in a way that ignores the sculpture's rotation.

**Why it jitters:** each frame the ring's distance in front of the sculpture is the reach of its
nearest object toward the camera, and its disc's radius is the objects' reach sideways as seen from
the camera. Both change as the sculpture turns, and they jump whenever a different object becomes
the one sticking out furthest. So the ring hops in and out and side to side with the spin.

**Proposed:** measure the sculpture by something its rotation doesn't change: its **radius**, the
furthest any object reaches from its centre in any direction (each object's middle distance plus half
its longest edge). The ring sits at the centre, plus `radius + target_gap` toward the camera, plus its
spot in a disc of `target_spread × radius`. Turning the sculpture doesn't change the radius, so the ring
follows only the sculpture's position (and, slowly, the camera's). The radius changes only when objects
join, leave or glide; the ring eases to a new radius over about half a second (`target_ease_time`)
instead of jumping.

**Trade-off:** a long, thin sculpture's radius is its longest reach, so the ring floats a bit further
in front of it than now when it's seen side-on, and the disc can reach past its thin sides (the ring
over empty space next to it, though still in front of it). `target_spread` (0.7) can come down if that
happens.

Files: `scenes/sculpture/sculpture_shaper.gd` (`_place_target`, `target_ease_time`), the ring test in
`tests/scene/test_sculpture_shapes.gd` (the ring keeps the same distance from the sculpture's centre
while it spins: the check that matters for jitter).

### Round 7 build results (2026-12-05)
- Built as approved: `SculptureShaper.get_radius`, `target_ease_time` (0.5 s; the ring covers about
  95% of a radius change in that time), `SculptureTarget.radius` (the eased radius).
- Test: the first ring test now checks the ring keeps the same distance from the sculpture's centre
  (within 0.2 m) over 60 frames of fast spinning, and settles at a grown sculpture's radius; the ring
  checks place it by the eased radius.

## Playtest round 8 (2026-12-05): shapes that grow, built

Mitch: shapes don't seem to grow as objects are added. They did, barely: the arms grew wider and
deeper as well as longer, so from 10 to 20 objects a T's arms stayed about 2 objects long. Options
compared (capping depth, capping width and depth, slowing depth); Mitch chose **depth grows, but
slowly**, and only for flat shapes.
- `layer_share` 0.75 → **0.4**: about one layer per two or three lanes, so a growing flat shape mostly
  grows wider and longer. 3D shapes keep square arms (layers as many as lanes); the pyramid and
  diamond are thin outlines anyway.
- Test: a 3D shape keeps square arms whatever the layer share.
