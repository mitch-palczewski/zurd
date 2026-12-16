extends Node

## Fired when requesting a 3D object to be spawned into the active world.[br]
## [br]
## [br][b]Contract:[/b][br]
## - [param spawnable]: An instantiated [Node3D] (e.g., RigidBody3D, item, particle).[br]
## - The caller is responsible for instantiating the node and setting initial properties
##   (e.g., velocity, scale, angular momentum, damping).[br]
## - The receiving world/level container takes ownership of [param spawnable] via [method Node.add_child].[br]
@warning_ignore("unused_signal")
signal spawn_requested(spawnable: Node3D)


## Fired when an actor (such as a Zurd enemy) finishes eating an object, or one part of a combined object.[br]
## [br]
## [br][b]Contract:[/b][br]
## - [param actor]: The node (e.g., Zurd) that performed the eating action.[br]
## - [param obj]: The eaten object: a loose [RigidBody3D] or a [MassPiece] of a mass. It is freed right after,
##   unless it was a combined object that lost one part and is now smaller.[br]
## - [param mass]: The [SculptureMass] the object was eaten off, or [code]null[/code] for a loose object.[br]
## - Useful for global score tracking, spawning reward particles, audio triggers, and HUD updates.[br]
@warning_ignore("unused_signal")
signal object_eaten(actor: Node3D, obj: Node3D, mass: SculptureMass)


## Fired when a Zurd finishes eating its target, so the world's [MassManager] takes the bite: one part of a
## combined object, or the whole object. It then fires [signal object_eaten].[br]
## [param obj]: a loose [RigidBody3D] or a [MassPiece] of a mass.
@warning_ignore("unused_signal")
signal eat_requested(actor: Node3D, obj: Node3D)


## Fired when a swat input (mouse click, LIDAR detection) happens.
## [br]
## [param screen_uv]: normalized viewport position, (0,0) top-left to (1,1) bottom-right.
@warning_ignore("unused_signal")
signal swat_requested(screen_uv: Vector2)


## Fired as the pointer moves, so the cursor visual can follow it
## [br]
## [param screen_uv]: normalized viewport position, (0,0) top-left to (1,1) bottom-right.
@warning_ignore("unused_signal")
signal pointer_moved(screen_uv: Vector2)


# Sculpture masses (see claude/plans/Sculpture-Mass Design Doc.md, §6).

## Fired when a counted hit lands on a loose object (it hit another object or a mass).[br]
## [param other]: the loose [RigidBody3D] or [SculptureMass] it hit.
@warning_ignore("unused_signal")
signal object_hit(obj: RigidBody3D, other: Node3D)


## Fired when an object fuses into a mass, including the two objects that start a new mass.
@warning_ignore("unused_signal")
signal object_fused(mass: SculptureMass, piece: MassPiece)


## Fired when two masses combine.[br]
## [param mass]: the mass that remains. [param absorbed_count]: how many objects (parts) it took over.
@warning_ignore("unused_signal")
signal masses_merged(mass: SculptureMass, absorbed_count: int)

## Fired when a cut leaves part of a sculpture on its own and that part becomes its own sculpture
## (plan 2026-12-13-cut-branches-stay).[br]
## [param from]: the sculpture it left. [param split_off]: the new sculpture.
@warning_ignore("unused_signal")
signal mass_split(from: SculptureMass, split_off: SculptureMass)


## Fired when the ship, or a fused object that grew, breaks objects off a mass.[br]
## [param objects]: the new loose bodies: the objects that were hit or grown into, plus any that fell off
## because of it.
@warning_ignore("unused_signal")
signal objects_broken_off(mass: SculptureMass, objects: Array[RigidBody3D])


## Fired when two matching objects combine into one bigger object (Design Doc §4.10).[br]
## [param obj]: the combined object, a loose [RigidBody3D] or a [MassPiece]. [param absorbed_parts]: how
## many parts it took in.
@warning_ignore("unused_signal")
signal objects_combined(obj: Node3D, absorbed_parts: int)

## An object the players launched joined [param mass], by fusing on or combining with a matching piece
## (plan 2026-11-25-fewer-hostiles-and-fuse-flash).
@warning_ignore("unused_signal")
signal launched_object_joined(mass: SculptureMass)


## Fired when an object changes size: it grew from combining or shrank from a Zurd's bite. Its collision
## shapes and visuals are already at [param new_size]; effects can animate the visuals from [param old_size].
@warning_ignore("unused_signal")
signal object_resized(obj: Node3D, old_size: float, new_size: float)


