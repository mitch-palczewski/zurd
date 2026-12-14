extends "res://tests/test_case.gd"

## The Threat Level in the game world and the Pursuit Zurds it sends (plan
## 2026-11-22-pursuit-zurds): what raises it, where they spawn, the cap on each level, how they hunt,
## and how they leave. The world has no terrain; the ship hovers at a height of 100 m.

const FOOD := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func test_provocations_raise_the_threat() -> void:
	await _setup()
	var threat := director.threat
	var grazer := director.spawn_zurd(ship.global_position + Vector3(60.0, 0.0, 0.0))
	EventBus.object_launched.emit(null)
	check_equal(threat.score, threat.launch_score, "a launch a Zurd sees adds to it")
	var before := threat.score
	EventBus.zurd_state_changed.emit(grazer, true)
	check_equal(threat.score, before, "a Zurd turning Hostile adds nothing: the level makes it Hostile, not the other way round")
	before = threat.score
	EventBus.zurd_state_changed.emit(grazer, false)
	check_equal(threat.score, before, "a Zurd calming down doesn't")
	EventBus.zurd_stunned.emit(grazer)
	check_equal(threat.score, before + threat.stun_score, "a stun adds to it")
	before = threat.score
	EventBus.zurd_dispatched.emit(grazer)
	check_equal(threat.score, before + threat.dispatch_score, "dispatching a Zurd adds a little")


func test_a_launch_no_zurd_sees_adds_nothing() -> void:
	await _setup()
	director.spawn_zurd(ship.global_position + Vector3(5000.0, 0.0, 0.0))
	EventBus.object_launched.emit(null)
	check_equal(director.threat.score, 0.0, "no Zurd in sight of the ship, no Threat")


func test_pursuit_zurds_spawn_near_the_ship_out_of_view() -> void:
	await _setup()
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000.0, 10.0, 4000.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = 1
	world.add_child(floor_body)
	floor_body.global_position = Vector3(0.0, 90.0, 0.0)
	await wait_physics(2)
	var camera := get_viewport().get_camera_3d()
	check(camera != null, "set-up: the ship's camera is active")
	var from := ship.global_position
	var found := true
	var hidden := true
	var near := true
	var above := true
	for i in 100:
		var at := director.find_pursuit_spawn()
		if not at.is_finite():
			found = false
			continue
		hidden = hidden and not camera.is_position_in_frustum(at)
		var distance := Vector2(at.x - from.x, at.z - from.z).length()
		near = near and distance >= director.pursuit_spawn_distance.x - 0.01 and distance <= director.pursuit_spawn_distance.y + 0.01
		above = above and at.y >= 95.0 + director.spawn_ground_clearance - 0.01
	check(found, "it finds a spot")
	check(hidden, "every spot is outside the camera's view")
	check(near, "within its distance of the ship")
	check(above, "and clear of the ground")


func test_waves_fill_up_to_the_level_cap() -> void:
	await _setup()
	var threat := director.threat
	director.pursuit_first_wave_delay = 0.0
	threat.quiet_time = 1000.0
	threat.wave_intervals[4] = 0.2
	check_equal(director.get_pursuit_zurds().size(), 0, "none before the Threat rises")
	threat.add(threat.level_scores[4])
	var levels := watch(EventBus.threat_level_changed)
	var cap := threat.pursuit_caps[4]
	var filled := await wait_until(func() -> bool: return director.get_pursuit_zurds().size() == cap, 5.0)
	check(filled, "waves arrive until the level's cap (%d of %d)" % [director.get_pursuit_zurds().size(), cap])
	check_equal(levels.size(), 1, "the level change is announced once")
	var most := 0
	for frame in 90:
		await get_tree().physics_frame
		most = maxi(most, director.get_pursuit_zurds().size())
	check(most <= cap, "and never past it (%d at most)" % most)
	check(director.get_pursuit_zurds().all(func(zurd: Zurd) -> bool: return zurd.is_hostile), "they are Hostile")


func test_pursuit_zurd_goes_for_food_by_the_ship_then_stays_close() -> void:
	await _setup()
	# A level that sends Pursuit Zurds (3), with no waves, so this Zurd is the only one.
	director.threat.quiet_time = 1000.0
	director.threat.wave_sizes[3] = 0
	director.threat.add(director.threat.level_scores[3])
	var pursuer := director.spawn_zurd(ship.global_position + Vector3(150.0, 0.0, 0.0), director.pursuit_role)
	# Level 3 unlocks charges; this test is about its spot, not ship attacks.
	pursuer.ship_attack_chance = 0.0
	var food := spawn_object(FOOD, ship.global_position + Vector3(0.0, 0.0, -60.0), 0.3)
	var hunting := await wait_until(func() -> bool: return pursuer.get_target() == food, 2.0)
	check(hunting and pursuer.is_hostile, "it hunts the loose object by the ship")
	check(await wait_until_freed(food, 30.0), "and eats it")
	var reach := pursuer.ship_distance + pursuer.role.home_radius * 2.5
	var flat_distance := func() -> float: return Vector2(pursuer.global_position.x - ship.global_position.x, pursuer.global_position.z - ship.global_position.z).length()
	var close := await wait_until(func() -> bool: return pursuer.global_position.distance_to(pursuer.get_ship_spot()) <= pursuer.role.home_radius * 2.5, 15.0)
	check(close, "with nothing to eat it flies to its spot by the ship")
	check(flat_distance.call() <= reach, "close to the ship across the map")


