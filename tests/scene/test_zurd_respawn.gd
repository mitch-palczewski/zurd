extends "res://tests/test_case.gd"

## Dispatched Zurds are replaced and the cast grows with the clouds made (plan
## 2026-12-05-dispatch-and-respawn): a dispatched Grazer or Shadow comes back after the respawn delay,
## near the ship and out of the camera's view, a Grazer joining the neighbour pack until it's full;
## Grazers returning after a cloud's blast do the same; a cloud's top-up counts replacements already on
## their way; the cast grows in proportion to the cloud threshold up to double, with new packs when the
## packs get crowded. The world has no terrain; the ship hovers at 100 m.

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


func test_a_dispatched_grazer_is_replaced_near_the_ship_out_of_view() -> void:
	director.respawn_delay = 1.0
	var index := director.add_pack(ship.global_position + Vector3(0.0, 0.0, 600.0))
	director.set_neighbour_pack(index)
	var grazer := _grazer_in(index)
	_dispatch(grazer)
	check_equal(director.get_respawns_due(director.grazer_role), 1, "a replacement is on its way")
	await wait_seconds(0.5)
	check(director.get_zurds_with_role(director.grazer_role).is_empty(), "not before the respawn delay")
	var back := await wait_until(func() -> bool: return not director.get_zurds_with_role(director.grazer_role).is_empty(), 2.0)
	if not check(back, "after it, a new Grazer spawns (at Threat 0 too)"):
		return
	var replacement := director.get_zurds_with_role(director.grazer_role)[0]
	_check_near_ship_out_of_view(replacement)
	check_equal(replacement.pack_index, index, "and joins the neighbour pack")
	check_equal(director.get_respawns_due(), 0, "nothing more is on its way")


func test_with_the_threat_up_a_dispatched_shadow_is_replaced_near_the_ship_out_of_view() -> void:
	director.respawn_delay = 0.5
	director.start_threat()
	director.threat.quiet_time = 1000.0
	for i in director.threat.wave_sizes.size():
		director.threat.wave_sizes[i] = 0
	director.threat.add(director.threat.level_scores[2])
	var shadow := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -200.0), director.shadow_role)
	await wait_physics(1)
	_dispatch(shadow)
	var back := await wait_until(func() -> bool: return not director.get_zurds_with_role(director.shadow_role).is_empty(), 2.0)
	if check(back, "a new Shadow spawns"):
		_check_near_ship_out_of_view(director.get_zurds_with_role(director.shadow_role)[0])


func test_a_full_neighbour_pack_sends_new_grazers_to_the_smallest_pack() -> void:
	director.respawn_delay = 0.2
	director.neighbour_pack_cap = 1
	var neighbour := director.add_pack(ship.global_position + Vector3(0.0, 0.0, 600.0))
	var crowded := director.add_pack(ship.global_position + Vector3(-500.0, 0.0, 300.0))
	var empty := director.add_pack(ship.global_position + Vector3(900.0, 0.0, 900.0))
	director.set_neighbour_pack(neighbour)
	_grazer_in(neighbour)
	_grazer_in(crowded)
	_dispatch(_grazer_in(crowded))
	var back := await wait_until(func() -> bool: return director.get_pack_members(empty).size() == 1, 2.0)
	check(back, "the neighbour pack is full, so the replacement joins the pack with the fewest")
	check_equal(director.get_pack_members(neighbour).size(), 1, "the neighbour pack stays at its cap")


func test_pursuit_zurds_and_blasted_zurds_are_not_queued() -> void:
	var pursuer := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -200.0), director.pursuit_role)
	var blasted := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -150.0))
	await wait_physics(1)
	_dispatch(pursuer)
	blasted.expel(ship.global_position)
	check_equal(director.get_respawns_due(), 0, "a dispatched Pursuit Zurd and a blasted Zurd aren't replaced by the respawn queue")


func test_a_cloud_top_up_counts_replacements_on_their_way() -> void:
	director.respawn_delay = 1000.0
	director.grazer_count = 2
	director.shadow_count = 0
	var index := director.add_pack(ship.global_position + Vector3(0.0, 0.0, 600.0))
	_grazer_in(index)
	_dispatch(_grazer_in(index))
	var spawned: Array[Zurd] = director._spawn_cast()
	check(spawned.is_empty(), "one Grazer around and one on its way: the top-up adds none")


