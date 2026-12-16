# The first Zurd Augments (built)

Branch `EK_Test_Rogue_1.5`. Status: **built 2026-12-15** (Q46: yes to all recommendations); see As built. Everything
below is built together and committed once, after the full suite passes.

## Goal

Give the Zurd Augment tokens (today the placeholder letters A to Z) seven real effects, each with a
name, description, placeholder icon and its own duration:

| # | Augment | Lasts | Description (shown on the token) | Icon |
|---|---|---|---|---|
| 1 | Hurried Zurd | 10 s | Rapid Fire objects aiding in the most important work of making clouds. | Lightning bolt |
| 2 | Fly Paper | 15 s | Lure in hungry and disrespecting Zurds, ensnaring them in trap! | Green blob |
| 3 | Heavy Clouds | 15 s | That's one heavy cloud! Chew on that Zurds... Cloud does not take damage for a limited time. | Anvil |
| 4 | Disco-Tec | 20 s | Feel the white line fever! Speed increased for a limited time. | Wing |
| 5 | Deflation | 20 s | Pick on someone your own size! All zurds are weaker for a limited time. | Dotted circle, small circle inside |
| 6 | Quad Shot | 15 s | 4 times the launching power! Produce 4 random objects with every launch. | Four dots |
| 7 | Grounded Zurd | 20 s | You're grounded! All zurds temporarily lose the ability to fly. | Not given; see Q37 |

Rules shared by all of them:

- **Duration:** each lasts 10 to 20 s, set per augment.
- **One at a time:** augments never stack.
- **Timing:** the time starts once the player is back in the game (the Select menu closed). It
  doesn't count down while any menu or card has the game paused.
- **Other tokens while one runs:** they turn desaturated in the Select menu and can't be used until it
  ends.

## Shared machinery

1. **`Toolbox` gets real ids.**
   - `IDS` becomes the seven ids: `hurried_zurd`, `fly_paper`, `heavy_clouds`, `disco_tec`,
     `deflation`, `quad_shot`, `grounded_zurd`.
   - `roll` stays even over them.
   - `get_display_name` and `get_description` read a table, an `AugmentInfo` per id with name,
     description, duration and icon colour.
   - The A to Z letters go away. The cap (6 held) and bricks (6) stay as they are.
2. **`ZurdAugments` runs the active augment**, a new node in `game_systems.tscn` so every world has it
   and a reload clears it.
   - **Methods:** `queue(id)` when a token is used; `start()` when the overlay closes; `get_active`,
     `get_time_left`, `is_active(id)`.
   - **Signals:** `augment_started(id)` and `augment_ended(id)`, on the `EventBus`.
   - **Pausing:** it runs in the pausable process mode, so its clock stops whenever the tree is paused:
     the Select menu, pause menu, unlock card, augment card and game over screen.
   - **Ending:** each effect listens for start and end and undoes itself on end, and the world being
     freed ends it too.
3. **Select menu (Zurd Augments tab).**
   - **While an augment runs:** the held tokens are drawn desaturated (a greyscale canvas shader on
     their slots) and can't be inspected: X does nothing on them (Q3; see Q39).
   - **Using a token:** it queues the augment, the pulse plays as built, and then the whole menu closes
     by itself (about 2 s), so the augment starts at once (Q4).
4. **Augment card (the roulette).** Instead of a letter, it cycles the augments' icons and names, then
   lands on the rolled one and shows its name and description.
5. **Icons.**
   - Each icon is a small 3D placeholder built from primitives in code (`CSGPolygon3D` extrusions,
     spheres, boxes) by one `AugmentIcon` builder, used by both the token sockets and the card.
   - They replace the gold coin with its letter. See Q36 for whether to keep the coin under them.
6. **No HUD** for the active augment (Q5); its effect is the sign.
7. **Dev cheat:** F11 (`dev_grant_augment`, in `DevCheats`) adds the next augment token in turn,
   cycling through the seven (Q6). It ships in builds like F10 (Known gaps).
8. **Wanted level:** a Quad Shot counts as one launch; Hurried Zurd's launches count a quarter each
   (`launch_score` × `rapid_fire_threat_share` 0.25) (Q8).

## Each augment

### 1. Hurried Zurd (10 s)

- **Rapid fire:** holding launch fires the shown object every `rapid_fire_interval` (0.15 s, about 6.7
  a second).
- **No stamina:** launches cost nothing while it runs.
- **The pedestal:** it rolls the next object after each launch, as now.

