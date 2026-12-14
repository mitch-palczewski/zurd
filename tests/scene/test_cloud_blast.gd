extends "res://tests/test_case.gd"

## A new cloud's blast (plans 2026-11-23-cloud-blast, 2026-11-24-gentle-cloud-blast): every Zurd near
## the ship is knocked away like a swat, drifts off dazed for a while, then shrinks away (plan
## 2026-11-25-knockback-flash-and-space-trash), the
## Threat Level drops to 0, nothing else is cleared, and no new threats come during the calm that follows, though missing Grazers and Shadows return;
## then the cast is topped up out of view. The world has no terrain. The ship hovers at 100 m.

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


func test_a_new_cloud_throws_every_zurd_away_from_the_ship() -> void:
	var manager := get_mass_manager(world)
	manager.cloud_threshold_count = 3
	var blasts := watch(EventBus.cloud_blast)
	var zurds: Array[Zurd] = []
	for role in [director.grazer_role, director.shadow_role, director.pursuit_role]:
		zurds.append(director.spawn_zurd(_ahead(80.0) + Vector3(randf_range(-20.0, 20.0), 0.0, 0.0), role))
	_raise_level()
	await wait_physics(3)
	var mass := await _make_sculpture(_ahead(40.0) + Vector3(0.0, -30.0, 0.0))
	_add_to(mass, THIRD)
	await wait_physics(2)
	check(mass.is_cloud, "set-up: the sculpture became a cloud")
	check_equal(blasts.size(), 1, "the cloud sets off one blast")
	check(director.get_zurds().is_empty(), "no Zurd is directed any more")
	var away := true
	var calm := true
	for zurd in zurds:
		if not is_instance_valid(zurd):
			continue
		away = away and zurd.is_expelled() and zurd.velocity.dot(zurd.global_position - ship.global_position) > 0.0
		calm = calm and not zurd.is_hostile and zurd.get_target() == null
	check(away, "every Zurd, of every role, is thrown away from the ship")
	check(calm, "calm, with no target")
	check(director.is_post_blast_calm(), "the calm begins")


func test_a_thrown_zurd_out_of_view_drifts_for_its_time_then_shrinks_away() -> void:
	var behind := director.spawn_zurd(_behind(80.0), director.shadow_role)
	behind.blast_drift_time = Vector2(2.5, 2.5)
	await wait_physics(1)
	check(not camera.is_position_in_frustum(behind.global_position), "set-up: it starts out of view")
	director.cloud_blast()
	var id := behind.get_instance_id()
	await wait_seconds(2.0)
	check(is_instance_id_valid(id), "out of view, it stays while it drifts")
	var gone := await wait_until(func() -> bool: return not is_instance_id_valid(id),
			behind.blast_shrink_time + 1.5)
	check(gone, "then shrinks away and despawns")


func test_a_thrown_zurd_is_knocked_dazed_then_drifts_off() -> void:
	var ahead := director.spawn_zurd(_ahead(80.0), director.shadow_role)
	await wait_physics(1)
	check(camera.is_position_in_frustum(ahead.global_position), "set-up: it starts in view")
	var start := ahead.global_position
	var basis_before := ahead.global_basis
	director.cloud_blast()
	await wait_seconds(1.0)
	check(is_instance_valid(ahead), "in view, it is still there a second later")
	check(ahead.global_position.distance_to(ship.global_position) > start.distance_to(ship.global_position),
			"knocked away from the ship")
	check(not ahead.global_basis.is_equal_approx(basis_before), "tumbling")
	await wait_seconds(ahead.stun_time + 1.5)
	if not is_instance_valid(ahead):
		check(false, "it is still there while drifting in view")
		return
	var away := (ahead.global_position - ship.global_position).normalized()
	check(ahead.velocity.dot(away) > 0.0, "after the knock it drifts away from the ship")
	check(ahead.velocity.length() < ahead.knockback_speed * 0.3, "slowly, not thrown")


