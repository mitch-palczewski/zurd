class_name LaunchObjectComponent
extends Node3D

## The ship's one launcher, at the middle of the ship. Every launch flies straight ahead. Launch
## buttons ([LaunchStation]) call [method launch_object], from the middle or from their own side;
## this node holds the object catalog and owns the launch physics.

## Meta on every object this launcher fires, so the sculpture can tell the players' objects from
## ones knocked loose (plan 2026-11-25-fewer-hostiles-and-fuse-flash).
const LAUNCHED_META := &"player_launched"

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


@export_group("References")
@export var player_ship: CharacterBody3D


## Launches [param scene], or a random object from [member catalog] when it is null. The object
## carries its catalog group as meta ([constant ObjectCatalog.GROUP_META]). [param side_offset]
## moves the start point sideways from this node (positive is right), for a station's own launch
## point (Launch-Station Design Doc §5).
func launch_object(scene: PackedScene = null, side_offset: float = 0.0) -> void:
	var entry: ObjectCatalogEntry = null
	if scene == null:
		entry = _pick_random_entry()
		if entry == null:
			return
		scene = entry.scene
	elif catalog:
		entry = catalog.find_entry(scene)

	var projectile := _instantiate_projectile(scene)
	if projectile == null:
		return
	projectile.set_meta(ObjectCatalog.GROUP_META, entry.group if entry else ObjectCatalog.DEFAULT_GROUP)
	projectile.set_meta(LAUNCHED_META, true)

	_setup_transform_and_scale(projectile, side_offset)
	_setup_physics(projectile)

	if player_ship:
		projectile.add_collision_exception_with(player_ship)

	EventBus.spawn_requested.emit(projectile)
	ObjectTracker.register_object(projectile)
	EventBus.object_launched.emit(projectile)

	if player_ship:
		_re_enable_player_collision_when_clear(projectile)


## The number of objects a station can step through: the catalog's usable entries.
func get_object_count() -> int:
	return catalog.size() if catalog else 0


## A random usable catalog index, each equally likely (like a random launch); -1 when there is none.
func pick_random_index() -> int:
	var entry := _pick_random_entry()
	return catalog.get_usable_entries().find(entry) if entry else -1


## The scene of the catalog's usable entry at [param index], or null when it's out of range.
func get_object_scene(index: int) -> PackedScene:
	var entry: ObjectCatalogEntry = catalog.get_entry(index) if catalog else null
	return entry.scene if entry else null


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
	var entry: ObjectCatalogEntry = catalog.pick_random()
	if entry == null:
		push_warning("LaunchObjectComponent: The object catalog has no objects with a scene.")
	return entry


func _instantiate_projectile(scene: PackedScene) -> RigidBody3D:
	var instance := scene.instantiate()
	if not (instance is RigidBody3D):
		push_error("LaunchObjectComponent: Projectile scene root must be a RigidBody3D!")
		instance.queue_free()
		return null

	return instance as RigidBody3D


func _setup_transform_and_scale(projectile: RigidBody3D, side_offset: float) -> void:
	var scale_factor := randf_range(min_scale, max_scale)
	for child in projectile.get_children():
		if child is Node3D:
			# Scale the position too, so an off-centre collision box stays lined up with the mesh.
			child.position *= scale_factor
			child.scale = Vector3.ONE * scale_factor
	var start := global_transform.orthonormalized().translated_local(Vector3(side_offset, 0.0, 0.0))
	start.origin += -global_transform.basis.z.normalized() * _get_clearance_offset(projectile)
	projectile.global_transform = start


func _setup_physics(projectile: RigidBody3D) -> void:
	projectile.gravity_scale = 0.0
	projectile.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	projectile.linear_damp = launch_speed / maxf(target_stop_distance, 0.1)
	projectile.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	projectile.angular_damp = angular_damp
	projectile.linear_velocity = _calculate_launch_velocity()
	projectile.angular_velocity = _generate_random_spin()


func _calculate_launch_velocity() -> Vector3:
	var forward_dir = - global_transform.basis.z.normalized()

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
