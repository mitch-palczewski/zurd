# Sculpture fashion show: the end-of-round screen

Branch `mitch/iteration-01`. Builds on the progression mode
([2026-12-05-progression-mode-plan.md](2026-12-05-progression-mode-plan.md)), whose game-over panel
was a placeholder until this.

Status: approved and built 2026-12-05, not yet committed.

## Built differently from the plan

- **New scripts are made by path** (`preload`), and `SculptureStats` and `CarouselLayout` are built
  with `new(...)` rather than static factory functions: until the editor rescans, a script can't name
  its own new `class_name`.
- **Stats are taken as each cloud forms,** with each object's place as built, so the puff-up and the
  cloud's growth in the sky don't change them. An object `SculptureFx` is still resizing (a combine
  or a bite just before the cloud formed) counts at the size it's heading for.
- **A volume fallback:** a model whose triangles close in less than 1% of its box counts as its box
  (the mesh's box rather than the collider's).
- **Dimming is lighting:** a strong spotlight on the front spot, a weak sun and ambient elsewhere; in
  the finale the spotlight fades and the sun comes up.
- **The camera shifts sideways** with its distance (`stage_shift`), so the card never covers the
  carousel, in the finale too.
- **Clouds formed in the last moments** may lack ridges and puffs on stage: `CloudSky` works them out
  in its `_process`, which the paused game stops.
- **`restart()`** on the show, so tests can shorten the timings and start over.
- **Faster after the first look (2026-12-06, asked by the user):** each cloud now poses 4 s (its
  burst in the last 1.5 s) and the carousel turns in 1 s, about 5 s a cloud instead of 9.5; the
  finale is 8 s (pull back 2 s). A 2-minute round length was added to the menu to test it quickly.

## Goal

When the round's clock runs out, the players get a **fashion show of the clouds they made**:

- the clouds stand around a round, turning stage like a carousel, and each comes round to the front
  in turn, first as the sculpture it was built as
- it turns slowly about its X and Z axes, then bursts into its cloud look as the carousel moves on
- a card beside it gives its stats: size, volume, number of objects, Zurd bites and more
- the show moves on by itself, and can be stepped through by hand
- a button goes back to the main menu, and the show goes back by itself when nobody touches it

## How it will behave (proposed; see the follow-ups)

1. **Time's up.** The clock hits 0 and the game freezes, as today. The show starts at once, with no
   title card (answer 11). It replaces the world on screen; the frozen world is hidden and not drawn
   (answer 12).
2. **The stage** (answers 3, 16c): a 3D stage of its own, separate from the frozen world:
   - a round platform with a glowing rim: a **carousel**
   - every cloud floats above the platform's rim, spaced evenly around it, in the order they were
     made, and stays there all show
   - a dark backdrop and a key light; a spotlight from above lights the **front spot**, the one
     nearest the camera
   - the camera looks at the front spot. The other clouds show dimmed at the sides and back of the
     carousel (answer 22).
   - the carousel's radius grows with the number of clouds and their sizes, so neighbours never
     overlap
3. **Only clouds** are shown (answer 1).
4. **Each cloud's turn** (answers 2c, 9, 13, 18), 8 s plus the carousel's move:
   - **comes round** (1.5 s): the carousel turns, carrying the last cloud away and bringing this one
     to the front spot. It eases out and in.
   - **pose as built** (6 s): each object in its own colours, at its size before the cloud's
     puff-up. It turns slowly, a full turn about its X axis in about 24 s and about its Z axis in
     about 37 s, around its own middle. The two speeds differ, so every side shows over time.
   - **burst** (2 s): a white flash, every object puffs up as it did when the cloud formed, and it
     settles into the cloud look (white, lit, ridges and puffs; not the wisps). It keeps turning.
   - then the carousel moves on. A cloud that has had its turn stays a cloud for the rest of the show
     and keeps turning slowly (answer 21). On later passes it poses as a cloud, with no burst.
   - With one cloud, there is no carousel move: it poses, bursts, and the finale follows.
5. **Scale** (answers 7, 14): every cloud is at the **same scale**, all show. The scale is set so the
   biggest cloud fills about 60% of the screen's height at the front spot; the others look smaller by
   their true ratio.
6. **The stats card** beside the cloud (answers 5, 8):
   - "Cloud 3 of 6", plus its shape if it had one ("L", "pyramid")
   - **objects:** its parts ("42 objects"; a combined object counts all its parts)
   - **size:** its longest extent as it was built, before it puffed up and grew in the sky
     ("12.4 m across")
   - **volume:** the true volume of its objects added up, in m³ (answer 6)
   - **most common kind:** the catalog group ("Architecture"; answer 15), ties going to the kind
     that joined first
   - **made at:** how far into the round it formed ("4:12")
   - **target hits:** how many times its ring was hit
   - **launched by you:** how many of its objects the players launched (the rest were strays)
   - **Zurd bites:** how many bites Zurds took out of it before it became a cloud, counting bites on
     sculptures that merged into it (answer 20)
   - The "most common object" stat is dropped while objects have no names (answer 8).