func test_a_dispatched_pursuit_zurd_is_gone_for_good() -> void:
	await _setup()
	# A level that allows one, with no waves, so it isn't sent away before the swat.
	director.threat.quiet_time = 1000.0
	director.threat.wave_sizes[3] = 0
	director.threat.add(director.threat.level_scores[3])
	var pursuer := director.spawn_zurd(ship.global_position + Vector3(100.0, 0.0, 0.0), director.pursuit_role)
	pursuer.blast_drift_time = Vector2(0.5, 0.5)
	await wait_physics(2)
	pursuer.dispatch_swats = 1
	pursuer.take_swat(Vector3.RIGHT)
	check(pursuer.is_dispatched() and not pursuer.is_hostile, "its last swat dispatches it, calm")
	check_equal(director.get_pursuit_zurds().size(), 0, "it no longer counts as pursuing")
	check_equal(director.get_respawns_due(), 0, "and isn't replaced: the Threat's waves send Pursuit Zurds")
	check(await wait_until_freed(pursuer, 15.0), "it despawns")


func test_dispatching_a_pursuit_zurd_holds_back_the_next_wave() -> void:
	# Plan 2026-12-07-slower-pursuit-refills: a dispatch buys a breather, whatever the wave clock says.
	await _setup()
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.wave_intervals[3] = 0.1
	director.pursuit_first_wave_delay = 0.0
	director.pursuit_dispatch_wait = 1.5
	threat.add(threat.level_scores[3])
	var pursuer := director.spawn_zurd(ship.global_position + Vector3(100.0, 0.0, 0.0), director.pursuit_role)
	await wait_physics(2)
	check_equal(director.get_pursuit_zurds().size(), 1, "set-up: one pursuer fills the cap")
	pursuer.dispatch_swats = 1
	pursuer.take_swat(Vector3.RIGHT)
	check(pursuer.is_dispatched(), "set-up: it is dispatched")
	var most := 0
	for frame in 72:
		await get_tree().physics_frame
		most = maxi(most, director.get_pursuit_zurds().size())
	check_equal(most, 0, "no wave comes during the wait, though the wave clock is due")
	var refilled := await wait_until(func() -> bool: return director.get_pursuit_zurds().size() == 1, 5.0)
	check(refilled, "after the wait the next wave comes")


func test_extra_pursuit_zurds_leave_when_the_level_falls() -> void:
	await _setup()
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 0.0
	threat.add(threat.level_scores[3])
	for i in threat.pursuit_caps[3]:
		var zurd := director.spawn_pursuit()
		zurd.leave_distance = 300.0
	await wait_physics(2)
	var cap := threat.pursuit_caps[1]
	threat.score = threat.level_scores[1]
	var fell := await wait_until(func() -> bool: return director.get_pursuit_zurds().size() == cap, 2.0)
	check(fell, "the level falling sends the extras away, leaving its cap")
	var leavers := director.get_zurds_with_role(director.pursuit_role).filter(func(zurd: Zurd) -> bool: return zurd.is_leaving())
	check_equal(leavers.size(), threat.pursuit_caps[3] - cap, "the rest are leaving")
	check(await wait_until_freed(leavers[0], 30.0), "and despawn")


func _setup() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	director.start_threat()
	await wait_physics(1)


func test_building_always_smells() -> void:
	# Plan 2026-12-14-scent: each of the players' objects joining a sculpture raises the wanted score,
	# with no Zurd anywhere to see it; not during the calm after a blast.
	await _setup()
	var threat := director.threat
	check(director.get_zurds().is_empty(), "set-up: no Zurd to see it")
	EventBus.launched_object_joined.emit(null)
	check_equal(threat.score, threat.join_score, "a launched object joining a sculpture adds join_score")
	EventBus.launched_object_joined.emit(null)
	check_equal(threat.score, threat.join_score * 2.0, "every join adds again")
	director.cloud_blast()
	EventBus.launched_object_joined.emit(null)
	check_equal(threat.score, 0.0, "but not during the calm after a cloud's blast")
