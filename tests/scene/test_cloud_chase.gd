extends "res://tests/test_case.gd"

## A new cloud (Zurd Core Design Doc §12.5, plan 2026-12-12-cloud-chase-returns): every Zurd near it,
## seen or not, of every role, chases it, snapping at it and bouncing off tumbling, then gives up and
## goes home. The Threat score is halved (plan 2026-12-06-fluid-zurd-progression), nothing else is
## cleared, and no Zurds come during the calm that follows; then the cast is topped up out of view.
## The world has no terrain. The ship hovers at 100 m.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip
var camera: Camera3D


func before_each() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	await wait_physics(2)
	camera = get_viewport().get_camera_3d()
	get_mass_manager(world).cloud_threshold_count = 3


# ==============================================================================
# THE CHASE
# ==============================================================================

func test_zurds_near_a_new_cloud_chase_it_then_go_home() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var chaser := director.spawn_zurd(at + Vector3(60.0, 0.0, 0.0), director.grazer_role)
	var home := at + Vector3(300.0, 0.0, 0.0)
	chaser.pack_center = home
	var food := spawn_object(OTHER, at + Vector3(100.0, 0.0, 0.0))
	chaser.anger.decay_rate = 0.0
	chaser.anger.value = 1.0
	var bystander := director.spawn_zurd(at + Vector3(0.0, 0.0, director.chase_radius + 100.0), director.grazer_role)
	bystander.movement_component.wander_speed = 0.0
	bystander.anger.decay_rate = 0.0
	bystander.anger.value = 0.5
	await wait_until(func() -> bool: return chaser.is_hostile and chaser.get_target() == food, 2.0)
	check(chaser.is_hostile and chaser.get_target() == food, "set-up: a Hostile Zurd going after food")
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	food.queue_free()
	check(chaser.is_chasing_cloud(), "a Zurd near a new cloud chases it")
	check(not chaser.is_hostile and chaser.get_target() == null, "dropping its hostility and its target")
	check(chaser.anger.value <= chaser.anger.calm_threshold, "its anger falls to the calm threshold")
	check(not bystander.is_chasing_cloud() and is_equal_approx(bystander.anger.value, 0.5),
			"one beyond the chase radius carries on")
	var bounced := await wait_until(func() -> bool: return chaser.cloud_bounces > 0, chaser.get_chase_length())
	check(bounced, "it reaches the cloud and bounces off it")
	check_equal(sculpture.get_part_count(), 3, "it can't eat the cloud")
	var gave_up := await wait_until(func() -> bool: return not chaser.is_chasing_cloud(), chaser.get_chase_length() + 0.5)
	check(gave_up, "after its chase time it gives up")
	var away := _ground_distance(chaser, home)
	await wait_seconds(3.0)
	check(_ground_distance(chaser, home) < away - 20.0,
			"and heads home (%.0f m from home, was %.0f m)" % [_ground_distance(chaser, home), away])


func test_each_chase_lasts_its_own_time_within_the_range() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurds: Array[Zurd] = []
	for i in 5:
		zurds.append(director.spawn_zurd(at + Vector3(30.0 + i * 15.0, 0.0, 0.0), director.grazer_role))
	await wait_physics(1)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(zurds.all(func(zurd: Zurd) -> bool: return zurd.is_chasing_cloud()), "set-up: they all chase the cloud")
	var lengths: Array[float] = []
	for zurd in zurds:
		lengths.append(zurd.get_chase_length())
	var range_of := zurds[0].chase_time
	check(lengths.all(func(length: float) -> bool: return length >= range_of.x and length <= range_of.y),
			"each chase lasts between %.0f and %.0f s (%s)" % [range_of.x, range_of.y, str(lengths)])
	check(lengths.max() > lengths.min(), "rolled per Zurd, so they don't all give up at once")


