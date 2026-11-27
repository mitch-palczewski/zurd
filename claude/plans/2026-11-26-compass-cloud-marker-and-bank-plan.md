# Compass, active-sculpture markers and ship bank: plan

Experimental EK test build (`tinker/pursuit-zurds`), not merged into `main`. **Status: draft, waiting
built 2026-11-26.** Approved after all questions were answered.

**As built:**
- **Merged sculptures:** a merged sculpture keeps the launched mark if either part had it.
- **Combined loose objects:** a loose object that combines with a launched one counts as launched.
- **Broken-off objects:** an object broken off a sculpture comes back as a fresh copy, so it no longer
  counts as launched.
- **Bank pivot:** the bank turns the interior around the cockpit's origin, at eye height.
- **Bank tuning (playtest, 2026-11-26):** 45° was too dramatic, so it's now 15° at full turn, easing
  over 0.6 s instead of 0.4 s.
- **Playtest, 2026-11-27:**
  - **Bank:** still too dramatic, now 10°.
  - **N:** a little more opaque than the arc (60% against the arc's 20%).
  - **Arc break:** the arc breaks around the N, 8 px clear on each side at 1080p, so the line no longer
    runs through the letter.

This plan covers only what was asked on 2026-11-26. It adds no look, rules or extra indicators of its
own. Every look choice not given yet is a question below.

## Goal

1. **Compass:** an "N" marks north. It rides along an ellipse that hugs the top of the view, in white at
   50% opacity.
2. **Active-sculpture markers:** a small yellow diamond shows where each sculpture still being built is.
   - **Which ones:** a "sculpture" means two or more objects stuck together. The code calls these
     `SculptureMass`es; it calls them clouds only once they reach 100%.
   - **Lifetime:** it stays until Zurds eat it or pick it apart.
   - **Placement:** the marker hugs the edge of the frame.
   - **Opacity:** it changes with distance. Closer is more see-through, farther is more opaque.
3. **Ship bank:** turning left or right banks the ship slightly, for a sense of physical movement. There
   is still no free camera.

## What exists

- `scenes/characters/player/player_ship.tscn`:
  - `PlayerShip` holds `Cockpit`, which holds `Interior` (`ShipBottom`, `StationPreview`) and
    `Camera3D`.
  - The camera is a child of the cockpit, so whatever tilts the cockpit tilts the view.
- `scenes/characters/player/player_flight_controller.gd`:
  - It turns the ship only around global Y, so the view never pitches or rolls. That's a rule from the
    team's Ship-Controls design, followed for the projected walls.
  - It has an eased turn amount, `_turn`, from -1 to 1. It moves the cockpit up and down for the hover
    bob.
- `scenes/sculpture/sculpture_mass.gd`:
  - Every mass joins the group `sculpture_masses`.
  - A mass is freed when it's eaten or broken down to one object.
  - It has a cloud state once formed: clouds rise into the sky.
- **HUD:** the only HUD today is the Zurd testing list (`scenes/ui/hud/`) and the frame-rate counter.

## Proposed approach (pending answers)

- **New scene** `scenes/ui/hud/ship_hud.tscn`: a `CanvasLayer` with a `Control` that draws the compass
  and the markers in `_draw()`.
  - It's added under the ship, so every world gets it.
  - It reads the ship's camera to place things.
- **Compass:**
  - The ship's heading sets where the "N" sits on the ellipse.
  - The ellipse's width, height and position are exports.
- **Markers:**
  - Each frame, every `SculptureMass` that isn't a cloud is projected through the camera.
  - The marker is clamped to the edge of the frame.
  - Opacity is mapped from distance between two exported distances.
- **Bank:**
  - Roll a node by `_turn` × a small exported angle, eased.
  - Which node rolls depends on question 13.

## Questions

**Compass**

1. Which way is north? I'd use world −Z, the direction the ship faces when a world starts. Or should it
   be a hand-placed marker per world?
2. "Hugs the top face of the camera view": should the ellipse's top edge run just inside the top of the
   screen, with the N sliding along its upper arc as the ship turns? Or is it the ellipse's lower arc,
   curving down from the top corners?
3. Is the ellipse itself drawn (a faint line), or is only the N shown?
4. How wide is the arc? For example, does the N reach the screen's corners when north is 90° to the side?
5. When north is behind the ship, does the N hide, or stop at the end of the arc?
6. Size and font of the N: is the game's default font at a size you pick by eye OK for now?

**Active-sculpture markers**

7. One marker per sculpture (every unfinished sculpture in the world), or one marker for a single
   "active" sculpture? If one, which: the one you last added to, or the nearest?
8. When the sculpture is on screen, does the marker sit over it, or show only while it's off screen,
   on the edge?
9. Opacity distances: fully see-through at what distance, and fully opaque from what distance? I'd
   start at 30 m and 400 m, with a lowest opacity above 0 so a near marker doesn't vanish. Or should near
   ones vanish completely?
10. Do sculptures made only by Zurds or by objects drifting together count, or only ones holding an
    object you launched?
11. Once a sculpture becomes a cloud and rises, its marker goes away. Right?
12. Size: is about 12–16 px across OK to start?

**Ship bank**

13. The camera rides in the cockpit, and the team's rule is that the view never rolls (for the projected
    walls). Which of these do you want?
    1. **The view rolls a little,** a few degrees: the strongest feel, but it breaks that rule on this
       branch.
    2. **Only the cockpit interior banks** (the ship's bottom and the pedestal) while the camera stays
       level: the rule holds, and the feel comes from the visible floor tilting.
    3. **The view sways sideways** a little in the turn, with no roll.
14. How much bank at full turn? I'd start at 4° for option 1 or 8° for option 2, eased in and out over
    about 0.4 s.
15. Bank only from your turning, or also from the idle float camera's slow turns?

## Answers (2026-11-26)

**Compass**

1. **North:** the direction the ship faces when it spawns.
2. **Arc:** the lower arc of the ellipse, curving down from the top corners.
3. **Ellipse:** drawn as a faint line. The N moves along it with the ship's heading.
4. **Size:** the arc spans 70% of the screen's width along the top. It's thin and hugging, and covers as
   little of the view as possible: a minimal, collapsed HUD style.
5. **North behind:** the N becomes fainter (lower opacity).
6. **Font:** the default font at a size picked by eye.

**Sculpture markers**

7. **Which:** every sculpture gets one.
8. **When shown:** only while the sculpture is off screen, for now.
9. **Opacity:** a marker never vanishes completely. It goes away only when Zurds eat the sculpture.
10. **What counts:** only sculptures holding an object you launched. Today a mass doesn't remember that
    (the launched flag is on the loose object only), so the mass will record it when a launched object
    fuses or combines into it, and keep it through merges.
11. **Clouds:** the marker goes away when the sculpture becomes a cloud.
12. **Size:** about 12–16 px.

**Ship bank**

13. **What banks:** option 2, only the cockpit interior (the ship's bottom and the pedestal). The camera
    stays level.
14. **Amount:** gradual, following the turn input, up to 45° at full turn.
15. **When:** only from your turning, never in idle float.

## Follow-up questions

16. **What the arc maps to:** which turn takes the N from the middle of the arc to one end? I'd use 90°.
    North straight ahead puts the N in the middle, and north 90° to either side puts it at that end.
17. **North behind:** past 90°, should the N stay at the arc's end and fade, down to about 15% when north
    is straight behind? Or keep travelling and wrap around?
18. **Marker distances:** I'd use 20% opacity at 30 m or closer, rising to 100% at 400 m or farther.
    Should I use those numbers?
19. **Losing its launched objects:** if Zurds eat every launched object out of a sculpture but some
    other objects remain, does it keep its marker? I'd keep it, since you started it.
20. **Bank direction:** a turning ship leans into the turn, so turning left lowers the left side. Is
    that right?
21. **Ship bottom glow:** the bank tilts the ship's bottom, and the stamina lockout glow stays on it. Is
    that OK?

**Follow-up answers (2026-11-26):** all six as proposed.

16. **Arc range:** the arc covers 90° to each side.
17. **North behind:** past 90° the N stays at the arc's end and fades, down to 15% when north is straight
    behind.
18. **Marker opacity:** 20% at 30 m or closer, rising to 100% at 400 m or farther.
19. **Losing launched objects:** a sculpture keeps its marker even after its launched objects are eaten.
20. **Bank direction:** the ship leans into the turn.
21. **Ship bottom glow:** the bank tilts the ship's bottom, and the lockout glow stays on it.

## Files to touch

- **New:** `scenes/ui/hud/ship_hud.tscn` and `ship_hud.gd`.
- `scenes/characters/player/player_ship.tscn`: add the HUD.
- `scenes/characters/player/player_flight_controller.gd`: the bank.
- **Tests:**
  - **New `tests/scene/test_ship_hud.gd`:**
    - the N's position follows the ship's heading
    - a marker shows per unfinished sculpture and goes when the sculpture is freed or becomes a cloud
    - marker opacity rises with distance
    - an off-screen marker stays inside the frame
  - **Bank tests:**
    - turning banks the chosen node to the chosen side
    - it eases back to level when the turn ends
    - with options 2 or 3, the camera never rolls

## Risks

- **Projected walls:** a rolling view (option 13.1) may feel wrong on the three walls.
- **Clutter:** many sculptures could mean many diamonds. That's why question 7 asks one or all.

## Verification

1. Run the full test suite in `zurd-build`.
2. Build `ek-test`.
3. Launch it and check by eye:
   - the N tracks as you turn
   - the diamonds follow sculptures and fade as you get close
   - the ship banks in turns