**Touches:** `LaunchStation` (a hold path beside the just-pressed one) and `LaunchStamina` (a free
launch).

**Issues:**
- 10 s gives about 67 objects, and each launch any Zurd sees adds 1 to the wanted level's score (Q8).
- Physics cost of that many loose objects (see Risks).

### 2. Fly Paper (15 s)

- **Sticky launches:** objects launched while it runs are sticky.
  - They carry meta `sticky`, kept through fusing and combining the same way `player_launched` is.
  - They show a green aura: a green fresnel `material_overlay`, taken off before the node is freed,
    per the lesson in `.claude/CLAUDE.md`.
- **Catching a Zurd:** a Zurd that bites a sticky object, or is hit by one (its `HitArea`, which today
  means `catch_object`), becomes **stuck**:
  - The object isn't eaten.
  - The Zurd is held at the point where it touched, as a passenger that adds no physics weight.
  - It tumbles along with the object, or with the sculpture once the object fuses.
  - The object flashes green, like the yellow join flash (`SculptureFx`).
  - A stuck Zurd shows a green colour of its own (Zurd colour profile).
- **Sticky objects can't be eaten** (Q13): no Zurd can bite one, so a stuck Zurd's object never goes
  away under it.
- **Getting free:** only by being dispatched (Q13). Swats still count; each stuns it without moving it
  off its object (Q14). It still counts for the wanted level and the Hostile counts, but can't steal,
  latch or charge (Q16). Any number can stick to one object (Q17). Its weight doesn't drag the object
  (Q15).
- **Stickiness ends with the augment** (Q12): the aura fades and new Zurds no longer stick. What
  happens then to Zurds already stuck, and to the objects holding them: Q40, Q41.

**Touches:** `LaunchObjectComponent` (meta), `MassManager` / `MassPiece` (keep the meta), `Zurd` (a
stuck state ahead of the others in `_physics_process`), `ZurdMouthComponent` (a bite on a sticky
object sticks instead), `SculptureFx` (the green flash).

**Issues:** Q12 to Q17.

### 3. Heavy Clouds (15 s)

- **Which sculptures:** every sculpture in progress (`SculptureMass`, not yet a cloud). Clouds already
  formed aren't changed.
- **Turning heavy:** each one plays a short puff like the cloud burst (`SculptureFx`'s puff, with no
  screen pulse) and turns chrome: one shared `StandardMaterial3D` (metallic 1, roughness 0.05)
  in place of its own `sculpture_mass.gdshader` look.
- **Sinking:** it sinks at `heavy_sink_speed` (3 m/s) until it rests on the ground.
- **New objects:** every object joining a heavy sculpture while it runs plays the same puff and turns
  chrome.
- **No eating:** Zurds can't eat a heavy sculpture's pieces. The sight component skips them, so Zurds
  don't hang there biting nothing.
- **At the end:** each sculpture puffs back to its own look and rises back to the height it sank from.

**Touches:** `SculptureMass` (heavy state: material swap, sink and return), `MassManager` (joins,
eat requests refused as a fallback), `ZurdSightComponent` (skip), `SculptureFx` (puff without pulse).

**Issues:** Q18 to Q22.

### 4. Disco-Tec (20 s)

- **The pulse:** the cloud payoff's saturation pulse keeps beating for the whole 20 s (`SculptureFx`,
  a looping payoff).
- **The pulse is full strength** for now (Q23).
- **Speed:** the ship's `max_forward_speed` goes from 18 to the dash speed (110 m/s), with
  acceleration raised to match. Every other speed goes up too (Q24); how much is Q43.
- **Dash-like hits** (Q25, Q26): ramming a Zurd dispatches it in one hit (`take_dash_hit`), and
  hitting a sculpture above `dash_break_speed` of 110 m/s breaks it apart as a dash does.
- **Dash:** still works on top.

**Touches:** `PlayerFlightController` (a speed multiplier), `SculptureFx` (loop).

**Issues:** Q23 to Q26.

### 5. Deflation (20 s)

- **Every Zurd on the map, plus any spawned while it runs:**
  - Shrinks to `deflate_scale` (0.35) of its size, easing over 0.5 s.
  - Moves at `deflate_speed` (0.5×).
  - Eats `deflate_eat_time` (2×) slower.
  - Is dispatched by one swat.
- **Growth meanwhile:** it still counts. Its own `size` keeps growing underneath, and the deflation is a
  separate factor laid over it.
