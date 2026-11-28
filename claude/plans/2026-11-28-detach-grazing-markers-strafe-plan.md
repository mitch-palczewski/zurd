# Detaching objects, grazing Zurds, on-screen markers and trigger strafing

Experimental EK test work, on all three tougher-Zurd branches: `tinker/pursuit-zurds` (Thieves),
`tinker/zurds-raiders` and `tinker/zurds-duelists`. Not merged into `main`. **Don't push** (user,
2026-11-28).

Status: approved 2026-11-28: yes to every proposal. Question 7 is read as the sculptures (the ones with yellow diamonds); clouds still get no marker. The user also asked for one build with main-menu buttons for the three blends, planned separately.

## Goal

1. **Objects detach over time:** fused objects slowly come off sculptures, so the yellow sculpture
   markers stop piling up.
2. **Calm Zurds graze:** Passive Zurds keep eating loose objects in the world, which slowly cleans it
   up.
3. **Markers on screen too:** a sculpture's yellow diamond floats over it even when it's on screen,
   not only at the screen's edge when it's off screen.
4. **Trigger strafing:** RT strafes right and LT strafes left.

## How it will work (proposals; see Questions)

1. **Detaching** (`MassManager`; uses its existing `request_break_off`):
   - Every `detach_interval` (proposed **20 s**), each sculpture that hasn't grown for
     `detach_settle_time` (proposed **30 s**) loses one object. It's the last one added, the one
     outermost in time.
   - The object floats off loose, as a knocked-off object does today, and becomes Zurd food.
   - A sculpture down to one object lets it go and is gone, and so is its marker.
   - Clouds never lose objects.
2. **Grazing** (`Zurd`):
   - A Passive Zurd always wants a loose object it sees, instead of deciding by its greed.
   - It only takes objects that have been loose for `graze_delay` (proposed **20 s**), so fresh
     launches aren't eaten before they can join a sculpture.
   - It feeds at its current speed (10 m/s, 3 s bites).
   - Hostile behaviour is unchanged.
3. **On-screen markers** (`ShipHud`):
   - While a sculpture is on screen, its diamond floats a little above the sculpture's middle (its
     centre of mass), at the same size and colour.
   - Off screen it stays on the edge as now.
   - The opacity by distance is unchanged: 20% close up, 100% at 400 m.
   - Clouds still get no marker.
4. **Strafing:**
   - New actions `ship_strafe_left` / `ship_strafe_right`. The standard gamepad binds them to LT / RT,
     the trigger axes, so a light pull strafes slowly.
   - Keyboard: proposed **Z / C**.
   - The flight controller adds a sideways speed, eased like the other inputs. Top speed is
     `max_strafe_speed`, proposed **25 m/s**.
   - The ship still never rolls or pitches, and strafing counts as using the controls, so it ends
     the idle float.
   - **What the triggers did before:** RT / LT stepped down through the launch objects and could be
     held to lock. Proposed: **RB steps up, LB steps down**, and holding either bumper 0.8 s still
     locks and unlocks. On the keyboard, J / L are unchanged.
   - The Controller Setup screen asks for strafe left and right too.

## Applying it to all three branches

- **Build on Thieves first:** build and test it on `tinker/pursuit-zurds` first, one commit per
  item.
- **Copy to the others:** cherry-pick the same commits onto `tinker/zurds-raiders` and
  `tinker/zurds-duelists`, resolving any conflicts in `zurd.gd`.
- **Each branch:** the full test suite runs there, then a new build: `ek-test`, `ek-raiders`,
  `ek-duelists`.
- **Docs:** `claude/ek_test_branch.md` and `claude/ek_test_controls.md` get updated on each branch.

## Files

- `scenes/sculpture/mass_manager.gd`, `sculpture_mass.gd` (detach timing)
- `scenes/characters/enemy/zurd.gd` (grazing)
- `scenes/ui/hud/ship_hud.gd` (on-screen markers)
- `scripts/input/controller_profile.gd`
- `project.godot` (the new keyboard actions)
- `scenes/characters/player/player_flight_controller.gd`
- Controller Setup, if it lists actions itself
- the docs

## Tests

- **Detaching:** an unchanged sculpture loses one object per interval; a growing one doesn't; a
  two-object sculpture ends with both loose and no sculpture; a cloud keeps all its objects.
- **Grazing:** a calm Zurd with no greed eats a loose object that has been loose past the delay,
  but leaves a fresh launch alone until then.
- **Markers:** a sculpture on screen gets a marker above it; one off screen still gets an edge
  marker; a cloud gets none.
- **Strafing:**
  - holding strafe right moves the ship to its right without turning it
  - the profile binds RT / LT to strafe and RB / LB to next / previous
  - the launch-station tests use the bumpers
- **Suite:** the full suite on each branch.

## Risks

- **Faster cleanup than intended:** grazing plus detaching may clean the world faster than intended,
  and sculptures players are building could feel "stolen". The settle time and graze delay are the
  knobs.
- **Learned controller layouts:** a standard gamepad layout learned earlier overrides the new
  bindings, so the docs say to press *Reset to default*.

## Questions (answered 2026-11-28: yes to all)

**Detaching**
1. Should every sculpture lose one object every 20 s once it has been unchanged for 30 s? Or did you
   mean something else, such as loose objects despawning?
2. Which object goes: the last one added, or a random one?
3. Should detaching speed up when there are many sculptures, or stay the same rate everywhere?

**Grazing**
4. Should calm Zurds eat every loose object they see, rather than by greed?
5. Should fresh launches be safe for 20 s so they can still join a sculpture?
6. Should calm Zurds also nibble sculptures, or only loose objects?

**Markers**
7. You wrote "the local origin of the cloud". Do you mean the sculptures, the ones with yellow
   diamonds now, or formed clouds too, which today get no marker?
8. Over its middle: a diamond floating a little above the sculpture's centre?

**Strafing**
9. Strafe speed of 25 m/s at a full trigger pull? The ship's top forward speed is 70.
10. Keyboard keys Z (left) and C (right)?
11. With the triggers taken, should RB step up and LB step down, with holding either bumper still
    locking?

## Outcome (2026-11-28)

- **Kept:** all four changes are in the final EK build on `tinker/pursuit-zurds`.
