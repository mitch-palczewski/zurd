# Objective cards: the forecast board (plan)

Design: `claude/design/Objectives Design Doc.md` (2026-12-17). This plan builds all of it. Answers
to the plan's first questions (q50–q58, 2026-12-17) are built in; new questions are at the end
(q59 onward).

## Goal

Three objective cards (easy, medium, hard) on the cockpit's left wing, like a weather forecast.
A sculpture becomes a cloud the moment it meets a card, and never by size; the card pays points
and a new card of its tier takes its place. Shape-target rings appear only while a ring card is
up. Cloud targets and both target checkboxes go.

## The cards' design

### The look: a standard TV weather-forecast card

*Changed 2026-12-17 after the first screenshots:* the vaporwave look (indigo to magenta,
scanlines, a neon grid, a pixel font) is gone, and the cards are much bigger. Each card looks like
a plain TV weather-forecast card, with no real channel's logo or branding:

- **Background:** a blue gradient (lighter at the top) with a soft highlight in the upper body,
  rounded corners and a thin white border.
- **Header bar:** navy, holding the card's name in white and its points as yellow dots.
- **The icon:** a big weather icon under the header, one per tier (below).
- **Text:** Barlow Condensed Bold (OFL, `assets/ui/fonts/barlow_condensed/`), white or pale blue,
  each label with a soft dark drop shadow. Condensed type fits the narrow cards.
- **The percentage:** big white numerals on a darker band at the bottom, over `CHANCE OF CLOUD`.

The face is one small shader (`card_face.gdshader`: the gradient, the header bar, the band, the
corners and border), so the look is tuned in one place. The labels, icon and pictures sit on top.

**Where and how big:** the three cards stand side by side on the left wing (easy outermost), square
to the screen so the wide view doesn't skew them, just in front of the dashboard. *Changed after
playtesting:* they hang from the Cockpit, not its leaning Interior, so they stay level in turns. Each reaches from
past the bottom of the view up to 21.8° below eye level, and they share the board from 33.5° to
59.5° left of straight ahead equally on screen: about 150 × 270 px each on a 1600 × 900 view. The
contents are laid out in card widths and fitted to the part on screen; room to spare goes to the
icon and the gaps. Unshaded and on the cockpit layer (19), they read like screens.

### What a card shows

No tier text (no EASY / MEDIUM / HARD): the icon and the card's place on the wing tell the tiers
apart.

```
 ╭────────────────╮
 │ FAIR         ● │   header bar: name, points (● ●● ●●●, q59)
 ├────────────────┤
 │       ☀        │   the big weather icon
 │                │
 │       15       │   the recipe: what to build
 │      ITEMS     │
 ├────────────────┤
 │      60%       │   the percentage, on a darker band
 │ CHANCE OF CLOUD│   (q60)
 ╰────────────────╯   (its bottom runs past the bottom of the view)
```

**The icon** (flat shapes):

| Tier | Icon |
|---|---|
| Easy | a sun: a yellow-to-orange disc with eight short rays |
| Medium | a small sun behind a white cloud |
| Hard | a grey storm cloud with a yellow lightning bolt |

**The name**, a weather word for each kind, or the group's name on group cards:

| Card | Name | The recipe shows |
|---|---|---|
| Easy: a count | FAIR | a big number and ITEMS: `15 ITEMS` |
| Medium: one model, grown | HAIL | the model's picture, large, and `×12` |
| Hard: named objects | FRONT | three pictures in a row, each with its count under it: `4  8  2` |
| Hard: one big among small | THUNDERHEAD | a big block with its count, and a row of small dots: `8 + ••••••` |
| Hard: a group | the group's name: ANIMALS, CRESTS… | three small pictures of its models and `×10` |
| Hard: rings | GUST | the diagram: an object flying through a ring, `×3`, and the shape drawn in bars (an L) |

**The percentage:** how close the closest sculpture is to meeting this card, in whole percent:

| Card | Percentage |
|---|---|
| Easy | its items out of N |
| Medium | items in the largest sculpture of that model only, out of M |
| Named objects | the items it has toward each named object, over the total |
| Big among small | the big object's items, plus up to S singles, over the total |
| Group | items in the largest sculpture of that group only, out of the count |
| Rings | hits out of 3 |

It reads 0% with no sculpture, and rises in steps as objects join. A card is met at 100%, the
moment its cloud forms.

