# New controls, tighter sculptures, tougher combined objects, sculpture glow

Experimental EK test build (`tinker/pursuit-zurds`), not merged into `main`. **Status: built 2026-11-27, then mostly reverted the same day.** Only the 8BitDo remapping (part 1)
and its doc stay. A playtest found the glow and the 10% closeness changed the physics too much, so
parts 2–4 (closeness, combined toughness, glow) were taken out, with their tests. The sculpture code is
back to how it was before this plan. The break-off fix described below went with it, since it only
existed for the closeness.

**As built:**
- **Break-off after growth:** pulling objects closer made neighbours overlap from the start, so a piece
  that later grew never counted as pushing into them newly, and swallowed them instead of knocking them
  off.
  - **The fix:** each fused pair now remembers the overlap the pull gave it
    (`MassPiece.set_fuse_overlap` / `get_fuse_overlap`).
  - **Growth break-off** counts only overlap beyond that, so the existing rule behaves as before.
  - **Rejected:** counting all growth overlap made two-object sculptures fall apart on every combine.
- **`ek_test_branch.md`** also got the HUD and bank lines from 2026-11-26.

**Before building:**
- Copy this plan into `claude/plans/2026-11-27-controls-closeness-toughness-glow-plan.md`.
- Copy it into `.claude/plan-log/`, with an index line.
- Check `git status` is clean.

## Context

Four playtest changes asked for on 2026-11-27:
1. **New face-button layout** on the 8BitDo arcade stick, and the controls doc updated for the
   collaborator.
2. **Tighter sculptures:** objects sit 10% closer when they stick.
3. **Tougher combined objects:** objects made of several matching objects combined are 15% harder for
   Zurds to bite apart.
4. **Sculpture glow:** a soft white glow unifies each sculpture and makes it visible from farther away.

Decisions from the user:
- **Button names:** these are the letters printed on the stick. Its two rows are `X Y RB LB` (top) and
  `A B RT LT` (bottom). These are Xbox letters, which match Godot's button names and the existing RB/LB
  station bindings.
- **Closeness:** the joining object moves 10% closer (centre to centre) to the object it touched.
- **Glow shape:** one soft halo around the whole sculpture.
- **Tougher:** a bite off a combined object takes 15% longer.

## 1. Controls

**Code:** in `scripts/input/controller_profile.gd`, change `create_built_in()` → `standard_bindings`:

| Action | Old | New |
|---|---|---|
| `ship_launch` | X | **B** (`JOY_BUTTON_B`) |
| `ship_swat_ahead` | A | **Y** (`JOY_BUTTON_Y`) |
| `ship_rise` | Y | **X** (`JOY_BUTTON_X`) |
| `ship_sink` | B | **A** (`JOY_BUTTON_A`) |

The stick, the D-pad, RB/RT (previous) and LB/LT (next) are unchanged. Station fire stays unbound.

**Docs** (`claude/ek_test_controls.md`):
- Update the gamepad column.
- Add a small diagram of the stick's two rows.
- Replace the "named by position" note: the letters are the ones printed on the 8BitDo arcade stick, the
  same as Godot's names.
- Add a note that a standard gamepad layout learned earlier on a computer (saved in
  `controller_config.json`) overrides the new one. Press Reset on the Controller Setup screen to get it.
- In `claude/ek_test_branch.md`, update the one-line controls mention.

## 2. Tighter sculptures (`scenes/sculpture/mass_manager.gd`)

- **New tunable:** `@export_range(0, 0.5) var fuse_closeness: float = 0.1`.
- **In `_fuse()`:**
  - Before `mass.add_piece(body)`, move `body.global_position` toward the touched piece's
    `get_center()` (else the first neighbour) by `fuse_closeness ×` the gap between their centres.
  - The first object of a new mass doesn't move (`_start_mass`'s first fuse). The second one moves
    toward it.
  - The overlap is safe: fused shapes all belong to one body, so they don't collide with each other.
- **Unchanged:**
  - Combining (an object grows in place).
  - Merging two masses (they keep their places).
  - Growth break-off, which only counts overlap that is new since growing.

