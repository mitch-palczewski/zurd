class_name LaunchObjectComponent
extends Node3D

## The ship's one launcher, at the middle of the ship. Every launch flies straight ahead. Launch
## buttons ([LaunchStation]) call [method launch_object], from the middle or from their own side;
## this node holds the object catalog and owns the launch physics.

## Meta on every object this launcher fires, so the sculpture can tell the players' objects from
## ones knocked loose (plan 2026-11-25-fewer-hostiles-and-fuse-flash).
const LAUNCHED_META := &"player_launched"
## Meta on a launched object: how much its launch counts toward the wanted level, a share of
## [member ZurdThreat.launch_score] (plan 2026-12-15-first-zurd-augments): 1 when missing, a quarter for
## Hurried Zurd's rapid fire, 0 for Quad Shot's three extra objects.
const THREAT_SHARE_META := &"threat_share"

@export_group("Launch Settings")
## The objects this launcher fires (data/object_catalog.tres).
@export var catalog: ObjectCatalog
@export var launch_speed: float = 45.0
@export var target_stop_distance: float = 70.0
## Gap kept between the ship's middle and the farthest reach of a launched object's collider when it
## spawns, so even a large, spinning object starts clear of the camera.
@export var spawn_clearance: float = 1.5
## Share of the ship's velocity added to a launched object. Below 1, an object lands at a similar
## distance whether the ship is moving or hovering.
@export_range(0.0, 1.0, 0.05) var ship_velocity_carry_over: float = 0.5

@export_group("Object Settings")
@export var angular_damp: float = 0.1

@export_group("Randomization")
@export var min_scale: float = 1.0
@export var max_scale: float = 7.0
@export var min_spin_speed: float = 1.0
@export var max_spin_speed: float = 3.0
@export_range(0.0, 45.0, 0.1, "degrees") var spread_degrees: float = 5.0


@export_group("Unlocks")
## Off: every catalog object can be launched from the start, and clouds unlock nothing.
@export var unlocks_enabled: bool = true
## On: a run starts with [member starter_count] objects picked at random from the whole catalog, a
## different set every run (plan 2026-12-14-random-starters). Off: the entries ticked
## [member ObjectCatalogEntry.starter] instead (the fixed ten of plan 2026-12-12-object-unlocks).
@export var random_starters: bool = true
## How many objects a run starts with when [member random_starters] is on.
@export var starter_count: int = 10
## How likely a cloud unlocks one, two or three objects (plan 2026-12-12-object-unlocks). Weights, not
## shares: [75, 20, 5] is 75% one, 20% two, 5% three.
@export var unlock_weights: PackedFloat32Array = [75.0, 20.0, 5.0]

@export_group("References")
@export var player_ship: CharacterBody3D

## The catalog entries unlocked this run beyond the starters (plan 2026-12-12-object-unlocks). Held in
## memory only: every world starts with the starters again.
var _unlocked: Dictionary[ObjectCatalogEntry, bool] = {}
## The entries latched Zurds have eaten this run (plan 2026-12-13-latch-drains-arsenal): locked again,
## starters too, until a cloud unlocks them again.
var _removed: Dictionary[ObjectCatalogEntry, bool] = {}
## This run's random starters ([member random_starters]); rolled the first time anything asks.
var _starters: Dictionary[ObjectCatalogEntry, bool] = {}
var _starters_rolled: bool = false
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	EventBus.cloud_formed.connect(_on_cloud_formed)


## The objects this run started with, in catalog order (tests).
func get_starter_scenes() -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	if catalog:
		for entry in catalog.get_usable_entries():
			if _is_starter(entry):
				scenes.append(entry.scene)
	return scenes


## Picks this run's [member starter_count] starters evenly at random from the whole catalog, once.
func _roll_starters() -> void:
	if _starters_rolled or catalog == null:
		return
	_starters_rolled = true
	var pool := catalog.get_usable_entries()
	for i in mini(starter_count, pool.size()):
		_starters[pool.pop_at(_rng.randi_range(0, pool.size() - 1))] = true


func _is_starter(entry: ObjectCatalogEntry) -> bool:
	if not random_starters:
		return entry.starter
	_roll_starters()
	return _starters.has(entry)


## True when [param scene] can be launched now: a starter, unlocked by a cloud, or unlocks are off.
func is_unlocked(scene: PackedScene) -> bool:
	var entry := catalog.find_entry(scene) if catalog and scene else null
	return entry != null and _is_entry_unlocked(entry)


## The objects that can be launched now, in catalog order.
func get_unlocked_entries() -> Array[ObjectCatalogEntry]:
	var unlocked: Array[ObjectCatalogEntry] = []
	if catalog:
		for entry in catalog.get_usable_entries():
			if _is_entry_unlocked(entry):
				unlocked.append(entry)
	return unlocked


## The objects still to unlock, in catalog order.
func get_locked_entries() -> Array[ObjectCatalogEntry]:
	var locked: Array[ObjectCatalogEntry] = []
	if catalog:
		for entry in catalog.get_usable_entries():
			if not _is_entry_unlocked(entry):
				locked.append(entry)
	return locked