**Pictures** are flat: each model is rendered once, at run time, into a small offscreen picture
(128 px, transparent background, three-quarter view, the way the contact sheets were made on
2026-12-17, cropped to the model), and kept for the rest of the game. A model added to the catalog needs no picture
made by hand. Model names never show to players: cards show pictures, and group cards show the
group's name.

**When a card is met:** the card flashes white and the cloud forms (with today's white burst and
world pulse). Then the card drops out of view and the new card rises in its place (about 0.6 s).
If one sculpture meets two cards, both flash.

## How it works

### The cards (plain classes, unit-tested)

- `scripts/objectives/objective_card.gd` (`ObjectiveCard`): one card: tier, kind (`COUNT`,
  `ONE_MODEL`, `NAMED`, `BIG_AND_SMALL`, `GROUP`, `RINGS`), name, points, and its recipe
  (count; model scene paths and their counts; group; shape and hits). `is_met_by(contents)` and
  `get_percent(contents)`.
- `scripts/objectives/sculpture_contents.gd` (`SculptureContents`): what a sculpture holds, as
  a card reads it: a list of items (each object's model path, catalog group and part count) and its
  ring hits. Made from a `SculptureMass` (its pieces) or from one loose combined object. Cards
  read only this, so the rules are tested without a world.
- `scripts/objectives/objective_deck.gd` (`ObjectiveDeck`): deals a new card of a tier from the
  catalog for an easy count:
  - Easy: N = the easy count.
  - Medium: any catalog model, 80% of N (rounded down, at least 2, so it is grown).
  - Hard: one of the four kinds, equally likely. Recipes come from templates such as 4 / 8 / 2.
    They're scaled to 80% of N: every count by the same share, at least 1 each, at most 3 named
    objects. Early in a round they shrink; late they ask for bigger objects. Groups never
    include Unsorted. Rings: a random shape from the shaper's shapes, 3 hits.

The rules, as the design doc sets them:

| Kind | Met when the sculpture… |
|---|---|
| Count | holds at least N items |
| One model | holds only that model, at least M items |
| Named | holds, for each named model, one object of it of at least its count (other objects allowed) |
| Big among small | holds one object of any model of at least its count, and at least S other objects that are single, uncombined, of any model (others allowed) |
| Group | holds only that group's models, at least its count |
| Rings | has had at least N ring hits (its hits so far, kept when a ring card changes) |

### The board (always on)

- `scenes/world/objective_board.gd` (`ObjectiveBoard`), a new node in `game_systems.tscn` next to
  the `RoundKeeper`, in group `objective_board`. It holds the three cards, deals new ones and
  keeps the points. **It's always on**, in every world, with or without a round, and in the
  sandbox and tests too.
- **Clouds by card instead of by size.** `MassManager.clouds_by_size` goes. In its place,
  `SculptureMass.refresh` asks the manager whether the mass should become a cloud, and the
  manager asks the board. Only a world without a board falls back to the size threshold. So a
  card is checked at the same moment the size threshold is checked today: on every join,
  combine, merge, bite and break-off. The board notes which cards the mass met; the cloud forms
  with `SculptureMass.cloud_wanted`, so a shape step's glide finishes first, as it does today.
- **The easy count** is the `MassManager`'s `cloud_threshold_count`, which the `RoundKeeper`
  already sets from Progression (or the fixed cloud size). Without a round it's the scene's own
  value. Since the easy card always asks for exactly that count, a sculpture reaching the old
  threshold still becomes a cloud, as before.
- **Loose combined objects** are sculptures: the board checks them when they combine
  (`EventBus.objects_combined`). One that meets a card is wrapped into a new `SculptureMass`
  (one piece), which becomes a cloud at once.
- **A new card is checked against every sculpture** as it comes, and so is each easy count
  change; a sculpture that already meets it becomes a cloud then.
- **Paying:** on `cloud_formed` the board adds the met cards' points, emits
  `EventBus.objective_met(mass, cards)`, and deals a new card for each tier that was met.
  Points: easy 1, medium 2, hard 3 (exports, placeholders).
- **For tests:** the deck takes a seed, and a test can set the cards it wants
  (`set_cards`). Tests that aren't about cards hold the medium and hard cards to ones no sculpture
  in them can meet (a model the test never uses, rings with no rings in reach). So their
  sculptures still become clouds only at the threshold. `load_world` does this unless a test asks
  for real cards.

### Rings

- `SculptureShaper`: shape targets are on **while the board's hard card is a ring card**, in
  place of `shape_targets_on`. With a ring card up they appear on every sculpture of **2 objects or
  more stuck together** (a `SculptureMass`, not a lone loose object, even a combined one):
  `target_min_parts` 5 becomes a minimum of 2 objects. `shape_targets_on` stays only for tests.
- **The card's shape:** a hit steps the sculpture toward the shape the ring card names now
  (today: a random shape on the first hit, kept). A sculpture already shaped under an earlier
  ring card takes the new shape on its next hit (its shape origin set to its centre then).
- **Hits are kept:** a sculpture's hits so far (`shape_hits`, as today) count toward any ring
  card, so a sculpture with 2 hits needs 1 more under the next ring card. On the 3rd hit the
  board's rule is met, and the cloud forms when that hit's glide ends.
- Misses, the hit window and the rings' look are unchanged.

### Removed

- Cloud targets: `scenes/sculpture/cloud_target.tscn`, `cloud_target.gd` (and `.uid`); the
  shaper's *Cloud targets* group and code; `SculptureMass.cloud_target_count`,
  `cloud_target_misses`; `EventBus.cloud_target_hit`; F10 then hits only shape targets.
- `MassManager.clouds_by_size`.
- The two checkboxes: `Difficulty.get/set_shape_targets`, `get/set_cloud_targets`, their saved
  keys in `user://game_config.json` (old files with them still load; the keys are ignored);
  `main_menu.gd`'s two checkboxes.
- `RoundKeeper.shows_cloud_size` (the round gauge drops "next N": the easy card shows it).
- `tests/scene/test_cloud_targets.gd`.

### Points in the round

- The board keeps the points; the `RoundKeeper` reads them. The round gauge reads
  `clouds 3 · 7 pts`.
- `SculptureStats` takes the cards the cloud met and their points (meta set by the board
  before the cloud forms). The fashion show's card for each cloud lists them, and the finale
  shows the round's points next to its clouds.

### The display

- `ShipInterior` builds the board on the left wing (`_build_forecast`), and finds the
  `ObjectiveBoard` by group each frame, as the round gauge finds the keeper. With no board (a
  scene without `GameSystems`) the cards stay blank.
- `scenes/ui/hud/object_pictures.gd` (`ObjectPictures`): renders and caches the flat pictures,
  one model per frame. It lives outside the cockpit (under the board), so its offscreen 3D nodes
  aren't moved onto the cockpit layer.
- `assets/shaders/card_face.gdshader`: the card's face.

## Files to touch

| File | Change |
|---|---|
| `scripts/objectives/objective_card.gd`, `sculpture_contents.gd`, `objective_deck.gd` | new |
| `scenes/world/objective_board.gd` | new; in `game_systems.tscn` |
| `scenes/ui/hud/object_pictures.gd`, `assets/shaders/card_face.gdshader` | new |
| `scenes/sculpture/mass_manager.gd` | the cloud rule in place of `clouds_by_size`; wrap one loose object in a sculpture |
| `scenes/sculpture/sculpture_mass.gd` | `refresh` asks the rule; drop the cloud-target fields |
| `scenes/sculpture/sculpture_shaper.gd` | rings follow the ring card and its shape; minimum 2 objects; cloud targets removed |
| `scenes/world/round_keeper.gd` | reads the board's points; drops `shows_cloud_size` |
| `scenes/characters/player/interior/ship_interior.gd` | the forecast board; the round gauge's text |
| `scripts/sculpture/sculpture_stats.gd`, `scenes/ui/fashion_show/` | cards and points per cloud; points in the finale |
| `scripts/autoload/event_bus.gd` | `objective_met`; drop `cloud_target_hit` |
| `scripts/autoload/difficulty.gd`, `scenes/ui/menus/main_menu.gd` | drop both checkboxes |
| `tests/test_case.gd` | `load_world` holds medium and hard to unreachable cards unless asked |
| deleted | `cloud_target.tscn`, `cloud_target.gd`, `tests/scene/test_cloud_targets.gd` |
| Docs | CLAUDE.md (Rounds, Targets and shapes, Cockpit, autoload signals, repo layout), Objectives and Sculpture-Mass Design Docs (§4.11 note), `tests/README.md` |

## Steps (each ends with the tests passing and a commit, with your go-ahead)

1. **Cards and the deck:** the three plain classes and their unit tests.
2. **The board:** clouds by card, loose combined objects wrapped, points, the test helper, the
   round gauge's text. Scene tests.
3. **Rings follow the ring card:** shaper changes, the 2-object minimum. Scene tests.
4. **Removals:** cloud targets, `clouds_by_size` and the two checkboxes; tests updated or
   deleted.
5. **The display:** the forecast board, the card face and the object pictures. A screenshot for
   you to judge the look before going on.
6. **Points in the fashion show.**
7. **Docs**, and this plan moves to `claude/plans/archive/`.

## Tests added or changed

- **New `tests/unit/test_objective_cards.gd`:**
  - each kind's rule on hand-made contents (met, one item short, a stray model, a combined
    object counted as its parts);
  - each kind's percentage;
  - the 80% share;
  - the shrink at easy 5 (a 4 / 8 / 2 recipe becomes 1 / 2 / 1) and the growth at easy 100
    (still 3 named, bigger counts);
  - group cards never Unsorted, and named after their group;
  - medium at least 2.
