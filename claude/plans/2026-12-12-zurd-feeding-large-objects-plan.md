# Zurds feeding on large objects: no clipping, a red "under threat" flash, large ones first

Branch `EK_Test_Rogue` (local only). Status: **built** (2026-12-12).

## Answers (2026-12-12)

1. **The clipping fix is right.** Built more simply than proposed: the mouth starts eating the moment it touches the object, so the Zurd now holds its mouth where it first touched (kept in the object's own space, scaled with its size: `ZurdMouthComponent.get_hold_point`), instead of pulling it to the middle. That is the real surface whatever the shape, with no bounding-box guess.
2. **Red only while the bite is under way:** `EventBus.bite_started` / `bite_stopped` from the mouth; `SculptureFx` pulses the object (`bite_color`, `bite_pulse_rate` 4 a second, down to `bite_pulse_min`).
3. **Just the piece being eaten** on a sculpture.
4. **All Zurds** prefer large objects: calm grazing, Hostile Grazers, Shadows and Pursuit Zurds.
5. (Unsure what was meant; my default:) a Zurd biting a sculpture prefers its grown pieces by the same rule.
6. **80%** (`Zurd.large_first_chance`), rolled for each new meal and kept until that target is gone.
7. **No more than twice as far** as the nearest candidate (`ZurdSightComponent.large_reach` 2, `large_min_parts` 2).

Tests (`tests/scene/test_zurds.gd`): `test_a_zurd_bites_a_large_object_from_its_surface_while_it_pulses_red` (it fails with the old hold: the mouth reached the middle, 1.02 m deep), `test_the_red_pulse_stops_when_a_bite_is_interrupted`, `test_zurds_prefer_large_objects_within_twice_the_distance`.
## Request

> "regarding 'large objects' meaning objects that made up of multiples of the same launched object
> and essentially growing... Make sure that the hit box on these increases proportionally. I noticed
> that zurds were able to clip inside of these objects as they grew. Also - make sure that if an
> object is currently being consumed by a zurd that indicates a flashing red to register that it is
> under threat. I noticed this was not really happening with the LARGE multiplied objects. Also, when
> zurds are feeding, make sure that they prioritize the LARGE objects over singular objects MOST of
> the time."

"Large object" here means a combined object: one grown from several copies of the same asset, with
`ObjectParts.count()` of 2 or more.

## What the code does today

1. **The hit box already grows.**
   - When objects combine, `MassManager._apply_size` scales every child of the body, collision shapes
     included (`ObjectParts.resize_children`), or the piece's shapes (`MassPiece.resize`).
   - Zurds collide with objects (`collision_mask` 7 takes in layer 3), so a big object's box is solid
     to every Zurd **except the one eating it**.
2. **Why a Zurd clips inside:**
   - The Zurd going for an object turns off its collision with that object on purpose, so it can
     reach it (`ZurdMouthComponent._update_collision_exception`).
   - It then flies at the object's centre (`process_hunt`).
   - While it eats, it pulls its mouth onto the centre (`process_eating`: `target.global_position -
     mouth_position`).
   - On a small object the centre is just behind the surface. On a big one it's deep inside, so the
     Zurd sinks in.
3. **The red flash:**
   - The only red is `SculptureFx._on_object_eaten`: one flash of the **whole sculpture** after each
     bite, and only for sculptures.
   - A loose object, big or small, never shows red, and nothing shows *while* a bite is under way.
4. **Choosing food:**
   - Passive Zurds take the nearest loose object in sight (`find_loose_target`).
   - Hostile Shadows and Pursuit Zurds take the loose object in sight nearest the ship
     (`find_hostile_target`).
   - Hostile Grazers take the nearest loose object around their pack (`find_area_target`).
   - Size plays no part.

## Proposed changes

1. **Eat from the surface, not the centre.**
   - `process_hunt` and `process_eating` aim the mouth at a point on the object's surface: the point
     on its bounds facing the Zurd, pulled in by a little (`surface_bite_depth`, part of the mouth's
     radius) so the mouth still overlaps it and eating starts.
   - The bounds are the collision shapes' boxes (`MassPiece.get_shape_bounds`), scaled, so they grow
     with the object.
   - New helper: `ObjectParts.get_radius(obj)` (loose body or piece), or a similar small static.
   - Small objects behave almost as today. Big ones are eaten from outside.
2. **A red pulse on whatever is being eaten.**
   - While a Zurd's mouth is eating (`ZurdMouthComponent.is_eating()`), the object flashes red,
     pulsing `eat_warning_rate` times a second, until the bite ends or is interrupted.
   - For a loose object that's its meshes, through the same overlay as the combine flash
     (`SculptureFx._flash_overlay`), held on while eating.
   - For a fused piece it's that piece's meshes only, not the whole sculpture.
   - It works the same for small and large objects.
   - The existing whole-sculpture flash after each bite stays.
3. **Large objects first, most of the time.**
   - When a Zurd picks food, it first rolls a `large_first_chance` (0.8).
   - On a hit it takes the best large object (2+ parts) in sight, or in its area, by the same rule it
     uses now (nearest it, or nearest the ship). If there's none, it takes the usual pick.
   - The roll is kept until that target is eaten or gone, so the Zurd doesn't switch targets every
     look (it looks 4 times a second).

## Files

- `scenes/characters/enemy/zurd_movement_component.gd`: aiming at the surface.
- `scenes/characters/enemy/zurd_mouth_component.gd`: the surface point; a signal or flag for the red
  pulse.
- `scenes/characters/enemy/zurd_sight_component.gd`: the large-first pick.
- `scenes/characters/enemy/zurd.gd`: the kept roll and passing it on.
- `scenes/sculpture/sculpture_fx.gd`: the red pulse.
- `scenes/sculpture/object_parts.gd` (or `mass_piece.gd`): the object radius helper.
- Tests and docs: `CLAUDE.md`.

## Tests

- **Eating a large object** (6+ parts, loose): the Zurd's centre stays outside the object's bounds
  the whole time it eats, and it still takes bites.
- **The red pulse:** shows on a loose object, a large object and a fused piece while a bite is under
  way, and clears when the bite is interrupted or done.
- **The pick:**
  - With `large_first_chance` 1, a Zurd picks a large object over a nearer single one.
  - With 0, it picks the nearer single one.
  - With no large object around, it picks as before.

## Risks

- **Odd shapes:** the bounds are boxes, so on long or odd shapes the "surface" point may sit a little
  off the real surface: a slight gap, or a slight overlap at the corners. Eating still needs the mouth
  to overlap the real shape, so a Zurd that stops short wouldn't bite. The pull-in depth guards
  against that, and a test checks it.
- **Cost:** the red pulse costs a material overlay per eaten object, which is cheap.

## Questions

1. **Clipping:** is the fix right as described? The box already grows, and the Zurd eats from the
   outside instead of at the centre. Or did you also see Zurds that *weren't* eating pass through big
   objects?
2. **Red pulse, when:** only while the bite is under way (the mouth is on it), or also while a Zurd
   is flying at it (it has been picked)?
3. **Red pulse, sculptures:** just the piece being eaten (my default), or the whole sculpture?
4. **Which Zurds prefer large:** all of them (calm grazers, Hostile Grazers, Shadows, Pursuit), or
   only calm grazing?
5. **Large pieces in sculptures:** should a Zurd biting a sculpture prefer its grown pieces too, or
   just loose ones?
6. **"Most of the time":** is 80% right?
7. **Distance:** should a large object win however far it is (anywhere in sight), or only within
   some reach, for example no more than twice as far as the nearest single one?