7. **The finale** (answers 9, 19): after the last cloud, the camera pulls back and up over about 3 s
   to show the whole carousel. It turns slowly with every cloud on it for `finale_time` (12 s), and a
   summary card shows clouds made, total objects, total volume, total Zurd bites and the round
   length. Then the camera comes back to the front and the show starts again from the first cloud.
8. **No clouds:** a card says "No clouds this time", with the menu button.
9. **Leaving** (answer 10):
   - the *Main menu* button is always on screen and has focus, so Space / Enter or a controller's
     accept button presses it
   - with no input (keys, mouse, controllers) for `idle_return_time` (3 min; answer 17), the show
     goes back to the main menu by itself
10. **Stepping:** `launch_station_prev` / `launch_station_next` (J / L, LB / RB) turn the carousel to
    the previous or next cloud at once (its pose starts over). Input actions only, like the rest of
    the game.

## Look

A placeholder look, like the rest of the HUD, but built as a scene so the platform, lights and card
can be tuned in the editor.

## Changes

1. **New `scripts/sculpture/sculpture_stats.gd`** (`SculptureStats`, a plain class, unit-tested).
   Made from a cloud at the round's end. It holds:
   - parts and pieces
   - the box around it, as built (size)
   - volume
   - the most common kind
   - target hits and shape
   - launched count
   - Zurd bites
   - when it formed

   Static helpers:
   - `get_model_volume(mesh)`: the mesh's volume from its triangles, kept as meta on the mesh like
     the cloud ridges, so each model is read once. An object's volume is that times its size cubed.
   - `volume_from_surfaces(surfaces)` does the sum, so `CloudSky`'s worker can call it too.
2. **`scenes/sculpture/cloud_sky.gd`:** its `ModelJob` also works out the model's volume and keeps
   it on the mesh with the ridges and puff table.
3. **`scenes/sculpture/sculpture_mass.gd` and `mass_manager.gd`:**
   - a `bites_taken` count on the sculpture, added to when a Zurd bites it (where `object_eaten` is
     emitted)
   - when two sculptures merge, the one kept adds the other's bites
4. **`scenes/world/round_keeper.gd`:** keeps each cloud and the round time it formed at, in order
   (`get_clouds()`). It already counts them on `cloud_formed`.