## Unlocks up to [param count] locked objects, picked evenly at random, and returns their scenes.
## Emits nothing; [method _on_cloud_formed] announces a cloud's unlocks.
func unlock_random(count: int) -> Array[PackedScene]:
	var locked := get_locked_entries()
	var picked: Array[PackedScene] = []
	for i in mini(count, locked.size()):
		var entry: ObjectCatalogEntry = locked.pop_at(_rng.randi_range(0, locked.size() - 1))
		_unlocked[entry] = true
		_removed.erase(entry)
		picked.append(entry.scene)
	return picked


## Unlocks every object (tests).
func unlock_all() -> void:
	for entry in get_locked_entries():
		_unlocked[entry] = true
		_removed.erase(entry)


## Takes [param scene] out of the arsenal for the rest of the run, starter or not (a latched Zurd ate it;
## plan 2026-12-13-latch-drains-arsenal). A later cloud may unlock it again. False when it wasn't in it.
func remove(scene: PackedScene) -> bool:
	var entry := catalog.find_entry(scene) if catalog and scene else null
	if entry == null or not _is_entry_unlocked(entry):
		return false
	_removed[entry] = true
	_unlocked.erase(entry)
	return true


## How many objects latched Zurds have eaten this run and not been unlocked again.
func get_removed_count() -> int:
	return _removed.size()


## How many objects a cloud unlocks: 1, 2 or 3, by [member unlock_weights].
func roll_unlock_count() -> int:
	var total := 0.0
	for weight in unlock_weights:
		total += maxf(weight, 0.0)
	if total <= 0.0:
		return 1
	var roll := _rng.randf() * total
	for i in unlock_weights.size():
		roll -= maxf(unlock_weights[i], 0.0)
		if roll < 0.0:
			return i + 1
	return unlock_weights.size()


## The index of [param scene] among the unlocked objects, or -1.
func find_index(scene: PackedScene) -> int:
	var unlocked := get_unlocked_entries()
	for i in unlocked.size():
		if unlocked[i].scene == scene:
			return i
	return -1


## Launches [param scene], or a random object from [member catalog] when it is null. The object
## carries its catalog group as meta ([constant ObjectCatalog.GROUP_META]). [param side_offset]
## moves the start point sideways from this node (positive is right), for a station's own launch
## point (Launch-Station Design Doc §5); [param up_offset] moves it up. [param fan] turns its flight
## outward by that many radians (x to the right, y up), for Quad Shot (plan 2026-12-15-first-zurd-augments).
## [param threat_share]: how much the launch counts toward the wanted level ([constant THREAT_SHARE_META]).
## While Fly Paper runs, the object is sticky ([FlyPaper]). Returns the object, or null.
func launch_object(scene: PackedScene = null, side_offset: float = 0.0, up_offset: float = 0.0,
		fan: Vector2 = Vector2.ZERO, threat_share: float = 1.0) -> RigidBody3D:
	var entry: ObjectCatalogEntry = null
	if scene == null:
		entry = _pick_random_entry()
		if entry == null:
			return null
		scene = entry.scene
	elif catalog:
		entry = catalog.find_entry(scene)

	var projectile := _instantiate_projectile(scene)
	if projectile == null:
		return null
	projectile.set_meta(ObjectCatalog.GROUP_META, entry.group if entry else ObjectCatalog.DEFAULT_GROUP)
	projectile.set_meta(LAUNCHED_META, true)
	if threat_share != 1.0:
		projectile.set_meta(THREAT_SHARE_META, threat_share)

	_setup_transform_and_scale(projectile, side_offset, up_offset)
	_setup_physics(projectile, fan)
	if ZurdAugments.is_on(Toolbox.FLY_PAPER):
		FlyPaper.make_sticky(projectile)

	if player_ship:
		projectile.add_collision_exception_with(player_ship)

	EventBus.spawn_requested.emit(projectile)
	ObjectTracker.register_object(projectile)
	EventBus.object_launched.emit(projectile)

	if player_ship:
		_re_enable_player_collision_when_clear(projectile)
	return projectile


## The number of objects a station can step through: the unlocked ones.
func get_object_count() -> int:
	return get_unlocked_entries().size()


## A random unlocked index, each equally likely (like a random launch); -1 when there is none.
func pick_random_index() -> int:
	var entry := _pick_random_entry()
	return get_unlocked_entries().find(entry) if entry else -1


## The scene of the unlocked object at [param index], or null when it's out of range.
func get_object_scene(index: int) -> PackedScene:
	var unlocked := get_unlocked_entries()
	return unlocked[index].scene if index >= 0 and index < unlocked.size() else null


## The ship ignores a launched object only while the two overlap, so it collides with it from then on.
func _re_enable_player_collision_when_clear(projectile: RigidBody3D) -> void:
	await get_tree().physics_frame
	while is_instance_valid(projectile) and is_instance_valid(player_ship) and _overlaps_ship(projectile):
		await get_tree().physics_frame

	if is_instance_valid(projectile) and is_instance_valid(player_ship):
		projectile.remove_collision_exception_with(player_ship)