func test_a_zurd_the_cloud_is_out_of_sight_of_still_chases_it() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(at + Vector3(0.0, 0.0, 200.0), director.grazer_role)
	zurd.sight_component.sight_radius = 10.0
	await wait_physics(1)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	check(not zurd.can_see(sculpture.get_cloud_body().global_position), "set-up: it can't see the cloud")
	check(zurd.is_chasing_cloud(), "it chases the cloud all the same")


func test_every_role_chases_and_pursuit_zurds_hunt_again_after() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurds: Array[Zurd] = []
	for role in [director.grazer_role, director.shadow_role, director.pursuit_role]:
		zurds.append(director.spawn_zurd(at + Vector3(randf_range(-40.0, 40.0), 0.0, 80.0), role))
	var pursuer := zurds[2]
	pursuer.chase_time = Vector2(1.0, 1.0)
	await wait_until(func() -> bool: return pursuer.is_hostile, 1.0)
	check(pursuer.is_hostile, "set-up: the Pursuit Zurd is Hostile")
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	check(zurds.all(func(zurd: Zurd) -> bool: return zurd.is_chasing_cloud()), "a Grazer, a Shadow and a Pursuit Zurd all chase it")
	check(not pursuer.is_hostile, "even the Pursuit Zurd drops its hostility")
	check(await wait_until(func() -> bool: return not pursuer.is_chasing_cloud(), 2.0), "set-up: its chase ends")
	check(await wait_until(func() -> bool: return pursuer.is_hostile, 1.0), "then it's Hostile again")


func test_it_snaps_at_the_cloud_and_tumbles_off() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(at + Vector3(40.0, 0.0, 0.0), director.grazer_role)
	await wait_physics(1)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(zurd.is_chasing_cloud(), "set-up: it chases the cloud")
	var bounced := await wait_until(func() -> bool: return zurd.cloud_bounces > 0, zurd.get_chase_length())
	check(bounced, "set-up: it reaches the cloud")
	var rest := zurd._base_mesh_scale * zurd.size
	var basis_at_bounce := zurd.global_basis
	check(zurd.is_snapping(), "it snaps as it reaches the cloud")
	check(_is_inside_cloud(sculpture, zurd.get_last_bite_point()),
			"with its mouth inside the cloud itself, not in the air around it")
	await wait_physics(3)
	check(zurd.body_mesh.scale.y < rest.y - 0.01, "its body squashes in the snap")
	check(zurd.global_basis.get_euler().distance_to(basis_at_bounce.get_euler()) > 0.1, "it tumbles as it bounces off")
	check(zurd.velocity.length() > 1.0, "moving away from the cloud")
	await wait_seconds(zurd.snap_time + 0.1)
	check(not zurd.is_snapping() and zurd.body_mesh.scale.is_equal_approx(rest), "then its body springs back to its size")


func test_even_a_big_zurd_keeps_up_with_the_rising_cloud() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(at + Vector3(40.0, 0.0, 0.0), director.grazer_role)
	zurd.set_size(zurd.max_size)
	await wait_physics(1)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(zurd.is_chasing_cloud(), "set-up: it chases the cloud")
	await wait_seconds(zurd.chase_time.x * 0.6)
	var cloud_speed := zurd.get_chased_cloud_velocity().length()
	check(cloud_speed > zurd.chase_speed * zurd.get_speed_factor(),
			"set-up: the cloud now climbs faster than the Zurd flies by itself (%.0f m/s)" % cloud_speed)
	var bounces := zurd.cloud_bounces
	var more := await wait_until(func() -> bool: return zurd.cloud_bounces > bounces, zurd.chase_time.x * 0.35)
	check(more, "it still reaches the cloud and bounces off it, late in the chase")