## 3. Tougher combined objects (`scenes/characters/enemy/zurd_mouth_component.gd`)

- **New tunable:** `@export var combined_toughness: float = 1.15`.
- **The bite completes** at `eat_duration × combined_toughness` when the target is a `MassPiece` whose
  `parts.count() > 1`, else at `eat_duration`.
- **Applies to** every bite (Hostile, Passive nibble). The eating speed still scales it.
- **Loose and thrown objects** (`catch_object`) are unchanged.

## 4. Sculpture glow

- **New `scenes/sculpture/sculpture_glow.gd`** (`SculptureGlow`, a `MeshInstance3D`), with
  `assets/shaders/sculpture_glow.gdshader`. `SculptureMass._ready()` creates it in code, as it does the
  debug label.
- **Shape:**
  - A sphere mesh scaled into an ellipsoid around every piece. It uses the mass-local bounds of the
    pieces' boxes (`MassPiece.get_boxes`), plus a `padding` (25%, at least 1 m).
  - It's recomputed every frame from the current pieces, so it follows growth, eating and merges.
- **Look:**
  - The shader is unshaded, alpha-blended, culls back faces and doesn't write depth.
  - Its alpha is `opacity × pow(dot(normal, view), feather)`: strongest in the middle, fading to nothing
    at the edge.
  - The colour is #FFFFFF.
- **Pulse:**
  - Opacity eases 0.12 → 0.20 → 0.12 as a sine.
  - `pulse_time` is 6 s per cycle ("very slowly"). Each sculpture starts at its own phase.
- **Shown** whenever the mass exists: a mass always holds at least 2 objects, and drops to loose objects
  below that. It's hidden once `is_cloud` (the cloud look takes over), and freed with the mass.
- **Tunables** on `SculptureGlow`: `min_opacity` 0.12, `max_opacity` 0.20, `pulse_time` 6, `padding`,
  `feather`.
- **Cost:** one transparent sphere per sculpture.

## Tests (`tests/`)

**Controls:**
- `unit/test_controller_profile.gd`: the four new bindings (B launches, Y swats, X rises, A sinks).
- `unit/test_controllers.gd`: launch-button checks use B, not X.
- `scene/test_zurd_swat_and_head.gd`: Y swats on the standard gamepad.

**New `scene/test_sculpture_closeness_and_glow.gd`:**
- **Closeness:**
  - an object fusing on ends up about 10% closer (centre to centre) to the piece it touched
  - a combine doesn't move anything
- **Glow:**
  - a new sculpture has a visible glow whose bounds hold every piece
  - its opacity stays within 0.12–0.20 and changes over time
  - it hides when the sculpture becomes a cloud

**Toughness** (new `scene/test_combined_toughness.gd`, or added to an existing mouth test):
- a bite off a combined fused object takes about 15% longer than off a single one
- a single object's bite is unchanged

**Existing tests:** run the full suite. Fix any that assumed fused objects keep their exact position,
then record them in this plan.

## Verification

1. Copy the changes into `src\zurd-build`, `--import`, and run the full suite. Expect `RESULT: PASS`;
   the two known flaky tests pass on a rerun.
2. Commit and build `ek-test` only when the user asks. Don't push.
3. Launch the build and check by eye:
   - **Controls:** B launches, Y swats, X rises and A sinks. On the Controller Setup screen, check each
     button lights the expected control.
   - **Sculptures:** they look slightly tighter.
   - **Glow:** a soft white glow pulses slowly around each sculpture and disappears when it becomes a
     cloud.
   - **Toughness:** Zurds take a little longer on combined objects.

## Risks

- **Stick mode:** if the stick is in a mode that swaps A/B and X/Y, the buttons come out swapped. The
  Controller Setup screen shows it at once, and the fix is to swap two lines.
- **Glow over objects:** the glow draws over the sculpture's own objects. At 12–20% that should read as
  "unified", but if it washes out the objects, the feather or opacity is a tunable.
- **Distance:** the glow is world-sized, so very far sculptures stay small on screen. The edge markers
  already cover off-screen ones.