- **At the end:** each Zurd eases back to its full size, and swats taken don't carry over toward
  dispatch.

**Touches:** `Zurd` (a `deflation` factor applied in `_apply_size`, the speed factor, the eat speed,
and `take_swat`'s count), `ZurdDirector` (new spawns).

**Issues:** Q27 to Q29.

### 6. Quad Shot (15 s)

- **Four at once:** each launch fires the pedestal's shown object plus 3 random unlocked ones (Q30),
  for the cost of one launch.
- **Where they start:** each starts at a random point on a `quad_spread` rectangle (±8 m sideways, ±4 m
  up and down) around the muzzle, as seen from the camera, rolled fresh for every object (Q31).
- **Where they fly:** each flies ahead, angled slightly outward away from the middle of the view by
  `quad_fan_degrees` (4° at the rectangle's edge), plus the usual spread (Q32).

**Touches:** `LaunchStation` / `LaunchObjectComponent` (a `launch_object` taking an up offset too).

**Issues:** Q30 to Q32.

### 7. Grounded Zurd (20 s)

- **Falling:** every Zurd on the map stops flying. It falls under `grounded_gravity` (30 m/s², about
  3× real gravity, so a Zurd 300 m up lands in about 4.5 s), as a new grounded state in `Zurd`.
- **Bouncing:** it bounces off anything solid (layer 1: ground, scenery, the ocean's floor; Q33, Q34)
  like a rubber ball (`grounded_bounce` 0.7 of its speed kept, some friction) until it settles.
- **On the ground** (Q35): it gets about by small hops (`hop_height`, `hop_interval`; see Q44) and can
  still eat. It can't latch or charge.
- **Latched Zurds stay latched** (Q35) until swatted or dodged off, as now; then they fall to the
  ground below and join the others.
- **Swats** still count and knock it bouncing.
- **At the end:** it rises and goes back to what it was doing.

**Touches:** `Zurd` (the state, ahead of the others), `ZurdDirector` (new spawns while it runs).

**Issues:** Q33 to Q35.

## Tests (checks added to `tests/`)

- **`test_toolbox.gd`:** the seven ids, each with a name, description and duration between 10 and 20
  s; `roll` gives only those.
- **`test_zurd_augments.gd`** (new, scene):
  - Using a token queues its augment, and it starts when the overlay closes.
  - Its time doesn't run while the tree is paused.
  - It ends after its duration.
  - A second token can't be used while one runs.
  - The other tokens are drawn desaturated.
- **Per augment:**
  - **Hurried Zurd:** holding launch fires again after the interval, and the meter doesn't move.
  - **Fly Paper:** a sticky object hitting a Zurd sticks it, and it moves with the object; the object
    can't be eaten; a swat stuns it in place and only a dispatch frees it.
  - **Heavy Clouds:** a sculpture's pieces aren't eaten, and it turns chrome and sinks; at the end it
    takes its own look back and rises.
  - **Disco-Tec:** the top speed is the dash speed while it runs and goes back after; the saturation
    is pulsing.
  - **Deflation:** Zurds shrink and slow, and one swat dispatches; their size comes back after.
  - **Quad Shot:** one launch makes 4 objects at different start points and costs one launch.
  - **Grounded Zurd:** Zurds fall, bounce, come to rest and hop, and fly again at the end; a latched
    one stays latched until dodged off, then falls.
  - **Disco-Tec** also: ramming a Zurd dispatches it in one hit.
- **Select menu:** using a token closes the menu by itself; while one runs, the tokens are grey and X
  doesn't inspect them.
- **F11** adds an augment token, the next in turn.
- **The augment card:** it lands on a real augment and shows its name.

Tests check rules, not tuning (`tests/README.md`).

## Verification

Run the full suite, commit once, build, launch, then try each augment in EK Test. There's no quick
way to get a chosen token yet, so see Q6 for a dev cheat to grant one.

## Risks

- **Size:** this is the biggest change in a while. Fly Paper and Grounded Zurd each add a new Zurd
  state ahead of all the others, and those states have to hand back cleanly to whatever the Zurd was
  doing. Expect playtest fixes.
- **Physics cost:** Hurried Zurd (about 67 objects in 10 s) and Quad Shot (4 per launch) pile up loose
  objects. The 2026-11-10 measurements showed 150 objects pressed together already cost a lot.
- **Comfort:** Disco-Tec's 20 s of full saturation pulsing, together with 110 m/s flight, may be hard
  to watch on the projected walls. It may need a gentler pulse.
- **Material overlay lesson:** the green aura is a temporary `material_overlay`, and the
  `material_storage.cpp:264` error came from exactly that. It must be taken off before the node is
  freed.
- **Ending cleanly:** a world reload, game over or Reset World mid-augment must leave nothing behind.
  The effects live on world nodes, so freeing the world ends them.

## Questions (answer by number; each has my recommendation)

### Shared

1. Durations as in the table (10 / 15 / 15 / 20 / 20 / 15 / 20 s), each a tunable on its augment?
   *Recommend yes.*
2. Should the seven ids replace A to Z entirely, so the roulette and bricks only ever give these
   seven, evenly? *Recommend yes.*
3. While an augment runs, can the other tokens still be selected and inspected (just not used), or
   are they greyed out and skipped entirely? *Recommend: selectable and inspectable, the prompt
   replaced by "Active: <name>, N s left".*
4. After "Yes", should the Select menu close by itself (so the augment starts right away), or stay open
   until the player closes it (the timer waits)? *Recommend: it closes by itself once the pulse has
   played, about 2 s.*
5. Should an in-game HUD show the active augment and its seconds left? *Recommend yes: a small icon
   and countdown under the wanted-level pips.*
6. Should there be a dev cheat to get a chosen augment token for testing (for example F11 cycles
   through them)? *Recommend yes, F11, alongside F10.*
7. Should using a token still bring a brick back after 60 s, as now? *Recommend yes, unchanged.*
8. Should the many launches of Hurried Zurd and Quad Shot raise the wanted level as normal launches
   do? *Recommend: Quad Shot counts as one launch; Hurried Zurd's launches count at a quarter each.*

### 1. Hurried Zurd

9. Does a latched Zurd still block launching during it? *Recommend yes; it's the latch's one
   rule.*
10. If the ship is exhausted when it starts, can it rapid fire anyway? *Recommend yes: it clears the
    exhaustion as it starts.*
11. Does it fire the pedestal's shown object (re-rolled each shot, or the locked one), or random
    objects? *Recommend: the shown object, as a normal launch does.*

### 2. Fly Paper

12. Do objects stay sticky only while the augment runs, or for good? *Recommend: only while it runs.
    Their aura fades out at the end, and Zurds already stuck stay stuck (Q13).*
13. How does a stuck Zurd get free? *Recommend: only by being dispatched, by a cloud's blast, or by its
    object being eaten or freed. It never frees itself.*
14. Can a stuck Zurd be swatted (and dispatched)? *Recommend yes; it's a sitting duck.*
15. Does a stuck Zurd's weight drag the object, or does it just ride along? *Recommend: it rides
    along with no weight, which is simpler and safe for the physics.*
16. Does a stuck Zurd still count for the wanted level and the Hostile counts? *Recommend: it stays
    in the counts, but it can't steal, latch or charge.*
17. Several Zurds stuck to one object: allowed? *Recommend yes, no limit.*

### 3. Heavy Clouds

18. "All clouds you are working on" means every sculpture in progress, not the clouds already up in the
    sky? *Recommend yes.*
19. Are loose objects (not yet in a sculpture) protected too? *Recommend no, only sculptures.*
20. Can a heavy sculpture still become a cloud during the 15 s? *Recommend yes: the chrome look drops
    at once and the normal cloud payoff plays.*
21. At the end, does it rise back to the height it sank from, or just float where it is? *Recommend:
    back to its height, over a few seconds.*
22. Does the ship's dash still break a heavy sculpture apart? *Recommend no; heavy means heavy.*

### 4. Disco-Tec

23. Is the pulse the full cloud-payoff strength for all 20 s, or a gentler version? *Recommend
    gentler, about half strength, and tune it in play.*
24. Besides forward speed (18 to 110 m/s), what else speeds up: strafe, rise / sink, turning?
    *Recommend: strafe and rise ×2, turning unchanged.*
25. Does ramming a Zurd at that speed dispatch it in one hit, as the dash does? *Recommend yes.*
26. Does hitting a sculpture at that speed break it apart, as the dash does? *Recommend no, since
    building is the point.*

### 5. Deflation

27. Latched Zurds: do they shrink and let go, or stay latched, smaller? *Recommend: they shrink and
    let go.*
28. Are swats taken while deflated kept after it ends? *Recommend: only a dispatch is final; at the end
    swats go back to what they were before.*
29. Are the numbers right as starting points: 0.35 size, half speed, eating twice as slow? *Recommend
    yes, tuned later.*

### 6. Quad Shot

30. Are the 4 objects random from the unlocked ones (ignoring the pedestal), or is one of them the
    shown object? *Recommend: the shown object plus 3 random, so the pedestal still means something.*
31. How big is the random start area around the view: ±8 m sideways and ±4 m up and down?
    *Recommend yes as a start.*
32. Do the 4 objects fly parallel, or spread out a little from their start points? *Recommend
    parallel, with the usual 5° spread.*

### 7. Grounded Zurd

33. Is "the ground tile" any solid ground or scenery (layer 1), so they bounce off anything solid?
    *Recommend yes.*
34. Over the ocean world (no ground but the sea): do they bounce off the water's floor? *Recommend
    yes, since it's solid.*
35. While grounded, can they eat, be swatted, or latch? *Recommend: no eating or latching; swats
    count and knock them bouncing; latched ones fall off.*

### Icons and the card

36. Should each icon sit on the current gold coin, or stand on its own as a coloured shape?
    *Recommend: on its own, each in its own colour (bolt yellow, blob green, anvil steel, wing white,
    circles pink, dots orange, grounded brown).*
37. Grounded Zurd's icon: a down arrow onto a ground line? *Recommend yes.*
38. Does the roulette cycle the 7 augments' icons with their names (in place of letters)? *Recommend
    yes.*

## Answers (2026-12-15)

1 yes · 2 yes · 3 no: tokens can't be inspected while one runs · 4 the menu closes by itself · 5 no HUD
· 6 yes (F11) · 7 yes, unchanged · 8 yes and yes (Quad Shot one launch; Hurried a quarter each) · 9 yes
· 10 yes · 11 the shown object · 12 only while it lasts · 13 sticky objects can't be eaten; a stuck Zurd
must be dispatched · 14 yes, but it stays attached to the sticky object · 15 it rides along · 16 yes,
but it can't steal, latch or charge · 17 yes · 18 yes · 19 no · 20 yes, the chrome drops and the
normal payoff plays · 21 yes · 22 no · 23 full strength for now · 24 all speed · 25 yes · 26 yes:
hitting a sculpture at that speed breaks it, as the dash does · 27 yes · 28 no, only a dispatch is
final · 29 yes · 30 the shown object plus three random · 31 yes, as a start · 32 they spread slightly
outward from the middle of the view · 33 yes · 34 yes · 35 they can eat; no latching; latched Zurds
stay on until swatted or dodged off, then fall to the ground below; on the ground they get about by
small hops · 36 alone, each in its own colour · 37 unclear (re-asked as Q45) · 38 yes

## Follow-up questions

39. With the tokens not inspectable while one runs, can the selection still move over them (the name
    showing below, greyed), or does the tab not let you into the grid at all? *Recommend: you can move
    over them and see the names, X does nothing.*
40. When Fly Paper ends, do the Zurds already stuck stay stuck until dispatched? *Recommend yes,
    whatever the time.*
41. When it ends, do the objects that hold stuck Zurds stay uneatable (and keep a faint aura) while a
    Zurd is on them, and turn ordinary once the last is dispatched? *Recommend yes.*
42. A stuck Zurd on a sculpture that becomes a cloud: the blast normally expels every Zurd nearby.
    Does the blast dispatch it (freeing it), or does it ride up into the sky with the cloud? *Recommend:
    the blast dispatches it, so it shrinks away and counts as a dispatch.*
43. Disco-Tec "all speed": forward goes to 110 m/s (×6). Should the rest go up by the same ×6 (strafe
    would be 300 m/s), or less? *Recommend: reverse, strafe, rise / sink ×2; turning ×1.5 so it can
    still steer at 110.*
44. Grounded hops: do they hop toward food they can reach, and how high? Most loose objects float in
    the air, so on the ground they'd mostly reach sculptures and objects low down. *Recommend: hops of
    about 3 m every 1 s, toward the nearest food within reach of a hop (up to `hop_reach` 10 m above
    the ground), else wandering; they eat whatever they touch.*
45. (Q37, re-asked) You didn't give Grounded Zurd an icon, so I suggested a downward arrow pointing at
    a flat line, meaning "brought down to the ground". Is that fine, or would you prefer another idea:
    a ball with a bounce trail (for the rubber-ball bounce), a spring, or a chain and weight?
    *Recommend: the bouncing ball with a dotted arc, since the bounce is what you'll see.*

## Answers to the follow-ups (2026-12-15)

39 move over them and see the names, X does nothing · 40 when Fly Paper ends the stuck Zurds stay stuck,
but no longer count toward the world's Zurd count · 41 yes · 42 the blast dispatches it · 43 as
recommended: forward to 110 m/s, reverse, strafe and rise / sink ×2, turning ×1.5 · 44 yes (3 m hops
every 1 s toward food within 10 m above the ground, else wander) · 45 yes: Grounded Zurd's icon is a
ball with a dotted bounce trail

What these change:
- **Fly Paper's end:** Zurds still stuck become **trapped**. A trapped Zurd stays on its object until
  dispatched (a swat dispatch or the cloud blast), but it's out of the world's Zurd count (Q46 for
  exactly what that means).
- **Icons:** Grounded Zurd is a brown ball with a dotted arc behind it.

## Follow-up question

46. "No longer count toward the world's Zurd count": I read it as the director treating a trapped Zurd
    as gone. It sends a replacement Grazer or Shadow, as after a dispatch, and the trapped one no longer
    counts toward the Hostile counts, Pursuit caps or latcher caps. Is that right? And does dispatching
    a trapped Zurd still count toward the stamina reward (every 10 dispatched) and add to the wanted
    level? *Recommend: replacement yes, caps no, the dispatch still counts for the reward but adds
    nothing to the wanted level, since it's already out of the fight.*

## As built (2026-12-15)

All seven, as planned and answered, in one commit. Full suite: 437 tests PASS (12 new). Where it differs
from the plan text above, or fills a gap:

- **Runner:** `ZurdAugments` (`scenes/world/zurd_augments.gd`, in `game_systems.tscn`). A queued
  augment starts on the first frame the game runs, so the overlay closing is what starts it; its clock
  counts only unpaused frames. The effects ask `ZurdAugments.is_on(id)` each frame rather than keeping
  state of their own, so a world reload or game over leaves nothing behind.
- **Select menu:** after Yes the world pulse plays (about 2.4 s), then the menu closes by itself. While
  an augment runs or waits, the tokens are drawn with `grey_token.gdshader` (an older test forbids a
  `desaturate.gdshader`, so it has its own name), with no halo; the selection still moves and names
  show; X does nothing.
- **Icons:** `scripts/augments/augment_icon.gd` builds them from extruded outlines and spheres, each in
  its augment's colour. They replace the gold coin in the sockets and the big letter on the card, where
  the icon turns in its own little 3D view above the cycling name.
- **Hurried Zurd:** `LaunchStation.rapid_fire_interval` 0.15 s; the first press fires at once.
- **Quad Shot:** each object turns outward by up to `quad_fan_degrees` (4°) in proportion to where it
  starts in the spread.
- **Disco-Tec:** the ship's real top speed is 70 m/s (set in `player_ship.tscn`), not the script's 18,
  so Disco-Tec takes forward flight from 70 to 110 m/s. Slowing down now uses the current speed for its
  rate, so it gets back to 70 in about 1.5 s after the augment ends (unchanged in normal flight). Its
  pulse is a tween of its own in `SculptureFx`; the look shows the stronger of it and a cloud payoff, so
  a cloud during Disco-Tec neither cuts it short nor makes the unlock card wait for it.
- **Deflation:** a Zurd's mesh and shapes follow `get_shown_size()` (size × deflation), while its speeds
  still follow its own size; the slowdown is `ZurdMovementComponent.speed_scale`, which scales the
  distance moved each frame. While it runs no Zurd latches on (they charge instead).
- **Grounded Zurd:** after its first fall settles, a Zurd's hops land without bouncing until a swat
  sets it bouncing again. While biting it holds still in the air.
- **Fly Paper:** the aura is a green inverted-hull overlay (`grow`, front faces culled), and the two
  aura materials are kept by `FlyPaper` for good, so they never go with a freed mesh (the
  `material_storage.cpp:264` lesson). The green flash is `SculptureFx.flash_sticky`: the object's own
  overlay flash when loose, the sculpture's flash when fused. Any touch of a sticky object sticks a
  Zurd, however slow. After Fly Paper ends, Zurds don't go for the leftover sticky objects.
- **Heavy Clouds:** the chrome is a per-object instance uniform in `sculpture_mass.gdshader`, so each
  object eases into it as it joins.
- **Wanted level:** `LaunchObjectComponent.THREAT_SHARE_META` on each launch (1 if missing).
