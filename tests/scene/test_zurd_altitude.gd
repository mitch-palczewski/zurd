extends "res://tests/test_case.gd"

## Zurds choose their own height (plan 2026-11-22-zurd-independent-altitude): Shadows and Pursuit Zurds
## follow the ship across the map but not up and down, Grazer packs drift, and driven-off Zurds climb
## or dive. The world has no terrain unless a test adds it; the ship hovers at a height of 100 m.

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func test_zurds_by_the_ship_do_not_rise_with_it() -> void:
	await _setup()
	for role in [director.shadow_role, director.pursuit_role]:
		var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -150.0), role)
		zurd.movement_component.wander_speed = 0.0
		zurd.cruise_speed = 0.0
		zurd.cruise_left = 1000.0
		zurd.global_position = zurd.get_ship_spot()
		await wait_physics(2)
		var zurd_start := zurd.global_position.y
		var ship_start := ship.global_position.y
		hold(&"ship_rise")
		await wait_seconds(1.5)
		release(&"ship_rise")
		check(ship.global_position.y - ship_start >= 5.0, "set-up: the ship rises")
		check_near(zurd.global_position.y, zurd_start, 1.0, "a %s keeps its own height" % zurd.get_role_name())
		zurd.free()
		await wait_physics(1)


func test_its_spot_follows_the_ship_across_the_map_only() -> void:
	await _setup()
	var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -150.0), director.shadow_role)
	zurd.cruise_speed = 0.0
	zurd.cruise_left = 1000.0
	var before := zurd.get_ship_spot()
	ship.global_position += Vector3(50.0, 40.0, 0.0)
	var after := zurd.get_ship_spot()
	check_near(after.x - before.x, 50.0, 0.01, "its spot moves with the ship across the map")
	check_near(after.y, before.y, 0.01, "but not up with it")


func test_each_zurd_picks_its_own_height_near_the_ship() -> void:
	await _setup()
	var zurds: Array[Zurd] = []
	for i in 6:
		var zurd := director.spawn_zurd(ship.global_position + Vector3(40.0 * i, 0.0, -200.0), director.shadow_role)
		zurd.cruise_left = 0.0
		zurds.append(zurd)
	await wait_physics(2)
	var different := false
	var near := true
	for zurd in zurds:
		different = different or not is_equal_approx(zurd.cruise_goal, zurds[0].cruise_goal)
		near = near and absf(zurd.cruise_goal - ship.global_position.y) <= zurd.role.height_range + 0.01
	check(different, "they choose different heights")
	check(near, "each within its range of the ship")


func test_a_zurd_left_far_below_closes_the_gap() -> void:
	await _setup()
	var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -150.0), director.shadow_role)
	zurd.cruise_speed = 100.0
	zurd.cruise_left = 1000.0
	ship.global_position.y += 300.0
	var closed := await wait_until(func() -> bool: return absf(zurd.cruise_y - ship.global_position.y) <= zurd.role.height_range + 1.0, 8.0)
	check(closed, "a ship far above makes it pick a height near the ship")


func test_its_height_stays_above_the_ground() -> void:
	await _setup()
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000.0, 10.0, 4000.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = 1
	world.add_child(floor_body)
	floor_body.global_position = Vector3(0.0, 40.0, 0.0)
	await wait_physics(2)
	var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -150.0), director.shadow_role)
	zurd.cruise_speed = 100.0
	zurd.cruise_left = 1000.0
	zurd.cruise_goal = 0.0
	await wait_seconds(1.5)
	check(zurd.cruise_y >= 45.0 + zurd.movement_component.ground_clearance - 0.01, "its height never goes below its ground clearance (%.1f m)" % zurd.cruise_y)


func test_a_roaming_pack_drifts_up_and_down() -> void:
	await _setup()
	director.pack_height_speed = 40.0
	director.pack_height_interval = Vector2(0.5, 0.5)
	var start := Vector3(300.0, 100.0, 0.0)
	var pack := director.add_pack(start)
	var moved := 0.0
	for frame in 5 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		moved = maxf(moved, absf(director.get_pack_center(pack).y - start.y))
	check(moved >= 5.0, "its middle changes height (%.0f m)" % moved)
	check(moved <= director.pack_height_drift + 1.0, "within its drift")


func test_a_driven_off_zurd_climbs_or_dives() -> void:
	await _setup()
	var zurd := director.spawn_zurd(ship.global_position + Vector3(120.0, 0.0, 0.0))
	await wait_physics(2)
	zurd.drive_off_swats = 1
	# Far enough that it is still fleeing when the measurement ends.
	zurd.retreat_distance = 1000.0
	zurd.take_swat(Vector3.RIGHT)
	await wait_seconds(zurd.drive_off_throw_time)
	var start := zurd.global_position
	await wait_seconds(2.0)
	var rise := zurd.global_position.y - start.y
	var across := Vector2(zurd.global_position.x - start.x, zurd.global_position.z - start.z).length()
	check(absf(rise) >= 5.0, "it leaves at an angle (%.1f m)" % rise)
	check(absf(rise) <= across * zurd.retreat_climb.y * 1.5 + 1.0,
			"a shallow one, so it stays in view a little longer (%.1f m up or down over %.0f m)" % [rise, across])


func _setup() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	await wait_physics(1)