5. **New `scenes/ui/fashion_show/fashion_show.tscn` + `fashion_show.gd`** (`FashionShow`):
   - a `CanvasLayer` holding a `SubViewportContainer` (the stage, a `SubViewport` with its own 3D
     world: camera, the carousel platform, lights, `WorldEnvironment`), the 2D card and the menu
     button
   - the carousel: one turning node with a holder per cloud at its rim. The layout (radius, each
     cloud's angle, the shared scale) is worked out by a small static function, unit-tested.
   - runs while the game is paused (`PROCESS_MODE_ALWAYS`)
   - **a model per cloud:** a stand-in built from plain `MeshInstance3D`s with the same meshes,
     placed as they sit in the cloud body around its middle, each object shrunk back around its own
     middle by the cloud's puff-up (`SculptureFx.cloud_swell`) so it starts as built. It has two
     sets of materials:
     - the objects' own materials, for posing as built
     - its own copy of the cloud material, for the burst
   - The cloud's ridge and puff meshes are copied too, hidden until the burst. Its wisps aren't. The
     cloud in the sky is never touched.
   - tunables: `carousel_time`, `pose_time`, `burst_time`, `finale_time`, `turn_periods` (X, Y, Z;
     Y at 0, no turn), `fit_share`, `dim_share`, `idle_return_time`
   - `next()` / `previous()`, and `get_current_index()` for the tests
6. **`scenes/ui/hud/round_hud.gd`:** on `round_ended` it opens the show instead of the placeholder
   panel. The menu button moves into the show, still calling `go_to_menu` (which releases the pause
   and loads the menu as today).
7. **While the show runs** the root viewport's 3D is switched off (`disable_3d`), so the frozen world
   costs nothing. It comes back if the show is closed without leaving the world (tests).
8. **Docs:**
   - `CLAUDE.md` (Rounds and difficulty: the end screen)
   - `tests/README.md` (what's covered)
   - a note in the progression plan that the placeholder panel was replaced

## Tests

- **Unit (`test_sculpture_stats.gd`):**
  - parts and pieces counted, a combined object counting all its parts
  - the most common kind, with ties broken by which came first
  - the launched count
  - `get_model_volume` of a 1 m `BoxMesh` is 1 m³ and of a 2 m one is 8
  - an object's volume grows with its size cubed
  - the size is the longest side of its box as built
- **Unit (the carousel layout):**
  - clouds spaced evenly, in order
  - neighbours never overlap
  - one shared scale, with the biggest at the fit share
- **Scene (`test_sculpture.gd` additions):**
  - a Zurd's bite adds to the sculpture's `bites_taken`
  - a merge adds the bites together
- **Scene (`test_fashion_show.gd`, in `zurd_world01.tscn` with a round):**
  - two clouds formed (with `force_cloud`), then the round ends
  - the show opens with both, in the order made, and their stats match their pieces
  - both are at one scale: their stage sizes have the same ratio as their real sizes, and the
    biggest fills the fit share
  - each starts in its objects' own materials and is in the cloud material after the burst, and
    stays a cloud on the next pass
  - after a cloud's full turn the carousel brings the second to the front, then the finale, then the
    first again
  - next and previous step at once
  - with no input for `idle_return_time` it leaves for the menu, and any input restarts the wait
  - the clouds in the sky are untouched (same pieces, same materials)
  - the game stays paused, and the menu button releases it
  - with no clouds it shows the empty card
- **Updated:** `test_round.gd`'s check of "the panel and the pause" checks the show instead.

## Risks

- **Reading meshes for volume** takes a few ms per model (a GPU readback, as the cloud ridges found).
  `CloudSky` already reads every cloud model's triangles once, on a worker thread, for its ridges and
  puffs (`ModelJob`). The volume is worked out there too and kept on the mesh, so at the round's end
  it's already known. Only a model whose job hasn't finished (a cloud formed in the last second) is
  read then, a hitch of a few ms.
- **Open or messy meshes** give a wrong volume from triangles. The objects are closed models from
  the importer; a negative or zero result falls back to the object's collider box.
- **One scale for all:** with Progression the sizes run from 5 objects to 100 and more. Across, a
  120-object cloud is about 3 times a 5-object one (sizes grow with the cube root of the volume), so
  the smallest will look about a third the height of the biggest (answer 14: fine).
- **A big carousel:** with 10 clouds the ring is wide, so in the finale the camera has to pull far
  back and the small clouds get small. The finale's camera distance comes from the layout; it may
  need tuning in a playtest.
- **Drawing every cloud at once:** a stand-in is plain meshes (a few hundred objects across all
  clouds, plus puffs once burst), and the world isn't drawn meanwhile, so it should be cheaper than
  play. It will be checked with the F3 counter.
- **The puff-up undone:** the stand-in shrinks each object back by `cloud_swell` around its middle.
  An object caught mid-fuse-punch when the cloud formed may be a touch off; it isn't visible at this
  scale.
- **The projected walls:** the show draws where the ship's view was, so it fills the same screens.
  The card's placement may need a look on the real wall setup.

## Answers (2026-12-05)

1. Only clouds.
2. c: as built while posing, bursting into the cloud look before it leaves.
3. A separate stage, maybe circular.
4. No extra flavour yet.
5. Keep the stats; add Zurd bites.
6. The true volume of the objects added up.
7. Size as built; fit the screen, but keep the clouds to scale with each other.
8. Drop the object names for now.
9. 8 s each with the walks, then the summary, then repeat.
10. Both: the menu button, and back by itself after some time with no input.
11. No title card.
12. The world hidden.
13. Full slow turns.

## Follow-up answers (2026-12-05)

14. Yes: one scale, the biggest at about 60% of the screen.
15. Yes, keep the most common kind.
16. c: the carousel.
17. Yes: 3 min, back to the main menu.
18. Yes: 6 s as built, then a 2 s burst.
19. Yes: every cloud on stage in the finale.
20. Keep it simple; counting merged sculptures' bites is fine (one line where they merge).

## Second follow-up answers (2026-12-05)

21. They stay clouds: the burst happens once per cloud; later passes pose them as clouds.
22. The other clouds show dimmed at the sides and back.

Asked:

21. **The loop:** after the finale, does each cloud go back to as built so the next pass shows the
    bursts again, or do they stay clouds?
22. **The other clouds on the carousel:** show them dimmed at the sides and back, or hide them until
    the finale?

## Questions asked (first round of follow-ups)

14. **One scale:** the biggest cloud fills about 60% of the screen and every other is smaller by its
    true ratio, the same scale all show (so a 5-object cloud looks about a third the height of a
    120-object one). Is that what you meant? Or should the camera move closer for small ones, with
    the round platform (always the same real size) showing the true scale?
15. **Most common kind:** with the names dropped, keep the catalog group ("Architecture",
    "Animals", …) as a stat, or drop it too? Many objects are still in *Unsorted*.
16. **How a cloud comes and goes on the round stage:**
    - a. it rises up out of the platform's middle and sinks back into it (proposed; it suits a round
      stage)
    - b. it glides in from one side and out the other
    - c. the platform turns like a carousel, carrying one cloud off as the next comes round
17. **Going back by itself:** after 3 minutes with no input (keys, mouse, controllers)? And back to the
    main menu, not straight into a new round?
18. **The burst's timing:** within the 8 s, about 6 s as built, then a 2 s burst, then it leaves as a
    cloud? Or as built for the whole pose with the burst just as it leaves?
19. **The finale:** show every cloud on the stage together at the shared scale, in a ring around the
    platform, slowly turning, beside the totals (proposed)? Or only the totals card?
20. **Zurd bites:** bites the sculpture lost before it became a cloud, including bites on sculptures
    that merged into it; bites on an object before it joined don't count. Right?
