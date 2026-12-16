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


## A Hostile Zurd's target (plan 2026-12-12-zurd-wanted-level): the nearest object in sight from
## [param from], loose or a sculpture's piece alike. Only objects [param is_free] accepts count (it skips
## those another Zurd has claimed). Null when there's nothing in sight to go after: each Zurd acts on
## what it sees (Zurd Core Design Doc §12.1).
func find_target(from: Vector3, is_free := Callable(), prefer_large := false) -> Node3D:
	var candidates: Array = []
	for obj in ObjectTracker.active_objects:
		if not ObjectTracker.is_trackable(obj) or obj is SculptureMass:
			continue
		if not obj is MassPiece and not obj is RigidBody3D:
			continue
		if _is_off_limits(obj):
			continue
		if not can_see(from, _get_position(obj)) or (is_free.is_valid() and not is_free.call(obj)):
			continue
		candidates.append(obj)
	return _pick(from, candidates, prefer_large) if not candidates.is_empty() else null


## The nearest loose object in sight that [param is_free] accepts, for a Passive Zurd to eat.
## Sculptures are left alone. Null when there's none.
func find_loose_target(from: Vector3, is_free := Callable(), prefer_large := false) -> Node3D:
	var candidates: Array = []
	for obj in ObjectTracker.active_objects:
		if not ObjectTracker.is_trackable(obj) or not obj is RigidBody3D or obj is SculptureMass:
			continue
		if _is_off_limits(obj):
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

## Objects no Zurd goes for (plan 2026-12-15-first-zurd-augments): a heavy sculpture's pieces (Heavy
## Clouds), and once Fly Paper is over, the sticky objects still holding trapped Zurds.
func _is_off_limits(obj: Variant) -> bool:
	if SculptureMass.is_heavy_piece(obj):
		return true
	return FlyPaper.is_sticky(obj) and not ZurdAugments.is_on(Toolbox.FLY_PAPER)
