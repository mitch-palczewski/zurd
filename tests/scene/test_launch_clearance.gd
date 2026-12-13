extends "res://tests/test_case.gd"

## Launched objects start clear of the ship's camera at any size, and the ship collides with them
## from then on (plan 2026-11-22-launch-indicator-and-camera). The world has no terrain.

var world: Node3D
var ship: PlayerShip
var launcher: LaunchObjectComponent
var launched: Array


func before_each() -> void:
	world = await load_world(false)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 1000.0, 0.0)
	launcher = ship.get_node(^"LaunchMuzzle")
	launched = []
	listen(EventBus.object_launched, func(body: RigidBody3D) -> void: launched.append(body))
	await wait_physics(1)


func test_the_largest_size_of_every_object_starts_clear_of_the_camera() -> void:
	launcher.min_scale = launcher.max_scale
	launcher.unlock_all() # Every catalog object, not just the starters (plan 2026-12-12-object-unlocks).
	var query := PhysicsPointQueryParameters3D.new()
	query.collision_mask = 4
	var space := ship.get_world_3d().direct_space_state
	var inside := PackedStringArray()
	for index in launcher.get_object_count():
		launched.clear()
		var scene := launcher.get_object_scene(index)
		launcher.launch_object(scene)
		var body: RigidBody3D = launched[0]
		for frame in 8:
			await get_tree().physics_frame
			query.position = ship.camera.global_position
			if space.intersect_point(query, 8).any(func(hit: Dictionary) -> bool: return hit["collider"] == body):
				inside.append(scene.resource_path.get_file())
				break
		body.free()
		await get_tree().physics_frame
	check(inside.is_empty(), "no object starts around the camera: %s" % ", ".join(inside))


func test_the_ship_collides_with_an_object_right_after_launch() -> void:
	launcher.launch_object(launcher.get_object_scene(0))
	var body: RigidBody3D = launched[0]
	await wait_physics(3)
	check(not body.get_collision_exceptions().has(ship), "it no longer ignores the ship")