func test_grazers_returning_after_a_blast_spawn_near_the_ship_in_the_neighbour_pack() -> void:
	director.spawn_at_start = true
	director.grazer_count = 1
	director.shadow_count = 0
	director.grazer_return_delay = 0.1
	var neighbour := director.add_pack(ship.global_position + Vector3(0.0, 0.0, 900.0))
	director.add_pack(ship.global_position + Vector3(-300.0, 0.0, 300.0))
	director.set_neighbour_pack(neighbour)
	director.cloud_blast()
	var back := await wait_until(func() -> bool: return not director.get_zurds_with_role(director.grazer_role).is_empty(), 2.0)
	if not check(back, "a missing Grazer returns during the calm"):
		return
	var grazer := director.get_zurds_with_role(director.grazer_role)[0]
	_check_near_ship_out_of_view(grazer)
	check_equal(grazer.pack_index, neighbour, "and joins the neighbour pack")


func test_the_cast_grows_with_clouds_up_to_double() -> void:
	director.grazer_count = 12
	director.cast_growth_per_cloud = 0.12
	director.cast_growth_max = 2.0
	var counts: Array[int] = []
	for clouds in 10:
		director.clouds_made = clouds
		counts.append(director.get_cast_grazer_count())
	check_equal(counts, [12, 13, 15, 16, 18, 19, 21, 22, 24, 24] as Array[int], "in proportion to the cloud threshold, up to double")
	director.set_difficulty(Difficulty.settings_for(Difficulty.EASY))
	director.clouds_made = 20
	check_equal(director.get_cast_grazer_count(), 18, "Easy doubles from its own smaller start")
	director.cast_growth_per_cloud = 0.0
	check_equal(director.get_cast_grazer_count(), 9, "with no growth the cast stays as it was")


func test_new_packs_start_out_of_view_when_the_packs_get_crowded() -> void:
	director.grazer_count = 12
	director.max_pack_size = 5
	director.add_pack(Vector3(400.0, 100.0, 400.0))
	director.add_pack(Vector3(-400.0, 100.0, -400.0))
	director._add_packs_for_cast()
	check_equal(director.get_pack_count(), 3, "12 Grazers in 2 packs is more than 5 a pack: a third pack starts")
	var center := director.get_pack_center(2)
	check(not camera.is_position_in_frustum(center), "out of view")
	check(Vector2(center.x - director.grazing_center.x, center.z - director.grazing_center.y).length() <= director.grazing_radius + 0.01, "on the grazing disc")


func test_every_ten_dispatched_grow_the_stamina_meter_up_to_fifty() -> void:
	director.respawn_delay = 1000.0
	var stamina := ship.stamina
	var base := stamina.max_stamina
	var every := director.dispatch_reward_every
	var rewards := director.dispatch_reward_until / every
	var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 600.0), director.grazer_role)
	check_equal(director.zurds_dispatched, 0, "none dispatched at the start")
	check_equal(director.get_next_dispatch_reward(), every, "the first reward comes at dispatch_reward_every")
	for i in every - 1:
		EventBus.zurd_dispatched.emit(zurd)
	check_equal(director.zurds_dispatched, every - 1, "each dispatch counts (the testing HUD shows it)")
	check_equal(stamina.max_stamina, base, "no reward before the count is reached")
	EventBus.zurd_dispatched.emit(zurd)
	check_equal(stamina.max_stamina, base + director.dispatch_reward_stamina, "reaching it grows the meter")
	check_equal(director.get_next_dispatch_reward(), every * 2, "and the next reward is one step on")
	for i in director.dispatch_reward_until + every * 2 - every:
		EventBus.zurd_dispatched.emit(zurd)
	check_equal(stamina.max_stamina, base + director.dispatch_reward_stamina * rewards, "rewards stop at dispatch_reward_until")
	check_equal(director.get_next_dispatch_reward(), -1, "with none left to win")


func _grazer_in(index: int) -> Zurd:
	var zurd := director.spawn_zurd(director.get_pack_center(index), director.grazer_role)
	director.join_pack(zurd, index)
	return zurd


func _dispatch(zurd: Zurd) -> void:
	zurd.dispatch_swats = 1
	zurd.take_swat(Vector3.RIGHT * 20.0)
	check(zurd.is_dispatched(), "set-up: dispatched")


func _check_near_ship_out_of_view(zurd: Zurd) -> void:
	var flat := Vector2(zurd.global_position.x - ship.global_position.x, zurd.global_position.z - ship.global_position.z).length()
	check(flat >= director.pursuit_spawn_distance.x - 5.0 and flat <= director.pursuit_spawn_distance.y + 5.0,
			"near the ship (%.0f m)" % flat)
	check(not camera.is_position_in_frustum(zurd.global_position), "and out of the camera's view")
