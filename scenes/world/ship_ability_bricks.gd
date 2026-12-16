class_name ShipAbilityBricks
extends Node3D

## Scatters Ship Ability Bricks over the play area (plan 2026-12-15-powerup-bricks): [member
## brick_count] at once, each at least [member brick_spacing] from the others (across the ground),
## at a random height, evenly between [member min_height] and [member max_height] over the first solid thing
## straight below (layer 1), never inside scenery (plan 2026-12-15-brick-heights). With 6 on the 7 km² disc
## and the ship averaging about 25 m/s, one comes into view about every two minutes. The bricks on the map
## and the tokens held always add up to [member brick_count] (plan 2026-12-15-ship-abilities-cap): a
## collected brick stays away until a token is used ([signal Toolbox.used]), then comes back after
## [member brick_respawn_delay] somewhere else, out of the ship's view. Placed in the
## EK Test world only, for now.

const BRICK_SCENE := preload("res://scenes/pickups/ship_ability_brick.tscn")
const ENVIRONMENT_MASK := 1

## The director whose grazing disc is the play area; found in the world when not set.
@export var director: ZurdDirector
@export var brick_count: int = 6
@export var brick_respawn_delay: float = 60.0
## The least distance (metres, across the ground) between two bricks, and between a returning brick and
## where it was.
@export var brick_spacing: float = 400.0
## A brick's gap above the first solid thing below it (its bottom over the floor at the lowest point of
## its bob, in metres): rolled
## evenly between the two for every placement.
@export var min_height: float = 3.0
@export var max_height: float = 150.0
## Kept this far inside the play area's edge.
@export var edge_margin: float = 60.0
## A returning brick comes back at least this far from the ship, and outside the camera's view.
@export var respawn_min_distance: float = 300.0
## Tries at finding a spot before giving up on the spacing.
@export var placement_attempts: int = 60
## The floor's height where nothing is below (a world with no floor).
@export var fallback_floor: float = 0.0

var _bricks: Array[ShipAbilityBrick] = []
## Seconds left before each collected brick returns: { brick: seconds }.
var _returning: Dictionary = {}
## Collected bricks waiting for a token to be used, the first collected first.
var _away: Array[ShipAbilityBrick] = []
var _placed: bool = false
var _rng := RandomNumberGenerator.new()
## A brick never added to the tree, read for the bricks' settings before any is made; freed on exit.
var _defaults: ShipAbilityBrick = null


func _exit_tree() -> void:
	if _defaults:
		_defaults.free()
		_defaults = null


func _ready() -> void:
	_rng.randomize()
	Toolbox.used.connect(_on_token_used)
	if director == null:
		var world := get_parent()
		director = world.find_child("ZurdDirector", true, false) as ZurdDirector if world else null


func _physics_process(delta: float) -> void:
	# Placed on the first physics frame, once the floor's colliders are in the physics space.
	if not _placed:
		_placed = true
		place_all()
		return
	for brick: ShipAbilityBrick in _returning.keys():
		var left: float = _returning[brick] - delta
		if left > 0.0:
			_returning[brick] = left
			continue
		var at := find_spot(brick.global_position, true)
		if at.is_finite():
			_returning.erase(brick)
			brick.place(at)
		else:
			# Nowhere out of view yet: try again in a moment.
			_returning[brick] = 1.0


func get_bricks() -> Array[ShipAbilityBrick]:
	return _bricks


## Seconds before [param brick] returns, or -1 while it's out in the world.
func get_return_left(brick: ShipAbilityBrick) -> float:
	return _returning.get(brick, -1.0)


## Places [member brick_count] bricks (tests call it again after changing the settings).
func place_all() -> void:
	_placed = true
	for brick in _bricks:
		brick.queue_free()
	_bricks.clear()
	_returning.clear()
	_away.clear()
	# Tokens still held keep their bricks away (a world started with tokens in hand).
	var held := mini(Toolbox.get_total(), brick_count)
	for i in brick_count:
		var brick := BRICK_SCENE.instantiate() as ShipAbilityBrick
		brick.name = "ShipAbilityBrick%d" % (i + 1)
		add_child(brick)
		brick.collected.connect(_on_brick_collected)
		if i >= brick_count - held:
			brick.stow()
			_bricks.append(brick)
			_away.append(brick)
			continue
		var at := find_spot(Vector3.INF, false)
		if not at.is_finite():
			at = _lift(_random_point())
		brick.place(at)
		# Listed once placed, so the spacing check doesn't measure it against itself.
		_bricks.append(brick)


