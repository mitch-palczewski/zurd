extends "res://tests/test_case.gd"

## A swat throws a Zurd back with a tumble, and the Zurd's body collider covers its head, so the ship's
## camera can't fly inside the model (plan 2026-11-22-pursuit-playtest-tuning). The world has no
## terrain; the ship hovers at a height of 100 m.

const AREA := Vector3(300.0, 100.0, 0.0)

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func test_a_swat_throws_a_zurd_back_tumbling() -> void:
	await _setup()
	var zurd := director.spawn_zurd(AREA)
	zurd.movement_component.wander_speed = 0.0
	zurd.drive_off_swats = 10
	await wait_physics(2)
	var start := zurd.global_position
	var facing := zurd.global_basis
	zurd.take_swat(Vector3.RIGHT * 120.0)
	check(zurd.is_stunned(), "set-up: the swat stuns it")
	await wait_physics(10)
	check(not zurd.global_basis.is_equal_approx(facing), "it tumbles")
	await wait_until(func() -> bool: return not zurd.is_stunned(), zurd.stun_time + 0.5)
	var thrown := zurd.global_position.x - start.x
	check(thrown >= 25.0, "it is thrown well back along the swat (%.0f m)" % thrown)


func test_the_last_swat_throws_it_before_it_flees() -> void:
	await _setup()
	var zurd := director.spawn_zurd(AREA)
	await wait_physics(2)
	zurd.drive_off_swats = 1
	var start := zurd.global_position
	zurd.take_swat(Vector3.RIGHT * 120.0)
	check(zurd.is_driven_off(), "the last swat drives it off")
	await wait_seconds(zurd.drive_off_throw_time)
	check(zurd.global_position.x - start.x >= 15.0, "it is thrown back first (%.0f m)" % (zurd.global_position.x - start.x))
	var away := func() -> bool: return Vector2(zurd.global_position.x - ship.global_position.x, zurd.global_position.z - ship.global_position.z).length() >= zurd.retreat_distance
	check(await wait_until(away, 10.0), "then flies away from the ship")


func test_the_body_collider_covers_the_head() -> void:
	await _setup()
	var zurd := director.spawn_zurd(AREA)
	zurd.set_size(1.0)
	await wait_physics(1)
	var mesh_node := zurd.body_mesh
	var shape_node := zurd.get_node(^"CollisionShape3D") as CollisionShape3D
	var radius := (shape_node.shape as SphereShape3D).radius
	var outside := 0
	for vertex in mesh_node.mesh.get_faces():
		if (mesh_node.transform * vertex).distance_to(shape_node.position) > radius:
			outside += 1
	check_equal(outside, 0, "every point of the head model is inside the collider")
	zurd.set_size(2.0)
	check_near((shape_node.shape as SphereShape3D).radius, radius * 2.0, 0.01, "and it grows with the Zurd")


func test_the_camera_stays_outside_a_zurd_it_flies_into() -> void:
	await _setup()
	var ahead := -ship.global_basis.z
	var zurd := director.spawn_zurd(ship.global_position + ahead * 45.0)
	zurd.movement_component.wander_speed = 0.0
	zurd.movement_component.ship_space = 0.0
	zurd.drive_off_swats = 100
	var shape_node := zurd.get_node(^"CollisionShape3D") as CollisionShape3D
	var mesh_reach := 0.0
	for vertex in zurd.body_mesh.mesh.get_faces():
		mesh_reach = maxf(mesh_reach, (zurd.body_mesh.transform * vertex).distance_to(shape_node.position))
	var camera := ship.camera
	var closest := INF
	hold(&"ship_forward")
	for frame in 240:
		await get_tree().physics_frame
		closest = minf(closest, camera.global_position.distance_to(shape_node.global_position))
		if zurd.swats > 0:
			break
	release(&"ship_forward")
	check(zurd.swats > 0, "the ship rams the Zurd")
	check(closest >= mesh_reach, "its camera stays outside the head model (%.2f m from the middle, model reaches %.2f m)" % [closest, mesh_reach])


func test_a_swat_reaches_its_range_and_no_farther() -> void:
	await _setup()
	var ahead := -ship.camera.global_basis.z
	var emitter: SwatEmitter = ship.get_node(^"SwatEmitter")
	var near := director.spawn_zurd(ship.camera.global_position + ahead * (emitter.max_range - 10.0))
	near.movement_component.wander_speed = 0.0
	near.drive_off_swats = 10
	await wait_physics(2)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	check(await wait_until(func() -> bool: return near.swats > 0, 1.5), "a swat hits a Zurd just inside its range")
	near.free()
	await wait_physics(2)
	var far := director.spawn_zurd(ship.camera.global_position + ahead * (emitter.max_range + 25.0))
	far.movement_component.wander_speed = 0.0
	await wait_physics(2)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_seconds(1.5)
	check_equal(far.swats, 0, "and misses one beyond it")


func test_the_swat_button_swats_straight_ahead() -> void:
	await _setup()
	var swats := watch(EventBus.swat_requested)
	var press := InputEventAction.new()
	press.action = &"ship_swat_ahead"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_frames(3)
	if check_equal(swats.size(), 1, "the button fires one swat"):
		check_equal(swats[0][0], Vector2(0.5, 0.5), "from the middle of the view")
	var release_event := InputEventAction.new()
	release_event.action = &"ship_swat_ahead"
	release_event.pressed = false
	Input.parse_input_event(release_event)
	await wait_frames(2)
	check(InputMap.action_get_events(&"ship_swat_ahead").any(func(event: InputEvent) -> bool: return event is InputEventKey and event.physical_keycode == KEY_E), "E is bound to it")
	var standard := ControllerProfile.create_built_in()[0]
	check(standard.bindings[&"ship_swat_ahead"].has(ControllerProfile.button(JOY_BUTTON_A)), "and A on the standard gamepad")
	check(not standard.bindings[&"ship_sink"].has(ControllerProfile.button(JOY_BUTTON_A)), "A no longer sinks")
	check(standard.bindings[&"ship_sink"].has(ControllerProfile.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)), "the left trigger still does")


func _setup() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	await wait_physics(1)
