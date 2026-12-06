# Wounded Zurds lose detail with each swat (option 1: forced LODs)

Branch `eben/tinker` (local only, never pushed).

## Context

The user asked whether a Zurd's head could lose fidelity (polygons) as it takes swats, and chose
**option 1**: force the head's automatically generated lower-detail versions (LODs) with each swat.
**Option 2**, hand-made decimated heads swapped per swat, comes later if the behaviour feels right.

With the 3-swat dispatch (plan 2026-12-05-dispatch-and-respawn), a Zurd shows:
- whole at 0 swats
- coarser after 1
- crude after 2
- crudest while it drifts off, dispatched

**Why this is cheap:**
- The head mesh (`assets/models/characters/Zurd_01.glb`) is imported with
  `meshes/generate_lods=true`.
- The importer saves the mesh as-is to `assets/meshes/Zurd_01.res` (`glb_post_importer.gd`,
  `_export_shared_meshes`), and the `.res` carries a `lods` entry per surface.
- Godot picks a LOD by on-screen size times the node's `GeometryInstance3D.lod_bias` (default 1). A
  lower bias forces coarser LODs even up close.
- Setting `lod_bias` on each Zurd's own `body_mesh` (`ZurdMesh`) needs no new art and no mesh copies.
  It also makes wounded Zurds cheaper to draw.

## Changes

1. **`scenes/characters/enemy/zurd.gd`:**
   - **Setting:** a new export in the *Look* group, `wound_lod_bias: PackedFloat32Array =
     [1.0, 0.2, 0.05, 0.01]`. It's the head's `lod_bias` by swats taken: 0, 1, 2, then dispatched.
     Past the end the last value holds.
   - **Applying it:** a new `_update_wounds()` sets `body_mesh.lod_bias` from `swats`. It's called in
     `_ready` (whole) and in `take_swat`, alongside `_update_health_bar()`.
   - **Dispatched:** `dispatch()` gets the last value too, so it drifts off at its crudest.
   - **Cloud blast:** `expel()` from a blast doesn't change it; a Zurd keeps whatever wounds it has.
   - **No healing:** wounds never heal. Swats only ever go up.
2. **Docs:**
   - Add a line to `.claude/zurd-spawning-and-dispatch.md` (private).
   - The plan goes in `claude/plans/2026-12-06-wounded-zurd-lods-plan.md`, with a plan-log copy and index
     row.

## Tests

In `tests/scene/test_zurds.gd`:
- **Detail falls with swats:** a fresh Zurd's head has `lod_bias` 1. Each swat lowers it to the next
  `wound_lod_bias` step. Dispatched, it's at the last step.
- **Each Zurd its own:** another Zurd beside it stays at 1, because the bias is per Zurd, not on the
  shared mesh.
- **The head has LODs to fall to:** `assets/meshes/Zurd_01.res` loaded, with at least one surface's
  `lods` not empty (read from the mesh's `_surfaces` property, which works headless).
  - If this fails, the mesh has no LODs and the bias does nothing. See Risks.

The full suite must pass.

## Verification

1. Run `git status`: the tree should be clean.
2. Run the full suite.
3. Commit, build `eben-tinker` and launch.
4. In EK Test, fly close to a Zurd, swat it once, then again: the head should look visibly blockier
   each time. The third swat sends it drifting off at its crudest.
5. Tune `wound_lod_bias` if the steps are too subtle or too harsh. The values are guesses until seen.

## Risks

- **Steps not in our control:** the LODs are whatever Godot generated (each about half the triangles of
  the last). The steps can't be shaped exactly. If they don't read well, that's the case for option 2
  (hand-made heads).
- **Distance still matters a little:** far away the head is already at a coarse LOD, so wounds show
  most up close. That's where you'd be swatting anyway.
- **If the saved mesh has no LODs** (the test above catches this): instead generate them once at
  runtime with `ImporterMesh.generate_lods()` on a copy shared by all Zurds, or reimport the head. That
  would be a small addition to this plan, and I'd check with you first.
- **Shadows:** they use their own LOD choice, so a wounded head's shadow may stay detailed. That's
  barely visible.

## Playtest change (2026-12-06)

- The jump from swat 2 to the dispatched stage (0.05 to 0.01) was too harsh.
- Dispatching now takes **5 swats** (`dispatch_swats`).
- `wound_lod_bias` is now `[1.0, 0.5, 0.25, 0.12, 0.06, 0.03]`: one step per swat, each about half the
  last, so the decline is even.
- The test checks that no step is more than 2.5 times harsher than the one before.

## Revision 2 (2026-12-06): pick the head's detail level directly, one visible step per swat

**Playtest:** each swat should visibly cost a little detail. The `lod_bias` approach can't do that:
- **The head's simpler versions:** `Zurd_01.res` has about 50k triangles and 10 simpler versions
  (LODs), each about half the last.
- **What the bias does:** it only moves the distance at which Godot switches versions.
- **The result:** up close the first halvings are invisible, switches land on some swats and not on
  others, and distance still decides most of it.

**Change:**
1. **Build the heads:** `zurd.gd` builds one head mesh per wound level from the head's own LOD index
   lists, using that level's triangles as a plain mesh with the same vertices and material.
   - This is done once and cached in a static, so every Zurd shares the meshes and nothing is duplicated
     per Zurd.
   - Each new mesh has no LODs of its own, so distance no longer changes it.
2. **Choose the level per swat:** a new export, `wound_lods: PackedInt32Array`, gives the head LOD for
   each swat count (0 swats to dispatched). Its starting guess, `[0, 5, 6, 7, 8, 9]`, means:
   - **Swats 0 to 4:** whole, then each swat halves the triangles once (about 1.5k down to about 200).
   - **Dispatched:** the crudest head, as it drifts off.
   - Values past the head's LOD count clamp to its last LOD.
3. **Swap the mesh:** `_update_wounds()` swaps `body_mesh.mesh` to that level's head. `wound_lod_bias`
   and the `lod_bias` code are removed. If a mesh has no LODs, the head stays whole, with a warning.
4. **Check sizing and colour:** sizing (`set_size`) and the colour overlay must still work with a
   swapped mesh. The colour overlay is on the node, so it should. `set_size` is checked while building.

**Tests (in `test_zurds.gd`):**
- Each swat gives the head strictly fewer triangles than the swat before, down to dispatched.
- A Zurd beside it keeps the whole head.
- Two Zurds at the same swat count share one mesh.

**Risks:**
- **The first step is a guess:** whole to LOD 5 is a 32× cut, but at about 1.5k triangles it may look
  only slightly rougher. That's the point of making `wound_lods` easy to tune after playtesting.
- **Shading on the crudest heads:** the generated LODs keep the original normals, so the crudest heads
  may shade smoothly over big flat faces rather than look faceted.
