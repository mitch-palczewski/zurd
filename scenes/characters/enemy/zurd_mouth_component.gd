class_name ZurdMouthComponent
extends Area3D

## Eats the Zurd's target: a loose object, or one object of a sculpture mass. The target has to stay
## in the mouth for [member eat_duration] (longer at a lower eating speed: a Passive Zurd nibbles).
## If it leaves the mouth or stops being a valid target, or [method cancel_eating] is called, the
## object is unharmed and the timer starts over. A combined object loses one part per bite and stays
## the target, so the Zurd keeps chewing it.

## Fired when the Zurd finishes a bite of [param obj], before the [MassManager] takes it. Not the
## same as [signal EventBus.object_eaten], which fires after.
signal bite_taken(obj: Node3D)
## Fired when the mouth reaches a sticky object (Fly Paper; plan 2026-12-15-first-zurd-augments) instead
## of biting it: the Zurd is stuck to it.
signal touched_sticky(obj: Node3D)

## Seconds a target must stay in the mouth to be eaten at normal speed: a Hostile Zurd's bite
## (Sculpture-Mass Design Doc "Eat duration").
@export var eat_duration: float = 3.0
@export var owner_body: CharacterBody3D

var active_target: Node3D = null
var _excepted_body: PhysicsBody3D = null
var _is_eating: bool = false
var _eat_time: float = 0.0
var _eat_speed: float = 1.0
## Where the mouth first touched the target, in the target's own space, and the target's size then
## (plan 2026-12-12-zurd-feeding-large-objects): the Zurd holds its mouth there while it bites, on the
## surface, rather than sinking to a large object's middle.
var _bite_anchor: Vector3 = Vector3.ZERO
var _bite_size: float = 1.0
## The object the current bite is on, for [signal EventBus.bite_stopped].
var _bitten: Node3D = null

func _ready() -> void:
	if not owner_body:
		owner_body = get_parent() as CharacterBody3D


func _exit_tree() -> void:
	cancel_eating()


func _physics_process(delta: float) -> void:
	if not _is_target_in_mouth():
		cancel_eating()
		return

	if not _is_eating:
		# Fly Paper: the mouth sticks instead of biting. Heavy Clouds: a heavy sculpture can't be bitten.
		if FlyPaper.is_sticky(active_target):
			touched_sticky.emit(active_target)
			return
		if SculptureMass.is_heavy_piece(active_target):
			return
		_is_eating = true
		_bitten = active_target
		_bite_anchor = active_target.to_local(get_mouth_position())
		_bite_size = _get_target_size()
		EventBus.bite_started.emit(owner_body, active_target)
	_eat_time += delta * _eat_speed
	if _eat_time >= eat_duration:
		_eat_target()


## Makes [param obj] the target (null for none). [param eat_speed] scales how fast it's eaten: 1 is
## normal, lower is slower.
func set_target(obj: Node3D, eat_speed: float = 1.0) -> void:
	if obj != active_target:
		cancel_eating()
		active_target = obj
	_eat_speed = eat_speed
	_update_collision_exception()


## How fast the target is eaten: 1 is normal, lower is slower.
func get_eat_speed() -> float:
	return _eat_speed


## True while the target is in the mouth and being eaten.
func is_eating() -> bool:
	return _is_eating


## Interrupts eating; the target is unharmed.
func cancel_eating() -> void:
	if _is_eating:
		var bitten: Node3D = _bitten if is_instance_valid(_bitten) else null
		_bitten = null
		EventBus.bite_stopped.emit(owner_body, bitten)
	_is_eating = false
	_eat_time = 0.0


func get_mouth_position() -> Vector3:
	var mouth_shape := _get_mouth_shape()
	return mouth_shape.global_position if mouth_shape else global_position


## Where the mouth is held while it bites: the spot on the target where it first touched, moving and
## turning with the target and growing or shrinking with it. The target's position when not biting.
func get_hold_point() -> Vector3:
	if not _is_eating or not is_instance_valid(active_target):
		return active_target.global_position if is_instance_valid(active_target) else global_position
	var ratio := _get_target_size() / maxf(_bite_size, 0.001)
	return active_target.to_global(_bite_anchor * ratio)


func _get_target_size() -> float:
	var parts := ObjectParts.get_for(active_target)
	return parts.get_size() if parts else 1.0


func _eat_target() -> void:
	var target := active_target
	cancel_eating()
	# Keep the collision exception until the next set_target(), so the Zurd isn't suddenly inside
	# a solid mass.
	active_target = null
	bite_taken.emit(target)
	# The MassManager takes the bite (one part of a combined object, or the whole object) and emits
	# EventBus.object_eaten.
	EventBus.eat_requested.emit(owner_body, target)


func _is_target_in_mouth() -> bool:
	if not ObjectTracker.is_trackable(active_target):
		return false
	if active_target is MassPiece:
		return _overlaps_piece(active_target as MassPiece)
	if active_target is PhysicsBody3D:
		return overlaps_body(active_target)
	return false


## True if this specific object of the mass is in the mouth, not just any part of the mass.
func _overlaps_piece(piece: MassPiece) -> bool:
	if not overlaps_body(piece.mass):
		return false
	var mouth_shape := _get_mouth_shape()
	if not mouth_shape or not mouth_shape.shape:
		return false

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = mouth_shape.shape
	query.transform = mouth_shape.global_transform
	query.collision_mask = collision_mask
	for result in get_world_3d().direct_space_state.intersect_shape(query, 32):
		if result.collider == piece.mass and piece.mass.get_piece_for_shape_index(result.shape) == piece:
			return true
	return false


func _get_mouth_shape() -> CollisionShape3D:
	for child in get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	return null


## Lets the Zurd fly into its target: excepts the target's body (the whole mass for a fused object)
## from the Zurd's collisions, and moves the exception when the target or its mass changes.
func _update_collision_exception() -> void:
	var body := _get_target_body()
	if is_instance_valid(_excepted_body) and _excepted_body == body:
		return
	if is_instance_valid(_excepted_body):
		_set_collision_exception(_excepted_body, false)
	_excepted_body = body
	if body:
		_set_collision_exception(body, true)


func _get_target_body() -> PhysicsBody3D:
	if not ObjectTracker.is_trackable(active_target):
		return null
	if active_target is MassPiece:
		return (active_target as MassPiece).mass
	return active_target as PhysicsBody3D


func _set_collision_exception(obj: PhysicsBody3D, ignore: bool) -> void:
	if not is_instance_valid(obj) or not owner_body:
		return
	if ignore:
		owner_body.add_collision_exception_with(obj)
	else:
		owner_body.remove_collision_exception_with(obj)
