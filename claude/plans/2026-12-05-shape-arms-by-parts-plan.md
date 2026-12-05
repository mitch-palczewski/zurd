# Big objects take a place in an arm, and arms are shared out by length

Branch `mitch/iteration-01`. Amends the core and the sharing-out of
[2026-12-03-sculpture-shape-targets-plan.md](2026-12-03-sculpture-shape-targets-plan.md)
(Sculpture-Mass Design Doc §4.11).

Status: approved 2026-12-05 (answers: 1 length, 2 spread first, 3 off with a note, 4 keep, 5a as a
trial: the user isn't sure about it, so judge it in a playtest). Built 2026-12-05, not yet committed.

## Found while building

- **The jack has 5 strokes** (one full bar and four rays), so the length-sharing tests use a
  three-ray shape made in the test.
- **Outlines:** a big object in an edge's line still ran into the edges meeting at a corner (the
  pyramid's apex), being longer and thicker than the edge was laid out. Now it lies in the middle of
  its edge's line, and the outline grows if it must (`_fit_big_in_edges`) so the big object is one
  thickness (`BIG_CORNER_ROOM`) clear of each corner. The other edges keep their objects centred,
  with more room at the corners.
- **Choosing strokes by direction:** big objects choose the stroke they lie most toward, out from
  the sculpture's middle (to the stroke's tip, or an outline edge's middle), not the nearest one,
  because an outline grown to fit a big object would otherwise choose differently on the next
  layout.

## The problem

A sculpture with a big combined object (the same object combined over and over) swallows the other
objects as targets are hit:

- **The big object becomes the core.** It's over `core_size` (2) times the median length, so
  `ShapeLayout.lay_out` puts it where the strokes meet.
- **The arms ignore it.** They're laid out from the other objects alone, scaled to their total
  length, and start at the core point with only half a bar's width clear.
- **So a big core covers most arm spots.** Each hit glides the objects 40% of the way to their
  spots, and they sink into it. A sculpture's pieces don't collide with each other, so nothing
  stops them.

## Goal

- **No core.** A big object takes an ordinary place in an arm, laid end to end with the objects
  there. Shapes may skew; they should stay distinct.
- **Arms are shared out by length, not by count** (answer 1). Each object counts for the room it
  takes along its arm: its longest edge (times `shape_spacing`). A big object fills more of its arm,
  so its arm takes fewer other objects until the other arms are as long, then the objects are
  shared out evenly again.

## How it will behave

- **Big objects** are the ones longer than `BIG_SHARE` (1.5) times the median length: a combined
  object, or a catalog model much bigger than the rest.
- Take a jack (3 strokes of the same length), a 4-part object (by volume about 1.6 singles long) and
  singles:
  - 2 singles: one on each other stroke. The big object's stroke gets none (1.6 vs 1 each).
  - 4 singles: 2 on each other stroke (2 vs 1.6 each); the big object's stroke still gets none.
  - 6 singles: each stroke ends up about 2.5 long, so the big object's stroke takes 1, the others
    3 and 2 (whole objects, leftovers by the largest share, as now).
- **"Evenly" still follows stroke length** (answer 4): the L's long arm takes more than its short
  one, as now. Each stroke's room is its length's share of the total length of all objects, but
  never less than the big objects already on it.
- **Several big objects** go on different strokes first (answer 2), biggest first, each to the
  nearest stroke that has no big object yet; once every stroke has one, to the nearest stroke with
  the least big-object length on it.
- **An outline** (pyramid, diamond) treats each edge as a stroke, the same way.
- **One stroke** (`l`): nothing changes, everything is on it.
- **Stays still between layouts:** a big object keeps to the stroke nearest it, so it doesn't jump
  across the sculpture from one hit to the next, and the rest are matched nearest-first as now.

## Amendment: big objects in bold arms (answer 5a, a trial)

Found while working out the code: in a **bold** arm (several lanes side by side and front to back,
spaced by the average object's thickness), a big object laid in one lane still swallows the objects
in the lanes beside it, since it's several times thicker than the lanes are apart.

Proposed (5a): **in a shape that isn't an outline, a big object sits at the tip of its arm**,
centred across the bar, just past the ends of all the arm's lanes. Nothing lies beside it, so
nothing sinks into it, and the shape reads as arms ending in a big object.
- The tip is the stroke's outer end. For a stroke centred on its middle (the T's bar, the X's two
  strokes, the l), the end nearest the big object, so it stays put between hits.
- Several big objects on one stroke (only once every stroke has one) line up end to end from the
  tip outward.
- **Outlines** (pyramid, diamond) are always thin (one lane), so a big object stays in its edge's
  line, end to end with the others, as first planned.
- Tests: no object's middle is inside a big object's box, for thin and bold layouts of every shape;
  the big object is past every other object of its stroke, centred across it.

## Changes

1. **`scenes/sculpture/shape_layout.gd`:**
   - Sharing out: big items are given strokes first, as above. Then the room left on each stroke
     comes from a "water fill": find the level (metres of objects per metre of stroke) at which
     every stroke holds `max(its big items' length, level × its length)` and the total is every
     object's length. Each stroke's room left, divided by the other objects' average length, gives
     its count, rounded to whole objects by the largest remainder, as `share` does now.
   - Spots are made from those counts. Big items are matched to the nearest spot on their own stroke,
     then the rest nearest-first to what's left.
   - The lanes (`get_grid`) count objects, as now.
   - The core code stays, unused while `core_size` is 0 (answer 3).
2. **`scenes/sculpture/sculpture_shaper.gd`:** `core_size` default 2 → **0**, with a comment that the
   core is off for now (big objects swallowed the arms) and why it's kept.
3. **`tests/unit/test_shape_layout.gd`:**
   - New: *a big object's length counts on its stroke* (the jack cases above).
   - New: *several big objects go on different strokes*.
   - New: *a big object stays on the stroke nearest it* (lay out twice, from the first layout's
     places).
   - New: *with no core, no object's place is inside a big object* (a 20-part-sized object and 10
     singles on a T: no single's middle is within the big object's box).
   - Kept: *oversized objects form the core* (it passes `core_size` itself, so the core still works
     when asked for), and the rest.
4. **Docs:** `CLAUDE.md` (Targets and shapes: objects shared out by length, the core off by default,
   noted in Known gaps as off for now) and a dated note in Sculpture-Mass Design Doc §4.11.

## Risks

- **A big object at the end of a joined stroke** (the T's stem) is laid from the joint like any
  object, so it may reach past the stroke's end. That's the skew accepted above.
- **A huge object and few others:** its arm is far longer than the rest until enough objects join.
  The shape reads once the other arms catch up.

## Verification

- Unit tests above; full suite `RESULT: PASS`.
- In the game: combine one object 4+ times into a big one, fuse a few other objects onto it, hit its
  targets (F10 helps). The small objects line up in the other arms and no longer sink into the big
  one.

## Questions (answered 2026-12-05)

1. **Parts or length?** **Answer: length.**
2. **Several big objects:** spread over different strokes first? **Answer: yes.**
3. **The core:** keep the code with `core_size` 0? **Answer: switch it off for now and note it.**
4. **Stroke lengths:** keep sharing out by each stroke's length? **Answer: yes, keep the current.**
5. **Big objects in bold arms** (the amendment above):
   - a. At the tip of its arm, centred across the bar, past all the lanes (proposed).
   - b. In its lane wherever it's matched, with the lanes beside it stepping around it along the
     arm (keeps it anywhere along the arm; more code, more to go wrong).
   - c. In its lane, accepting that neighbouring lanes' objects are partly inside it.

   **Answer: a, as a trial ("not confident").**
