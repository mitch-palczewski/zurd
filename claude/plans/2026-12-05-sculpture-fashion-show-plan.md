# Sculpture fashion show: the end-of-round screen

Branch `mitch/iteration-01`. Builds on the progression mode
([2026-12-05-progression-mode-plan.md](2026-12-05-progression-mode-plan.md)), whose game-over panel
was a placeholder until this.

Status: draft, waiting for review (questions below).

## Goal

When the round's clock runs out, the players get a **fashion show of the sculptures they made**:

- each sculpture comes on stage in turn
- it turns slowly about its X and Z axes
- a card beside it gives its stats: size, volume, number of objects, its most common object, and a
  few more
- the show moves on to the next sculpture by itself, and can be stepped through by hand
- a button goes back to the main menu, as the placeholder panel's does today

## How it will behave (proposed; see the questions)

1. **Time's up.** The clock hits 0 and the game freezes, as today. A title shows for about 2 s:
   "Time's up: 6 clouds". The stats are worked out during this title.
2. **The stage.** The show replaces the world on screen. It's a small 3D stage of its own with a dark
   backdrop, a soft floor glow, a key light and a spotlight. It's separate from the frozen world, so
   no Zurds, sky canopy or ship get in the way, and the world isn't drawn meanwhile (this saves the
   GPU time).
3. **One sculpture at a time,** in the order they were made:
   - **walk in:** it glides in from the side over about 1.5 s and slows to the middle of the stage
   - **pose:** it stays there for `pose_time` (8 s), turning about its X axis (one turn in about
     24 s) and its Z axis (one turn in about 37 s), so it never repeats exactly and shows every side
     over time. It turns around its own middle.
   - **walk out:** it glides off the other side as the next one comes in
   - **fit:** each sculpture is scaled to fill about 60% of the screen's height, whatever its size.
     Its real size is in its stats.
4. **The stats card** beside the sculpture:
   - "Cloud 3 of 6", plus its shape if it had one ("L", "pyramid")
   - **objects:** its parts ("42 objects"; a combined object counts all its parts)
   - **size:** its longest extent as it was built (before it grew in the sky), e.g. "12.4 m across"
   - **volume:** the total volume of its objects in m³
   - **most common object:** "Arch 01 ×9"
   - **most common kind:** the catalog group ("Architecture")
   - **made at:** how far into the round it formed ("4:12")
   - **target hits:** how many times its ring was hit
   - **launched by you:** how many of its objects the players launched (the rest were strays)
5. **The finale.** After the last sculpture, a summary card: clouds made, total objects, total volume,
   the biggest cloud, the round length. Then the show starts again from the first sculpture, until
   someone leaves.
6. **No clouds.** A card says "No clouds this time" (with the biggest unfinished sculpture, if
   question 1 says so), and the menu button.
7. **Controls,** read as input actions only, like the rest of the game:
   - `launch_station_prev` / `launch_station_next` (J / L, LB / RB) step back and forward at once
   - the *Main menu* button stays on screen and has focus, so Space / Enter or a controller's accept
     button presses it

## Look

A placeholder look, like the rest of the HUD, but built as a scene so the lights, backdrop and card
can be tuned in the editor. The sculptures are shown **as they were built** (question 2): each
object in its own colours, not the white cloud look.

## Changes

1. **New `scripts/sculpture/sculpture_stats.gd`** (`SculptureStats`, a plain class, unit-tested).
   Made from a sculpture's pieces at the round's end; holds the numbers above:
   - parts and pieces
   - the box around it (size)
   - volume
   - the most common object and kind
   - target hits and shape
   - launched count
   - when it formed

   Static helpers:
   - `get_model_volume(mesh)`: the mesh's volume from its triangles, kept as meta on the mesh like
     the cloud ridges, so each model is read once. An object's volume is that times its size cubed.
     `volume_from_surfaces(surfaces)` does the sum, so `CloudSky`'s worker can call it too.
   - `get_object_name(scene_path)`: "BT_07_rigid.tscn" → "BT 07" (question 8).
2. **`scenes/sculpture/cloud_sky.gd`:** its `ModelJob` also works out the model's volume and keeps
   it on the mesh with the ridges and puff table.
3. **`scenes/world/round_keeper.gd`:** keeps each cloud and the round time it formed at, in order
   (`get_clouds()`). It already counts them on `cloud_formed`.
4. **New `scenes/ui/fashion_show/fashion_show.tscn` + `fashion_show.gd`** (`FashionShow`):
   - a `CanvasLayer` holding a `SubViewportContainer` (the stage, a `SubViewport` with its own 3D
     world: camera, lights, backdrop, `WorldEnvironment`) and the 2D card, title and menu button
   - runs while the game is paused (`PROCESS_MODE_ALWAYS`)
   - **a model per sculpture:** for each cloud it builds a stand-in from plain `MeshInstance3D`s
     with the same meshes and the objects' own materials, placed as they sit in the cloud body
     around its middle. It copies only the meshes, leaving out the cloud's puffs, ridges and wisps,
     and the cloud itself is never touched.
   - tunables: `pose_time`, `walk_time`, `turn_periods` (X, Y, Z; Y at 0, so no turn), `fit_share`,
     `title_time`
   - `next()` / `previous()`, and `get_current_index()` for the tests