- **New `tests/scene/test_objectives.gd`:**
  - a sculpture one short of the easy count stays a sculpture, and becomes a cloud and pays 1
    on the next item;
  - a sculpture of one model meets the medium card;
  - a loose combined object meets it, wrapped and turned into a cloud;
  - one sculpture meeting two cards pays both;
  - a met card is replaced by one of its tier;
  - a new card already met by a sculpture makes it a cloud;
  - rings appear only while a ring card is up, on a 2-object sculpture but not on a loose
    combined object;
  - a hit steps toward the card's shape;
  - the 3rd hit makes the cloud once its glide ends;
  - hits are kept when the ring card changes;
  - the board runs without a round.
- `tests/scene/test_ship_interior.gd`: the board's three cards on the left wing, showing their
  names, recipes and percentages.
- `tests/scene/test_round.gd`, `test_fashion_show.gd`, `tests/unit/test_sculpture_stats.gd`:
  points.
- `test_sculpture_shapes.gd`, `test_dev_cheats.gd`: the new minimum and the card's shape; F10
  shape targets only.
- `tests/unit/test_difficulty.gd`, `test_main_menu.gd`: the checkboxes gone.
- Deleted: `tests/scene/test_cloud_targets.gd`.

## Risks

- **Every test meets the board now.** Most sculpture tests make clouds by reaching the
  threshold, and the easy card asks for exactly that, so they see the same thing. Random medium or
  hard cards could still turn a test's sculpture into a cloud early (a medium card naming the
  model a test stacks), so `load_world` holds them to cards no test can meet. The whole suite
  shows whether anything else leaks.
