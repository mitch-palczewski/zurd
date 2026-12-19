# Objectives Design Doc

Zurd game · Godot 4.7 (GDScript) · **Designed and built 2026-12-17** (plan
`claude/plans/archive/2026-12-17-objective-cards-plan.md`; CLAUDE.md's *Objective cards* says how
the code does it). Started 2026-11-12 as a placeholder (§11 says where each of its questions is
answered). Worked out in a review with Mitch, 2026-12-13 to 2026-12-17; every question from it
is answered (§10).

## 1. Purpose

Objectives give the players a choice of goals during a round, and give them control over when
a sculpture becomes a cloud. Three cards are up at a time, one easy, one medium and one hard,
shown in the cockpit like a weather forecast. A sculpture that meets a card becomes a cloud,
and the card pays points.

## 2. Where It Stands Before (2026-12-17)

- **Clouds form by size.** A sculpture becomes a cloud when it holds
  `MassManager.cloud_threshold_count` parts. `RoundKeeper` sets that number from Progression
  (5, 10, 15, 25, 40, then +20 per cloud). The players don't choose when a sculpture becomes a
  cloud, or what goes into it.
- **Cloud targets** (the *Cloud targets* checkbox: a cyan ring with turning triangles) make a
  sculpture a cloud at any size when a launch flies through them. Mitch tried them and doesn't
  like them (2026-12-13).
- **Shape targets** (the *Sculpture targets* checkbox: yellow rings) appear on every sculpture
  of 5 parts or more and pull it toward a random shape (Sculpture-Mass Design Doc §4.11).
- **The round's goal** is to make as many clouds as possible. The fashion show then shows each
  cloud's stats.

## 3. The Forecast Board

**Decided:**

- **Three cards at a time:** one easy, one medium, one hard. Each looks like a standard TV
  weather-forecast card (no real channel's branding; it was a vaporwave card until the first
  screenshots, 2026-12-17): a weather icon and name (FAIR, HAIL, FRONT,
  THUNDERHEAD, GUST, or the group's name), the recipe, and at the bottom how close the closest
  sculpture is, as a percentage ("60%", like "60% chance of rain"). No tier text (2026-12-17).
  The build plan holds the details (`claude/plans/2026-12-17-objective-cards-plan.md`).
- **Always on**, in every world, with or without a round. It isn't a menu choice.
- **On the console's left wing** (the wing turned toward the camera, opposite the pedestal's
  shelf), to the left of the three gauges (stamina, round, Threat): side by side, square to the
  screen, from past the bottom of the view up to a level top. They stay level when the cockpit
  leans into a turn (2026-12-17, after the first try hid them in turns).
- **The players choose by what they build.** There's no picking a card. Whatever card a
  sculpture meets first is the one that pays.
- **When any card is met, every card is reset** at once: each tier gets a new card, never like
  the one it replaces (the same kind and models, group or shape). *Changed 2026-12-19 (plan
  `claude/plans/2026-12-19-reset-cards-on-met-plan.md`); only the met card was replaced before.*
  A sculpture built toward another card loses that goal, which sharpens the race between cards.
- **No skipping, rerolling or timing out** for now (Mitch may reconsider).
- **Ring cards show a small diagram** of an object flying through a target, so players know
  what to do.
- **Cards that name a model show a flat picture of it**, not a turning 3D copy.

First sketch (built bigger and taller, a placeholder like the rest of the cockpit):

```
 ┌── EASY ───────┐┌── MEDIUM ─────┐┌── HARD ───────┐
 │   ☀           ││   ⛅           ││   ⛈           │
 │ 15 ITEMS      ││ 12 × [lion]   ││ [lion] 4      │
 │               ││               ││ [tree] 6 [□] 2│
 └───────────────┘└───────────────┘└───────────────┘
```

## 4. Cards Make Clouds

**Decided:**

- **A sculpture becomes a cloud the moment it meets any card**, and that card pays.
  Sculptures **no longer become clouds by size** (`MassManager.clouds_by_size` stays off).
- **The easy card keeps the game moving.** Any sculpture that reaches the easy count meets it,
  so every sculpture still becomes a cloud in time.
- **Medium and hard cards ask for 80% of the easy count** (rounded down), so a sculpture meets
  them before it reaches the easy card, and the game never has to guess which card the players
  meant. They shrink to fit when the easy count is small and keep growing with it.
- **A sculpture that meets two or more cards at once pays all of them.**
- **Every card counts items.** An item is a part, as cloud sizes count today: a combined object
  counts as every object it was made from (4 lions combined into one big lion are 4 items).
  No sizes in metres for now.
- **Loose objects count**, not only the players' launches. Examples: an object a sculpture let
  go of that later sticks again, or one that drifts in.
- **A combined object is a sculpture**, even loose. Matching objects combine whenever they
  touch, so firing one model at itself often makes one loose combined object that never sticks
  to anything else. It counts for every card like any sculpture of the same items, and when it
  meets one the game wraps it in a sculpture, which becomes a cloud. A single loose object
  that was never combined isn't a sculpture.

**Follows from that:** a sculpture being built toward a medium or hard card can be pushed past
80% of the easy count by stray objects, and then reach the easy count and become an easy cloud
first. That race is where the tension comes from.

## 5. The Cards

### 5.1 Easy: a Count

**Decided:** "A cloud of N items." N follows Progression's cloud size (5, 10, 15, 25, 40, 60,
…). Nothing else is asked, so the easy card is today's game.

### 5.2 Medium: One Model, Grown

**Decided:** a sculpture made from **one exact model only**, named on the card, grown by the
players firing that same object into it again and again: "12 × Leone_01." It asks for 80% of
the easy count, so 4 at the first cloud and 80 when the easy count is 100. Every item is that
model.