func test_a_rising_cloud_sweeps_up_zurds_it_passes_in_sight() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	var center := sculpture.get_cloud_body().global_position
	# Spawned after the cloud formed, so none of them chased it from the start.
	var passed := _spawn_still(center + Vector3(80.0, 0.0, 0.0))
	var blind := _spawn_still(center + Vector3(0.0, 0.0, 80.0))
	blind.sight_component.sight_radius = 10.0
	var below := _spawn_still(center + Vector3(0.0, -(director.chase_radius + 100.0), 0.0))
	check(below.can_see(center), "set-up: the one far below sees the cloud overhead")
	await wait_seconds(0.6)
	check(passed.is_chasing_cloud(), "a Zurd that sees the rising cloud near it joins the chase")
	check(not blind.is_chasing_cloud(), "one near it that can't see it doesn't")
	check(not below.is_chasing_cloud(), "nor does one that sees it but is too far below")


func test_a_zurd_that_gave_up_rejoins_only_after_its_rest() -> void:
	director.chase_radius = 5000.0
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(at + Vector3(40.0, 0.0, 0.0), director.grazer_role)
	zurd.sight_component.sight_radius = 5000.0
	zurd.chase_time = Vector2(1.0, 1.0)
	zurd.chase_rest = 2.0
	await wait_physics(1)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(zurd.is_chasing_cloud(), "set-up: it chases the cloud")
	check(await wait_until(func() -> bool: return not zurd.is_chasing_cloud(), 2.0), "set-up: it gives up")
	await wait_seconds(1.5)
	check(not zurd.is_chasing_cloud(), "it doesn't chase the same cloud again during its rest")
	check(await wait_until(func() -> bool: return zurd.is_chasing_cloud(), 1.5), "after its rest, the still-rising cloud sets it chasing again")


func test_a_cloud_in_its_orbit_picks_up_no_one() -> void:
	var sky := get_tree().get_first_node_in_group(CloudSky.GROUP) as CloudSky
	check(sky != null, "set-up: the world has its cloud sky")
	sky.rise_time = 0.5
	var sculpture := await _make_sculpture(_cloud_spot())
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	await wait_seconds(sky.rise_delay + sky.rise_time + 0.3)
	check_equal(sky.get_rise(sky.clouds[-1]), 1.0, "set-up: the cloud has arrived in its orbit")
	var zurd := _spawn_still(sculpture.get_cloud_body().global_position + Vector3(60.0, 0.0, 0.0))
	await wait_seconds(0.6)
	check(not zurd.is_chasing_cloud(), "a Zurd beside a cloud in its orbit doesn't chase it")


func test_a_latched_zurd_lets_go_of_the_ship_to_chase() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(ship.global_position + Vector3(25.0, 0.0, 0.0), director.shadow_role)
	zurd.anger.decay_rate = 0.0
	zurd.anger.value = 1.0
	await wait_until(func() -> bool: return zurd.is_hostile, 1.0)
	zurd._latch(ship)
	await wait_physics(1)
	check(zurd.is_latched(), "set-up: it is latched onto the ship")
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	check(zurd.is_chasing_cloud() and not zurd.is_latched(), "it lets go of the ship to chase the cloud")


func test_a_driven_off_zurd_ignores_the_cloud() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(at + Vector3(60.0, 0.0, 0.0), director.grazer_role)
	await wait_physics(1)
	zurd.drive_off_swats = 1
	zurd.take_swat(Vector3.RIGHT * 10.0)
	check(zurd.is_driven_off(), "set-up: it is driven off")
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(sculpture.is_cloud, "set-up: the sculpture became a cloud")
	check(not zurd.is_chasing_cloud(), "a driven-off Zurd doesn't chase it")


func test_a_chasing_zurd_takes_no_food_and_no_launches() -> void:
	var at := _cloud_spot()
	var sculpture := await _make_sculpture(at)
	var zurd := director.spawn_zurd(at + Vector3(60.0, 0.0, 0.0), director.grazer_role)
	await wait_physics(1)
	_add_to(sculpture, THIRD)
	await wait_physics(2)
	check(zurd.is_chasing_cloud(), "set-up: it chases the cloud")
	var thrown := spawn_object(SLAB, zurd.global_position + Vector3(0.0, 20.0, 0.0))
	zurd.catch_object(thrown)
	check(zurd.get_target() == null, "it doesn't catch an object thrown to it")
	zurd.provoke()
	check(not zurd.is_hostile, "it can't be turned Hostile while it chases")
	check(not zurd.can_steal(), "so it steals no launches")