func _overlaps_ship(projectile: RigidBody3D) -> bool:
	var shape_node := player_ship.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.transform = shape_node.global_transform
	query.collision_mask = projectile.collision_layer
	query.margin = 0.05
	query.exclude = [player_ship.get_rid()]
	for result in player_ship.get_world_3d().direct_space_state.intersect_shape(query, 32):
		if result["collider"] == projectile:
			return true
	return false


## How far ahead of this launch point [param projectile] must start so the farthest point of its
## collider, turned any way, stays [member spawn_clearance] from the ship's middle.
func _get_clearance_offset(projectile: RigidBody3D) -> float:
	if player_ship == null:
		return 0.0
	var reach := 0.0
	for child in projectile.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.shape == null:
			continue
		var hull := shape_node.shape as ConvexPolygonShape3D
		if hull:
			for point in hull.points:
				reach = maxf(reach, (shape_node.transform * point).length())
		else:
			var box := shape_node.transform * MassPiece.get_shape_bounds(shape_node.shape)
			for corner in 8:
				reach = maxf(reach, box.get_endpoint(corner).length())
	var forward := -global_transform.basis.z.normalized()
	var already_ahead := (global_transform.origin - player_ship.global_transform.origin).dot(forward)
	return maxf(reach + spawn_clearance - already_ahead, 0.0)


func _pick_random_entry() -> ObjectCatalogEntry:
	if catalog == null:
		push_warning("LaunchObjectComponent: No object catalog assigned.")
		return null
	var unlocked := get_unlocked_entries()
	if unlocked.is_empty():
		push_warning("LaunchObjectComponent: The object catalog has no unlocked objects with a scene.")
		return null
	return unlocked.pick_random()


func _is_entry_unlocked(entry: ObjectCatalogEntry) -> bool:
	return not _removed.has(entry) and (not unlocks_enabled or _is_starter(entry) or _unlocked.has(entry))


## A new cloud unlocks 1–3 more objects, if any are left (plan 2026-12-12-object-unlocks).
func _on_cloud_formed(_mass: SculptureMass) -> void:
	if not unlocks_enabled:
		return
	var scenes := unlock_random(roll_unlock_count())
	if not scenes.is_empty():
		EventBus.objects_unlocked.emit(scenes)


func _instantiate_projectile(scene: PackedScene) -> RigidBody3D:
	var instance := scene.instantiate()
	if not (instance is RigidBody3D):
		push_error("LaunchObjectComponent: Projectile scene root must be a RigidBody3D!")
		instance.queue_free()
		return null

	return instance as RigidBody3D


func _setup_transform_and_scale(projectile: RigidBody3D, side_offset: float, up_offset: float = 0.0) -> void:
	var scale_factor := randf_range(min_scale, max_scale)
	for child in projectile.get_children():
		if child is Node3D:
			# Scale the position too, so an off-centre collision box stays lined up with the mesh.
			child.position *= scale_factor
			child.scale = Vector3.ONE * scale_factor
	var start := global_transform.orthonormalized().translated_local(Vector3(side_offset, up_offset, 0.0))
	start.origin += -global_transform.basis.z.normalized() * _get_clearance_offset(projectile)
	projectile.global_transform = start


func _setup_physics(projectile: RigidBody3D, fan: Vector2 = Vector2.ZERO) -> void:
	projectile.gravity_scale = 0.0
	projectile.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	projectile.linear_damp = launch_speed / maxf(target_stop_distance, 0.1)
	projectile.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	projectile.angular_damp = angular_damp
	projectile.linear_velocity = _calculate_launch_velocity(fan)
	projectile.angular_velocity = _generate_random_spin()


func _calculate_launch_velocity(fan: Vector2 = Vector2.ZERO) -> Vector3:
	var forward_dir = - global_transform.basis.z.normalized()
	if fan != Vector2.ZERO:
		# Turned outward: right by fan.x (about the up axis, negative turns right), up by fan.y.
		forward_dir = forward_dir.rotated(global_transform.basis.y.normalized(), -fan.x)
		forward_dir = forward_dir.rotated(global_transform.basis.x.normalized(), fan.y)

	if spread_degrees > 0.0:
		var spread_rad := deg_to_rad(spread_degrees)
		var pitch_offset := randf_range(-spread_rad, spread_rad)
		var yaw_offset := randf_range(-spread_rad, spread_rad)

		var local_x := global_transform.basis.x.normalized()
		var local_y := global_transform.basis.y.normalized()

		forward_dir = forward_dir.rotated(local_x, pitch_offset)
		forward_dir = forward_dir.rotated(local_y, yaw_offset)

	var launch_velocity = forward_dir * launch_speed

	if player_ship:
		launch_velocity += player_ship.velocity * ship_velocity_carry_over

	return launch_velocity


func _generate_random_spin() -> Vector3:
	var random_axis := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		).normalized()
	var spin_speed := randf_range(min_spin_speed, max_spin_speed)
	return random_axis * spin_speed