func test_a_thrown_zurd_in_view_shrinks_away_after_its_drift_time() -> void:
	var ahead := director.spawn_zurd(_ahead(80.0), director.shadow_role)
	ahead.blast_drift_time = Vector2(2.5, 2.5)
	await wait_physics(1)
	director.cloud_blast()
	var id := ahead.get_instance_id()
	await wait_seconds(2.0)
	check(is_instance_id_valid(id), "set-up: still there before its drift time")
	await wait_seconds(1.0)
	if is_instance_id_valid(id):
		check(ahead.movement_component.visual_root.scale.x < ahead._expel_visual_scale.x, "it shrinks")
	var gone := await wait_until(func() -> bool: return not is_instance_id_valid(id),
			ahead.blast_shrink_time + 1.0)
	check(gone, "and despawns, even in view")


func test_a_new_cloud_pulses_the_world_saturated_three_times() -> void:
	# The unlock card would freeze the pulse (plan 2026-12-12-object-unlocks); this checks the pulse alone.
	(world.get_node(^"UnlockCard") as UnlockCard).process_mode = Node.PROCESS_MODE_DISABLED
	var manager := get_mass_manager(world)
	manager.cloud_threshold_count = 3
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	check(fx != null, "set-up: the world has its sculpture effects")
	var environment := (world.find_child("WorldEnvironment", true, false) as WorldEnvironment).environment
	check_equal(fx.get_payoff_saturation(), 1.0, "set-up: the world looks normal")
	var mass := await _make_sculpture(_ahead(40.0) + Vector3(0.0, -30.0, 0.0))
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


func test_zurds_beyond_the_radius_are_left_alone() -> void:
	var far := director.spawn_zurd(_ahead(director.blast_radius + 150.0))
	var near := director.spawn_zurd(_ahead(80.0), director.shadow_role)
	await wait_physics(1)
	director.cloud_blast()
	await wait_physics(2)
	check(near.is_expelled(), "set-up: the near one is blasted")
	check(not far.is_expelled() and not far.is_stunned() and director.get_zurds().has(far),
			"the far one is left alone")


func test_a_calm_grazer_rides_out_the_blast() -> void:
	var grazer := director.spawn_zurd(_ahead(80.0), director.grazer_role)
	await wait_physics(1)
	var start := grazer.global_position
	director.cloud_blast()
	await wait_physics(2)
	check(not grazer.is_expelled() and grazer.is_stunned(), "a calm Grazer is knocked and stunned, not thrown out")
	await wait_seconds(grazer.stun_time + 0.5)
	check(is_instance_valid(grazer) and director.get_zurds().has(grazer), "it stays")
	check(not grazer.is_stunned() and not grazer.is_hostile, "and goes back to grazing, calm")
	check(grazer.global_position.distance_to(ship.global_position) > start.distance_to(ship.global_position),
			"after being knocked away from the ship")


func test_a_hostile_grazer_is_thrown_out() -> void:
	var grazer := director.spawn_zurd(_ahead(80.0), director.grazer_role)
	_raise_level()
	await wait_until(func() -> bool: return grazer.is_hostile, 1.0)
	check(grazer.is_hostile, "set-up: it is Hostile")
	director.cloud_blast()
	await wait_physics(2)
	check(grazer.is_expelled(), "a Hostile Grazer leaves like the others")


func test_zurds_the_blast_drives_off_dont_count_as_dispatched() -> void:
	# Plan 2026-12-13-tuning-batch (rolled back): only the players' swats, rams and dashes earn the
	# stamina rewards.
	var calm := director.spawn_zurd(_ahead(80.0), director.grazer_role)
	var hostile := director.spawn_zurd(_ahead(90.0) + Vector3(20.0, 0.0, 0.0), director.grazer_role)
	var shadow := director.spawn_zurd(_ahead(70.0) + Vector3(-20.0, 0.0, 0.0), director.shadow_role)
	await wait_physics(1)
	var before := director.zurds_dispatched
	# Right before the blast: its mood follows the wanted level (0 here) every frame.
	hostile.set_hostile(true)
	director.cloud_blast()
	await wait_physics(2)
	check(not calm.is_expelled() and hostile.is_expelled() and shadow.is_expelled(), "set-up: two driven off, the calm Grazer stays")
	check_equal(director.zurds_dispatched, before, "none of them counts as dispatched")
	check_equal(director.get_next_dispatch_reward(), director.dispatch_reward_every, "so no stamina reward comes nearer")


