class_name ZurdSightComponent
extends Node

## What a Zurd sees and goes after (Zurd Core Design Doc §4, §12): a vertical cylinder around it, a
## circle on the ground plane covering every height (its radius comes from the Zurd's role). Targets
## come from ObjectTracker's list, so seeing needs no physics queries.

## Radius of the sight cylinder, on the ground plane.
@export var sight_radius: float = 150.0
## Seconds between looks for a new target.
@export var look_interval: float = 0.25

@export_group("Large objects")
## Objects of this many parts or more (grown from copies of one asset) are large: a Zurd that prefers
## them (plan 2026-12-12-zurd-feeding-large-objects) takes the nearest large one over the nearest
## object, as long as it's no more than [member large_reach] times as far.
@export var large_min_parts: int = 2
@export var large_reach: float = 2.0


## True when [param point] is in sight from [param from]: within the radius on the ground plane, at
## any height.
func can_see(from: Vector3, point: Vector3) -> bool:
	return Vector2(point.x - from.x, point.z - from.z).length() <= sight_radius


## A Hostile Zurd's target: the loose object in sight nearest [param near] (the Zurd itself when
## not given; a Shadow passes the ship); else the nearest object of the largest sculpture in sight
## with more than [param min_sculpture_size] parts. Only objects [param is_free] accepts count (it
## skips those another Zurd has claimed). Null when there's nothing in sight to go after: each Zurd
## acts on what it sees (Zurd Core Design Doc §12.1).
func find_hostile_target(from: Vector3, min_sculpture_size: int, is_free := Callable(), near := Vector3.INF, prefer_large := false) -> Node3D:
	var reference := near if near.is_finite() else from
	var loose_in_sight: Array = []
	var large_sculptures: Dictionary[SculptureMass, Array] = {}
	for obj in ObjectTracker.active_objects:
		if not ObjectTracker.is_trackable(obj) or (is_free.is_valid() and not is_free.call(obj)):
			continue
		var piece := obj as MassPiece
		if piece:
			if piece.mass.get_part_count() > min_sculpture_size:
				large_sculptures.get_or_add(piece.mass, []).append(piece)
		elif obj is RigidBody3D and not obj is SculptureMass and can_see(from, obj.global_position):
			loose_in_sight.append(obj)
	if not loose_in_sight.is_empty():
		return _pick(reference, loose_in_sight, prefer_large)

	var largest: SculptureMass = null
	for mass: SculptureMass in large_sculptures:
		var seen := large_sculptures[mass].any(func(p: MassPiece) -> bool: return can_see(from, p.get_center()))
		if seen and (largest == null or mass.get_part_count() > largest.get_part_count()):
			largest = mass
	return _pick(from, large_sculptures[largest], prefer_large) if largest else null


## A Hostile Grazer's target (Zurd Core Design Doc §12.2): the nearest loose object in the area around
## its pack (the circle of [param radius] around [param center] on the ground plane); else the
## nearest object of any sculpture in that area, since a Grazer treats sculptures like loose objects;
## else the nearest stray in sight outside it. Only objects [param is_free] accepts count.
func find_area_target(from: Vector3, center: Vector3, radius: float, is_free := Callable(), prefer_large := false) -> Node3D:
	var loose: Array = []
	var pieces: Array = []
	var strays: Array = []
	for obj in ObjectTracker.active_objects:
		if not ObjectTracker.is_trackable(obj) or (is_free.is_valid() and not is_free.call(obj)):
			continue
		var piece := obj as MassPiece
		if piece == null and (not obj is RigidBody3D or obj is SculptureMass):
			continue
		var position: Vector3 = piece.get_center() if piece else obj.global_position
		var in_area := Vector2(position.x - center.x, position.z - center.z).length() <= radius
		if piece:
			if in_area:
				pieces.append(piece)
		elif in_area:
			loose.append(obj)
		elif can_see(from, position):
			strays.append(obj)
	for group: Array in [loose, pieces, strays]:
		if not group.is_empty():
			return _pick(from, group, prefer_large)
	return null


## The mess this Zurd can see: every loose object in sight, and with [param count_sculptures] every
## sculpture with an object in sight (one entry per sculpture). What it may notice (§12.1).
func get_mess_in_sight(from: Vector3, count_sculptures: bool) -> Array:
	var mess: Array = []
	for obj in ObjectTracker.active_objects:
		if not ObjectTracker.is_trackable(obj):
			continue
		var piece := obj as MassPiece
		if piece:
			if count_sculptures and not mess.has(piece.mass) and can_see(from, piece.get_center()):
				mess.append(piece.mass)
		elif obj is RigidBody3D and not obj is SculptureMass and can_see(from, obj.global_position):
			mess.append(obj)
	return mess


## The nearest loose object in sight that [param is_free] accepts, for a Passive Zurd to eat.
## Sculptures are left alone. Null when there's none.
func find_loose_target(from: Vector3, is_free := Callable(), prefer_large := false) -> Node3D:
	var candidates: Array = []
	for obj in ObjectTracker.active_objects:
		if not ObjectTracker.is_trackable(obj) or not obj is RigidBody3D or obj is SculptureMass:
			continue
		if not can_see(from, obj.global_position) or (is_free.is_valid() and not is_free.call(obj)):
			continue
		candidates.append(obj)
	return _pick(from, candidates, prefer_large) if not candidates.is_empty() else null


## Of [param candidates] (loose objects or fused pieces), the one nearest [param reference]. With
## [param prefer_large], the nearest large one instead ([member large_min_parts] parts or more), as long
## as it's no more than [member large_reach] times as far as the nearest.
func _pick(reference: Vector3, candidates: Array, prefer_large: bool) -> Node3D:
	var nearest: Node3D = null
	var nearest_distance := INF
	var large: Node3D = null
	var large_distance := INF
	for obj: Node3D in candidates:
		var distance := reference.distance_to(_get_position(obj))
		if distance < nearest_distance:
			nearest = obj
			nearest_distance = distance
		if prefer_large and distance < large_distance and ObjectParts.count_for(obj) >= large_min_parts:
			large = obj
			large_distance = distance
	if large and large_distance <= nearest_distance * large_reach:
		return large
	return nearest


func _get_position(obj: Node3D) -> Vector3:
	var piece := obj as MassPiece
	return piece.get_center() if piece else obj.global_position