# ==============================================================================
# THE CALM AFTER A CLOUD
# ==============================================================================

func test_the_calm_grows_with_the_cloud() -> void:
	director.cloud_calm_time = 30.0
	director.cloud_calm_sizes = Vector2i(5, 100)
	check_near(director.get_cloud_calm_time(3), 0.0, 0.0001, "a cloud smaller than the range gets no calm")
	check_near(director.get_cloud_calm_time(5), 0.0, 0.0001, "nor does one at its small end")
	check_near(director.get_cloud_calm_time(52), 30.0 * 47.0 / 95.0, 0.0001, "in between it grows evenly")
	check_near(director.get_cloud_calm_time(100), 30.0, 0.0001, "the big end gets the whole calm")
	check_near(director.get_cloud_calm_time(250), 30.0, 0.0001, "and so does anything bigger")
	var mass := await _make_sculpture(_cloud_spot())
	_add_to(mass, THIRD)
	await wait_physics(2)
	check(mass.is_cloud, "set-up: a small sculpture became a cloud")
	check(not director.is_post_cloud_calm(), "a small new cloud leaves the Zurds no calm to speak of")
	director.cloud_calm()
	check_near(director.get_post_cloud_calm_left(), 30.0, 0.05, "a calm started directly gets the whole of it")