func test_missing_grazers_and_shadows_return_during_the_calm_out_of_view() -> void:
	director.spawn_at_start = true
	director.grazer_count = 4
	director.pack_count = 2
	director.shadow_count = 1
	director.blast_calm_time = 0.1
	director.cloud_blast()
	await wait_until(func() -> bool: return not director.is_post_blast_calm(), 1.0)
	await wait_physics(1)
	check_equal(director.get_zurds().size(), 5, "set-up: the cast is in")
	var grazers := director.get_zurds_with_role(director.grazer_role)
	grazers[0].expel(ship.global_position)
	grazers[1].expel(ship.global_position)
	director.get_zurds_with_role(director.shadow_role)[0].expel(ship.global_position)
	director.blast_calm_time = 5.0
	director.grazer_return_delay = 0.5
	director.grazer_return_interval = 0.5
	director.shadow_return_delay = 2.5
	var before := director.get_zurds()
	director.cloud_blast()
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
	check(director.is_post_blast_calm() and director.get_zurds_with_role(director.shadow_role).size() == director.shadow_count - 1,
			"the Shadow waits for its own delay")
	var returned := await wait_until(func() -> bool:
		return director.get_zurds_with_role(director.shadow_role).size() == director.shadow_count, 1.5)
	check(returned and director.is_post_blast_calm(), "then the missing Shadow returns, while the calm is still on")
	var shadow_hidden := true
	for zurd in director.get_zurds_with_role(director.shadow_role):
		if not before.has(zurd):
			shadow_hidden = shadow_hidden and not camera.is_position_in_frustum(zurd.global_position)
	check(shadow_hidden, "out of view")
	await wait_seconds(1.5)
	check_equal(director.get_zurds_with_role(director.shadow_role).size(), director.shadow_count, "and no more than the cast")


func test_the_blast_resets_the_threat_and_nothing_else() -> void:
	director.start_threat()
	director.threat.add(70.0)
	await wait_physics(2)
	var levels := watch(EventBus.threat_level_changed)
	var loose := spawn_object(SLAB, _ahead(60.0) + Vector3(30.0, 0.0, 0.0))
	var mass := await _make_sculpture(_ahead(60.0) + Vector3(-30.0, 0.0, 0.0))
	var stamina_before := ship.stamina.value
	director.cloud_blast()
	await wait_physics(2)
	check_equal(director.get_threat_level(), 0, "the Threat Level drops to 0")
	check_equal(director.get_threat_score(), 0.0, "and its score")
	check(levels.size() >= 1 and levels[-1][0] == 0, "threat_level_changed reports it")
	check(is_instance_valid(loose) and is_instance_valid(mass) and not mass.pieces.is_empty(), "loose objects and sculptures stay")
	check_near(ship.stamina.value, stamina_before, 1.0, "and stamina is left alone")


func test_no_zurds_come_during_the_calm() -> void:
	director.pursuit_first_wave_delay = 0.1
	director.blast_calm_time = 1.0
	director.start_threat()
	director.cloud_blast()
	director.threat.add(70.0)
	await wait_seconds(0.8)
	check(director.get_zurds().is_empty(), "no Pursuit wave during the calm")
	var came := await wait_until(func() -> bool: return not director.get_zurds().is_empty(), 3.0)
	check(came, "after the calm, the Threat sends Pursuit Zurds again")


func test_provocations_during_the_calm_add_no_threat() -> void:
	director.start_threat()
	director.blast_calm_time = 0.5
	var zurd := director.spawn_zurd(_ahead(80.0))
	await wait_physics(1)
	director.cloud_blast()
	EventBus.zurd_stunned.emit(zurd)
	EventBus.zurd_dispatched.emit(zurd)
	EventBus.zurd_state_changed.emit(zurd, true)
	(ship.get_node(^"LaunchMuzzle") as LaunchObjectComponent).launch_object(null)
	check_equal(director.get_threat_score(), 0.0, "stuns, dispatches, Zurds turning Hostile and launches add nothing during the calm")
	check_equal(director.get_threat_level(), 0, "so no Zurd steals or attacks in it")
	check(await wait_until(func() -> bool: return not director.is_post_blast_calm(), 2.0), "set-up: the calm ends")
	EventBus.zurd_stunned.emit(zurd)
	check(director.get_threat_score() > 0.0, "after it they count again")