## A spot for a brick: inside the play area, [member brick_spacing] from the others (and from
## [param away_from] when it's finite), at a random height and clear of scenery. [param hidden]: also
## out of the camera's view and [member respawn_min_distance] from the ship. [constant Vector3.INF] when
## none was found.
func find_spot(away_from: Vector3, hidden: bool) -> Vector3:
	var camera := get_viewport().get_camera_3d() if hidden else null
	var ship := _get_ship() if hidden else null
	for attempt in placement_attempts:
		var point := _random_point()
		if not _is_spaced(point, away_from):
			continue
		var at := _lift(point)
		if _is_in_scenery(at):
			continue
		if ship and _flat_distance(at, ship.global_position) < respawn_min_distance:
			continue
		if camera and _is_in_view(camera, at):
			continue
		return at
	return Vector3.INF


func _on_brick_collected(brick: ShipAbilityBrick) -> void:
	_away.append(brick)


## A token was used: the brick collected first comes back after [member brick_respawn_delay].
func _on_token_used(_id: StringName) -> void:
	if _away.is_empty():
		return
	var brick: ShipAbilityBrick = _away.pop_front()
	if is_instance_valid(brick):
		_returning[brick] = brick_respawn_delay


## True while [param brick] is collected and waits for a token to be used.
func is_away(brick: ShipAbilityBrick) -> bool:
	return _away.has(brick)


func _random_point() -> Vector3:
	var center := Vector3.ZERO
	var radius := 1500.0
	if director:
		center = Vector3(director.grazing_center.x, 0.0, director.grazing_center.y)
		radius = director.grazing_radius
	radius = maxf(radius - edge_margin, 0.0)
	var angle := _rng.randf() * TAU
	var distance := radius * sqrt(_rng.randf())
	return center + Vector3(cos(angle), 0.0, sin(angle)) * distance


func _is_spaced(point: Vector3, away_from: Vector3) -> bool:
	if away_from.is_finite() and _flat_distance(point, away_from) < brick_spacing:
		return false
	for brick in _bricks:
		if brick.visible and brick.is_inside_tree() and not _returning.has(brick) \
				and _flat_distance(point, brick.global_position) < brick_spacing:
			return false
	return true


## [param point] raised to a random height over the first solid thing straight below it: its bottom
## between [member min_height] and [member max_height] above it, evenly.
func _lift(point: Vector3) -> Vector3:
	var height := _rng.randf_range(min_height, maxf(max_height, min_height))
	# Measured from the lowest point of its bob, so it never dips into the floor.
	return Vector3(point.x, get_floor_height(point) + _brick_half() + _bob() + height, point.z)


## The height of the first solid thing (layer 1) straight below [param point], from high above;
## [member fallback_floor] where there is none.
func get_floor_height(point: Vector3) -> float:
	var world := get_world_3d()
	if world:
		var from := Vector3(point.x, 3000.0, point.z)
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6000.0, ENVIRONMENT_MASK)
		var hit := world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			return hit["position"].y
	return fallback_floor


## True when a brick at [param at] would overlap solid scenery (layer 1).
func _is_in_scenery(at: Vector3) -> bool:
	var world := get_world_3d()
	if world == null:
		return false
	var box := BoxShape3D.new()
	# The whole way it rises and falls.
	box.size = Vector3.ONE * _brick_half() * 2.0 + Vector3.UP * _bob() * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = ENVIRONMENT_MASK
	return not world.direct_space_state.intersect_shape(query, 1).is_empty()


func _brick_half() -> float:
	return _get_brick_settings().size * 0.5


## How far a brick rises and falls from its middle.
func _bob() -> float:
	return _get_brick_settings().bob_height


## A brick to read the bricks' size and bob from: the first one, or the brick scene's own settings before
## any is made.
func _get_brick_settings() -> ShipAbilityBrick:
	if not _bricks.is_empty():
		return _bricks[0]
	if _defaults == null:
		_defaults = BRICK_SCENE.instantiate() as ShipAbilityBrick
	return _defaults


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _is_in_view(camera: Camera3D, at: Vector3) -> bool:
	for plane in camera.get_frustum():
		if plane.distance_to(at) > 10.0:
			return false
	return true


func _get_ship() -> Node3D:
	var world := get_parent()
	return world.find_child("PlayerShip", true, false) as Node3D if world else null