5. **`scenes/ui/hud/round_hud.gd`:** on `round_ended` it opens the show instead of the placeholder
   panel. The menu button moves into the show, still calling `go_to_menu` (which releases the pause
   and loads the menu as today).
6. **While the show runs** the root viewport's 3D is switched off (`disable_3d`), so the frozen world
   costs nothing. It comes back if the show is closed without leaving the world (tests).
7. **Docs:**
   - `CLAUDE.md` (Rounds and difficulty: the end screen)
   - `tests/README.md` (what's covered)
   - a note in the progression plan that the placeholder panel was replaced

## Tests

- **Unit (`test_sculpture_stats.gd`):**
  - parts and pieces counted, a combined object counting all its parts
  - the most common object and kind, with ties broken by which came first
  - the launched count
  - `get_model_volume` of a 1 m `BoxMesh` is 1 m³ and of a 2 m one is 8
  - an object's volume grows with its size cubed
  - the size is the longest side of its box
- **Scene (`test_fashion_show.gd`, in `zurd_world01.tscn` with a round):**
  - two clouds formed (with `force_cloud`), then the round ends
  - the show opens with both, in the order made, and their stats match their pieces
  - after `pose_time` and `walk_time` it's on the second, then the finale, then the first again
  - next and previous step at once
  - the clouds in the sky are untouched (same pieces, same materials)
  - the game stays paused, and the menu button releases it
  - with no clouds it shows the empty card
- **Updated:** `test_round.gd`'s check of "the panel and the pause" checks the show instead.

## Risks

- **Reading meshes for volume** takes a few ms per model (a GPU readback, as the cloud ridges found).
  `CloudSky` already reads every cloud model's triangles once, on a worker thread, for its ridges and
  puffs (`ModelJob`). The volume is worked out there too and kept on the mesh, so at the round's end
  it's already known. Only a model whose job hasn't finished (a cloud formed in the last second) is
  read then, a hitch of a few ms behind the title.
- **Open or messy meshes** give a wrong volume from triangles. The objects are closed models from
  the importer; a negative or zero result falls back to the object's collider box.
- **Very different sizes** (a 5-object cloud and a 120-object one) look the same size on stage after
  fitting. The size stat says which is bigger; question 7 offers keeping them to scale instead.
- **The projected walls:** the show draws where the ship's view was, so it fills the same screens.
  The card's placement may need a look on the real wall setup.

## Questions

### What's shown

1. **Which sculptures:** only the clouds (proposed)? Or also unfinished sculptures after them
   (marked "unfinished"), and if so, all of them or only those of at least 5 objects? With no
   clouds, should the biggest unfinished one walk anyway?
2. **Their look:**
   - a. as built: each object in its own colours (proposed; clouds all look white, so they'd look
     alike on stage)
   - b. the cloud look (white, ridges, puffs)
   - c. as built while it poses, bursting into its cloud look just before it walks off
3. **Where:** a separate stage (proposed), or fly a camera through the sky from cloud to cloud where
   they really are (more spectacle, but they're 6× size, far apart and lit by the world's sun)?
4. **Fashion-show flavour:** the proposal is a glide in and out from the side, a spotlight and a dark
   backdrop. Any of these too?
   - camera-flash pops as each arrives
   - a runway floor it travels along toward the camera
   - a generated name per cloud ("The Leaning Arch"), or names the players type in
   - applause or music (there's no audio system yet)

### Stats

5. **The stat list** (section 4 above): keep, drop or add any? Other ideas: the biggest combined
   object in it, its weight, how many Zurd bites it lost, the time it took from first object to
   cloud.
6. **Volume:** the true volume of its objects added up (proposed), or the volume of the box around
   the whole sculpture (bigger, includes the gaps)?
7. **Size and scale:**
   - size as built ("12.4 m across", proposed), or its size in the sky (6× that)?
   - fit every sculpture to the screen (proposed), or keep them to scale with each other so a small
     one looks small?
8. **Object names:** the catalog only has file names ("BT_07", "Arch_01"). Show those tidied ("BT 07")
   for now, or add a *display name* to each catalog entry for the team to fill in (the entry falls
   back to the file name while it's empty)?

### Flow

9. **Timing:** 8 s posing and 1.5 s walking each (a 6-cloud show is about a minute), then the finale
   card and back to the first? Or play once and stop on the finale?
10. **Going back to the menu:** only by the button (proposed), or also by itself after some minutes
    with no input, for when a group walks away from the installation?
11. **The title:** a short "Time's up: 6 clouds" first (proposed), or straight into the show?
12. **The frozen world:** hidden and not drawn while the show runs (proposed), or kept faintly
    visible behind the stage?
13. **The turn:** about X and Z at different slow speeds (about 24 s and 37 s a turn) so every side
    shows over time, with a Y turn available as a tunable but off. Is that the motion you meant, or
    did you mean a tilt back and forth rather than full turns?