func test_a_second_blast_restarts_the_calm() -> void:
	director.blast_calm_time = 1.0
	director.cloud_blast()
	await wait_seconds(0.7)
	director.cloud_blast()
	await wait_seconds(0.7)
	check(director.is_post_blast_calm(), "the calm runs from the latest blast")


func test_the_cast_is_topped_up_after_the_calm_out_of_view() -> void:
	director.spawn_at_start = true
	director.grazer_count = 4
	director.pack_count = 2
	director.shadow_count = 2
	director.blast_calm_time = 0.5
	var before: Array[Zurd] = []
	for round_index in 2:
		before = director.get_zurds()
		director.cloud_blast()
		var survivors := director.get_zurds()
		var arrived := await wait_until(func() -> bool: return not director.is_post_blast_calm(), 2.0)
		check(arrived, "the calm ends")
		await wait_physics(1)
		var zurds := director.get_zurds()
		check_equal(zurds.size(), 4 + 2, "the cast is back to its starting counts, not added to")
		check_equal(director.get_pack_count(), 2, "in the same packs")
		var kept := true
		for zurd in survivors:
			kept = kept and zurds.has(zurd)
		check(kept, "Zurds the blast missed are still there")
		var hidden := true
		for zurd in zurds:
			if not before.has(zurd):
				hidden = hidden and not camera.is_position_in_frustum(zurd.global_position)
		check(hidden, "every new Zurd starts out of view")


func _ahead(distance: float) -> Vector3:
	return camera.global_position - camera.global_basis.z * distance


func _behind(distance: float) -> Vector3:
	return camera.global_position + camera.global_basis.z * distance


func test_the_director_counts_the_clouds_made() -> void:
	get_mass_manager(world).cloud_threshold_count = 3
	get_mass_manager(world).cloud_threshold_step = 0
	check_equal(director.clouds_made, 0, "none at the start")
	for i in 2:
		var mass := await _make_sculpture(_ahead(40.0 + i * 30.0) + Vector3(0.0, -30.0, 0.0))
		_add_to(mass, THIRD)
		await wait_physics(2)
		check(mass.is_cloud, "set-up: cloud %d formed" % (i + 1))
	check_equal(director.clouds_made, 2, "each cloud adds one (the testing HUD shows it)")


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


## Raises the wanted level to 1, so every Zurd turns Hostile (plan 2026-12-12-zurd-wanted-level).
func _raise_level() -> void:
	director.start_threat()
	director.threat.quiet_time = 1000.0
	director.threat.add(director.threat.level_scores[1])


func test_the_wanted_level_has_a_floor_that_rises_with_the_clouds_made() -> void:
	# Plan 2026-12-14-difficulty-floor.
	director.start_threat()
	director.blast_calm_time = 0.5
	var floors := []
	for clouds in [0, 1, 2, 4, 6]:
		director.clouds_made = clouds
		floors.append(director.get_threat_floor())
	check(floors == [0, 0, 1, 2, 3], "the floor rises with the clouds made: %s" % [floors])
	director.clouds_made = 3
	director._on_cloud_formed(null)
	check_equal(director.get_threat_level(), 0, "a cloud's blast still drops the level to 0")
	await wait_physics(2)
	check_equal(director.get_threat_level(), 0, "for the calm after it")
	await wait_seconds(director.blast_calm_time + 0.3)
	check_equal(director.get_threat_level(), 2, "then the floor comes back")
	director.threat.quiet_time = 0.0
	director.threat.decay_rate = 1000.0
	director.threat.drop_hold = 0.0
	await wait_seconds(0.5)
	check_equal(director.get_threat_level(), 2, "and the level never drains below it")