func test_a_new_cloud_pulses_the_world_saturated_three_times() -> void:
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	check(fx != null, "set-up: the world has its sculpture effects")
	var environment := (world.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	check_equal(fx.get_payoff_saturation(), 1.0, "set-up: the world looks normal")
	var mass := await _make_sculpture(_cloud_spot())
	_add_to(mass, THIRD)
	# Game time, not wall time: the tests run at a fixed frame rate. A beat is "on" past halfway.
	var middle := (1.0 + fx.payoff_saturation) * 0.5
	var elapsed := 0.0
	var peak := 1.0
	var on := false
	var switched_at := 0.0
	var on_lengths: Array[float] = []
	var off_lengths: Array[float] = []
	while elapsed < 3.2:
		await wait_frames(1)
		elapsed += get_process_delta_time()
		var now := fx.get_payoff_saturation()
		peak = maxf(peak, now)
		if (now > middle) != on:
			if on:
				on_lengths.append(elapsed - switched_at)
			elif not on_lengths.is_empty():
				off_lengths.append(elapsed - switched_at)
			on = now > middle
			switched_at = elapsed
	check(mass.is_cloud, "set-up: the sculpture became a cloud")
	check_near(peak, fx.payoff_saturation, 0.05, "the world goes super-saturated")
	check_equal(on_lengths.size(), fx.payoff_beats, "in %d beats" % fx.payoff_beats)
	check(on_lengths.all(func(length: float) -> bool: return absf(length - fx.payoff_on_time) <= 0.1),
			"each on for about %.1f s (%s)" % [fx.payoff_on_time, str(on_lengths)])
	check(off_lengths.all(func(length: float) -> bool: return absf(length - fx.payoff_off_time) <= 0.1),
			"and off for about %.1f s between (%s)" % [fx.payoff_off_time, str(off_lengths)])
	check_equal(fx.get_payoff_saturation(), 1.0, "then the world looks normal again")
	check(environment.adjustment_saturation == 1.0 and not environment.adjustment_enabled,
			"and the shared environment resource was never changed")


func test_missing_grazers_return_during_the_calm_out_of_view() -> void:
	director.spawn_at_start = true
	director.grazer_count = 4
	director.pack_count = 2
	director.shadow_count = 1
	director.cloud_calm_time = 0.1
	director.cloud_calm()
	await wait_until(func() -> bool: return not director.is_post_cloud_calm(), 1.0)
	await wait_physics(1)
	check_equal(director.get_zurds().size(), 5, "set-up: the cast is in")
	var grazers := director.get_zurds_with_role(director.grazer_role)
	grazers[0].queue_free()
	grazers[1].queue_free()
	director.get_zurds_with_role(director.shadow_role)[0].queue_free()
	await wait_physics(1)
	director.cloud_calm_time = 5.0
	director.grazer_return_delay = 0.5
	director.grazer_return_interval = 0.5
	var before := director.get_zurds()
	director.cloud_calm()
	await wait_seconds(0.3)
	check_equal(director.get_zurds_with_role(director.grazer_role).size(), 2, "none return before the delay")
	await wait_seconds(0.45)
	check_equal(director.get_zurds_with_role(director.grazer_role).size(), 3, "then one returns")
	await wait_seconds(0.5)
	check_equal(director.get_zurds_with_role(director.grazer_role).size(), 4, "then the next")
	await wait_seconds(1.0)
	check_equal(director.get_zurds_with_role(director.grazer_role).size(), 4, "and no more than the cast")
	var hidden := true
	for zurd in director.get_zurds():
		if not before.has(zurd):
			hidden = hidden and zurd.pack_index >= 0 and not camera.is_position_in_frustum(zurd.global_position)
	check(hidden, "each returns out of view, in a pack")
	check(director.is_post_cloud_calm() and director.get_zurds_with_role(director.shadow_role).is_empty(),
			"the Shadow still waits for the calm to end")


func test_a_new_cloud_halves_the_threat_and_nothing_else() -> void:
	director.start_threat()
	director.threat.add(70.0)
	await wait_physics(2)
	var levels := watch(EventBus.threat_level_changed)
	var loose := spawn_object(SLAB, _ahead(60.0) + Vector3(30.0, 0.0, 0.0))
	var mass := await _make_sculpture(_ahead(60.0) + Vector3(-30.0, 0.0, 0.0))
	var stamina_before := ship.stamina.value
	director.cloud_calm()
	await wait_physics(2)
	check_near(director.get_threat_score(), 70.0 * director.cloud_threat_keep, 0.001, "the Threat score keeps half")
	var level := director.threat.get_level_for(70.0 * director.cloud_threat_keep)
	check_equal(director.get_threat_level(), level, "and the level drops to match at once")
	check(levels.size() >= 1 and levels[-1][0] == level, "threat_level_changed reports it")
	check(is_instance_valid(loose) and is_instance_valid(mass) and not mass.pieces.is_empty(), "loose objects and sculptures stay")
	check_near(ship.stamina.value, stamina_before, 1.0, "and stamina is left alone")


func test_no_zurds_come_during_the_calm() -> void:
	director.pursuit_first_wave_delay = 0.1
	director.cloud_calm_time = 1.0
	director.start_threat()
	director.cloud_calm()
	director.threat.add(70.0)
	await wait_seconds(0.8)
	check(director.get_zurds().is_empty(), "no Pursuit wave during the calm")
	var came := await wait_until(func() -> bool: return not director.get_zurds().is_empty(), 3.0)
	check(came, "after the calm, the Threat sends Pursuit Zurds again")


func test_provocations_during_the_calm_add_no_threat() -> void:
	director.start_threat()
	director.cloud_calm_time = 0.5
	var zurd := director.spawn_zurd(_ahead(80.0))
	await wait_physics(1)
	director.cloud_calm()
	EventBus.zurd_stunned.emit(zurd)
	EventBus.zurd_driven_off.emit(zurd)
	EventBus.zurd_state_changed.emit(zurd, true)
	(ship.get_node(^"LaunchMuzzle") as LaunchObjectComponent).launch_object(null)
	check_equal(director.get_threat_score(), 0.0, "stuns, drive-offs, Zurds turning Hostile and launches add nothing during the calm")
	check_equal(director.get_threat_level(), 0, "so no Zurd steals or attacks in it")
	check(await wait_until(func() -> bool: return not director.is_post_cloud_calm(), 2.0), "set-up: the calm ends")
	EventBus.zurd_stunned.emit(zurd)
	check(director.get_threat_score() > 0.0, "after it they count again")


func test_a_second_cloud_restarts_the_calm() -> void:
	director.cloud_calm_time = 1.0
	director.cloud_calm()
	await wait_seconds(0.7)
	director.cloud_calm()
	await wait_seconds(0.7)
	check(director.is_post_cloud_calm(), "the calm runs from the latest cloud")


func test_the_cast_is_topped_up_after_the_calm_out_of_view() -> void:
	director.spawn_at_start = true
	director.grazer_count = 4
	director.pack_count = 2
	director.shadow_count = 2
	director.cloud_calm_time = 0.5
	var before: Array[Zurd] = []
	for round_index in 2:
		if round_index > 0:
			# Lost along the way: the top-up brings them back.
			director.get_zurds_with_role(director.grazer_role)[0].queue_free()
			director.get_zurds_with_role(director.shadow_role)[0].queue_free()
			await wait_physics(1)
		before = director.get_zurds()
		director.cloud_calm()
		var arrived := await wait_until(func() -> bool: return not director.is_post_cloud_calm(), 2.0)
		check(arrived, "the calm ends")
		await wait_physics(1)
		var zurds := director.get_zurds()
		check_equal(zurds.size(), 4 + 2, "the cast is back to its starting counts, not added to")
		check_equal(director.get_pack_count(), 2, "in the same packs")
		var kept := true
		for zurd in before:
			kept = kept and zurds.has(zurd)
		check(kept, "Zurds that were there are still there")
		var hidden := true
		for zurd in zurds:
			if not before.has(zurd):
				hidden = hidden and not camera.is_position_in_frustum(zurd.global_position)
		check(hidden, "every new Zurd starts out of view")


func test_the_director_counts_the_clouds_made() -> void:
	check_equal(director.clouds_made, 0, "none at the start")
	for i in 2:
		var mass := await _make_sculpture(_ahead(40.0 + i * 30.0) + Vector3(0.0, -30.0, 0.0))
		_add_to(mass, THIRD)
		await wait_physics(2)
		check(mass.is_cloud, "set-up: cloud %d formed" % (i + 1))
	check_equal(director.clouds_made, 2, "each cloud adds one (the testing HUD shows it)")


# ==============================================================================
# HELPERS
# ==============================================================================

## Where the tests' sculptures go: ahead of the ship and below it.
func _cloud_spot() -> Vector3:
	return _ahead(40.0) + Vector3(0.0, -30.0, 0.0)


func _ahead(distance: float) -> Vector3:
	return camera.global_position - camera.global_basis.z * distance


## True when [param point] is inside one of the cloud's object meshes' boxes, as the cloud has grown
## and turned them (with half a metre to spare, for the cloud's move in the frame since the bite).
func _is_inside_cloud(cloud: SculptureMass, point: Vector3) -> bool:
	for piece in cloud.pieces:
		for mesh_instance in piece.get_meshes():
			if mesh_instance.mesh == null or mesh_instance.get_parent() is MeshInstance3D:
				continue
			var to_world := mesh_instance.global_transform
			var spare := 0.5 / maxf(to_world.basis.get_scale().x, 0.001)
			if mesh_instance.get_aabb().grow(spare).has_point(to_world.affine_inverse() * point):
				return true
	return false


## A Grazer at [param at] that stays where it's put (no wandering).
func _spawn_still(at: Vector3) -> Zurd:
	var zurd := director.spawn_zurd(at, director.grazer_role)
	zurd.movement_component.wander_speed = 0.0
	return zurd


func _ground_distance(zurd: Node3D, point: Vector3) -> float:
	return Vector2(zurd.global_position.x - point.x, zurd.global_position.z - point.z).length()


func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	return fused[-1][0]


func _add_to(mass: SculptureMass, path: String) -> void:
	_hit(spawn_beside(path, mass, Vector3.UP), mass)


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in get_mass_manager(world).hits_to_fuse:
		body.body_entered.emit(other)