- Players get the object by choosing it on the launch pedestal (J/L, or LB/RB) and firing
  repeatedly. A launch keeps the choice, so steady firing doesn't fall back to Random.
- Matching objects combine whenever they touch, loose or in a sculpture. A stream of one model
  often makes **one loose combined object**, which counts as a sculpture (§4).
- One stray object of another model spoils the card until it comes off. Zurd bites and
  detaching take the newest objects first, so a stray stuck early may stay for good.

### 5.3 Hard: a Set of Objects

**Decided:** these kinds can appear:

- **Named objects, each grown:** "a Leone_01 of 4, a Tree_Stock_01 of 8, a GEO_Stock cube of
  2." Each named object is one exact model, combined to at least that many items (a lion grown
  from 4 launched lions). The sculpture may hold other objects as well.
- **One big object among many small ones:** "one object of 8 items, plus 6 single objects."
  Any models, big and small; the small objects must not be combined.
- **A group:** "a forest", a sculpture made only of one catalog group's objects. Every group
  but Unsorted can be asked for. The groups (sorted 2026-12-17, the 15 Unsorted models by
  Claude from rendered pictures, at Mitch's request): Architecture 15 models, Figures 13,
  Animals 8, Geometry 7, Crests 4 (new: the coats of arms Fribourg, Rochefort, Stammheim and
  Zuzgen), Nature 2 (a bush and a tree), Unsorted 1 (Misc_05, a pile of unrelated things).

**Fitting under the easy card:** each card totals at most 80% of the easy count.

- **Early, a recipe shrinks:** every count is cut by the same share, at least 1 each. "A lion
  of 4, a tree of 8, a cube of 2" (14 items) at the first cloud (80% of 5 is 4) becomes a lion
  of 1, a tree of 2, a cube of 1.
- **Late, a recipe grows by asking for bigger objects**, not more of them: at most 3 named
  objects, their counts scaled up to 80% of the easy count (at easy 100: a lion of 23, a tree
  of 46, a cube of 11), so a card stays easy to read.

### 5.4 Hard: Rings

**Decided:**

- "3 ring hits on an L." The card names the shape. On the 3rd hit (N = 3 to start) the
  sculpture becomes a cloud. A shape is never exactly reached (each hit moves the objects 40%
  of the remaining way), so hits are what count.
- **Rings appear only while a ring card is up**, on **every** sculpture of 2 objects or more
  stuck together (the 5-part minimum goes, so a ring card works from the first cloud; a lone
  loose object, even a combined one, gets no ring). The *Sculpture targets* checkbox goes.
- **Each hit glides the sculpture toward the shape the card names now.** Nothing moves when a
  card changes; a sculpture shaped under an earlier ring card turns toward the new shape on its
  next hit.
- **Hits are kept:** a sculpture's hits so far count toward any ring card, so one with 2 hits
  needs 1 more under the next ring card.
- **Misses still hide the rings**, with today's rules for the first build. Since rings now come
  only with a ring card, the rules may be made more forgiving in playtests.

Each hit adds an item. At the first cloud (easy 5) a sculpture of 2 objects reaches 5 items on
its 3rd hit, meeting the easy card at the same moment, so both pay (§4).

## 6. Points

**Placeholder (2026-12-17), not settled:** easy 1, medium 2, hard 3. The round is scored in
points instead of clouds. The round gauge and the fashion show show points next to clouds.

## 7. Removed

**Decided:** cloud targets (the cyan ring, `cloud_target.tscn`, `cloud_target.gd`) and the
*Cloud targets* checkbox are removed, along with the *Sculpture targets* checkbox
(`Difficulty.get_cloud_targets` / `get_shape_targets` and their saved settings).

## 8. How It Fits the Rest of the Game

- **The Zurds ramp per cloud, as now, and cards don't affect them.** Progression steps them up
  with every cloud, whichever card made it. Card counts follow Progression's cloud size.
- **Forming the cloud:** a met card uses the path cloud targets used
  (`SculptureMass.cloud_wanted`). A shape step that's still gliding finishes first.
- **The cloud chase and the calm after a cloud** are unchanged.
- **Zurd bites and detaching undo progress.** A bite takes one item, the last added first, so a
  grown lion shrinks back a step. A sculpture left unchanged for 30 s lets go of its newest
  object every 20 s.
- **The round gauge** showed the next cloud size. The easy card shows the same number, so the
  gauge dropped it: it shows the clock, clouds and points.
- **The fashion show:** each cloud's card says which card or cards it met and the points.

## 9. Not Decided Yet, and Later

- The board's final look (built as a placeholder); sounds and the celebration when a card is met (today a new cloud
  already gets the white burst and the world pulse).
- **Later, not in scope:** a met card could unlock an ability for a while (Mitch, 2026-12-17).

## 10. Open Questions

None. Every question from the 2026-12-13 to 2026-12-17 review (q1–q49) is answered and built
into the sections above; the build plan's (q50–q61) too.

## 11. The Placeholder's Questions (2026-11-12)

1. *The ladder:* replaced by three cards at a time, counts following Progression (§3, §5).
2. *How shape and theme are judged:* by items, models, catalog groups and ring hits; no
   heights or widths (§4, §5).
3. *Showing and celebrating:* the forecast board (§3); celebration still open (§9).
4. *Failing or skipping:* a sculpture that meets no card keeps growing until it meets the easy
   card. No skipping for now (§3).
5. *New groups arriving:* the round ends and the next starts fresh, so cards restart with it.
6. *The end:* the round's clock ends it; the fashion show follows.