## Fired when a mass's cloud progress (object count / cloud threshold, 0 to 1) changes.
@warning_ignore("unused_signal")
signal cloud_progress_changed(mass: SculptureMass, progress: float)


## Fired when a mass reaches the cloud threshold and becomes a cloud.
@warning_ignore("unused_signal")
signal cloud_formed(mass: SculptureMass)

## Fired when a cloud unlocks new launchable objects (plan 2026-12-12-object-unlocks). [param scenes]:
## the objects unlocked, as [PackedScene]s, in the order they were picked.
@warning_ignore("unused_signal")
signal objects_unlocked(scenes: Array)

## Fired when a Zurd latched onto the ship eats the object shown on the pedestal, out of the players'
## arsenal for the rest of the run (plan 2026-12-13-latch-drains-arsenal).
@warning_ignore("unused_signal")
signal object_drained(scene: PackedScene, zurd: Node3D)

## Fired when the last object in the arsenal has been eaten: the run is over.
@warning_ignore("unused_signal")
signal arsenal_emptied()


# Ship controls (see claude/plans/Ship-Controls Design Doc.md, §7, and Launch-Station Design Doc.md, §8).

## Fired when a launch station's preview shows or steps to an object, and when it hides. Not fired at
## startup: stations start hidden.[br]
## [param station]: the station's id. [param scene]: the shown object's scene, or [code]null[/code] when
## the preview hides and the station is back to random objects.
@warning_ignore("unused_signal")
signal launch_selection_changed(station: StringName, scene: PackedScene)


## Fired when a station becomes active (a guest used it) or empty (no input for its idle timeout).
@warning_ignore("unused_signal")
signal station_activity_changed(station: StringName, active: bool)


# Zurds (see claude/design/Zurd Core Design Doc.md, §9).

## Fired when the ship launches an object, once it's in the world and tracked. Zurds that see the
## ship launch are told (Zurd Core Design Doc §12.1).
@warning_ignore("unused_signal")
signal object_launched(obj: RigidBody3D)


## Fired when a Zurd turns Hostile ([param hostile] true) or Passive.
@warning_ignore("unused_signal")
signal zurd_state_changed(zurd: Node3D, hostile: bool)


## Fired when a hit stuns a Zurd: one of its first swats, the ship ramming it, or a launched object.
@warning_ignore("unused_signal")
signal zurd_stunned(zurd: Node3D)


## Fired when a Zurd's last swat dispatches it: dazed, it drifts off and despawns, and a replacement
## comes later (plan 2026-12-05-dispatch-and-respawn).
@warning_ignore("unused_signal")
signal zurd_dispatched(zurd: Node3D)


## Fired when a Zurd's mouth starts biting [param obj] (a loose object or a fused [MassPiece]), and
## when that bite stops, done or interrupted (plan 2026-12-12-zurd-feeding-large-objects). The object
## pulses red in between.
@warning_ignore("unused_signal")
signal bite_started(zurd: Node3D, obj: Node3D)
@warning_ignore("unused_signal")
signal bite_stopped(zurd: Node3D, obj: Node3D)


## Fired when the world's Threat Level (0 to 5) changes.
@warning_ignore("unused_signal")
signal threat_level_changed(level: int)

## Fired when a new cloud's blast throws every Zurd away from the ship (plan 2026-11-23-cloud-blast).
## [param origin]: where the blast started (the ship).
@warning_ignore("unused_signal")
signal cloud_blast(origin: Vector3)

## The ship flew into a Ship Ability Brick (plan 2026-12-15-powerup-bricks); the ship ability card rolls a
## ship ability for it.
@warning_ignore("unused_signal")
signal ship_ability_brick_collected(brick: Node3D)

## A Zurd Augment started running (plan 2026-12-15-first-zurd-augments), once the player is back in the
## game after using its token.
@warning_ignore("unused_signal")
signal augment_started(id: StringName)

## The players used a Zurd Augment's token (plan 2026-12-16-punchier-augment-use): the world bursts
## super-saturated and the view punches out as they're sent back to the game.
@warning_ignore("unused_signal")
signal augment_used(id: StringName)

## The running Zurd Augment's time ran out (or its world ended it).
@warning_ignore("unused_signal")
signal augment_ended(id: StringName)

## A Zurd got stuck to a sticky object (Fly Paper; plan 2026-12-15-first-zurd-augments). The object flashes
## green.
@warning_ignore("unused_signal")
signal zurd_stuck(zurd: Node3D, obj: Node3D)