- **A loose object wrapped into a one-piece sculpture:** detaching breaks up a sculpture down
  to one object. Here the wrapped sculpture becomes a cloud in the same frame, before
  detaching can run, and clouds never detach. The test covers it.
- **Rings on every sculpture:** many rings at once while a ring card is up. Each ring costs an
  `Area3D` and a few meshes. It should be fine at today's sculpture counts, and is judged in
  playtests.
- **The left wing's view:** the wing is turned 70° toward the camera, at the edge of the view on
  a monitor. The screenshot in step 5 checks the cards read there; on the projected walls the
  view is wider.
- **The pictures:** rendering a model costs a frame's GPU time once per model, one per frame, so
  a new card may fill in a frame or two late.
- **The look's cost:** the card face shader is three small quads' worth of pixels; nothing to
  measure.
- **Progression and points:** nothing about the Zurds changes (cards don't affect them). The
  round's result becomes points; the fashion show keeps the cloud count too.

## Verification

- The test suite passes (`RESULT: PASS`), with the tests above.
- In the game (`zurd_world01`, F5, a 5-minute round):
  - the cards show on the left wing and read from the ship;
  - a sculpture becomes a cloud only when it meets a card;
  - firing one model makes a HAIL cloud;
  - rings appear only with a GUST card;
  - the percentages rise as objects join;
  - points add up on the round gauge and in the fashion show.
- A screenshot of the cockpit for you to judge the cards' look (step 5).

## Questions

None open. Answered 2026-12-17 and built into the sections above: q50–q58, and:

59. The points dots (● ●● ●●●) stay in the header bar.
60. The caption `CHANCE OF CLOUD` stays under the percentage.
61. A new font: a free retro display font (OFL-licensed, in `assets/ui/fonts/` with its licence
    next to it) for the cards' text. *Built (step 5):* first VCR OSD Mono, then, with the standard
    look, Barlow Condensed Bold (OFL, its `OFL.txt` beside it).

Approved 2026-12-17 ("Go build"); each step is committed once the whole suite passes. Built
2026-12-17, steps 1–7, and moved to `claude/plans/archive/`.
