extends "res://tests/test_case.gd"

## Growing sculptures lure the nearest pack, and the play area holds everything (plan
## 2026-12-13-sculpture-lure): a sculpture past lure_start draws the nearest free Grazer pack however far,
## which arrives fast, raises the wanted level to 1, and goes back to roaming when the lure ends.
## Everything but clouds stays on the grazing disc.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const SPOT := Vector3(0.0, 100.0, 300.0)

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func before_each() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	director.start_threat()
	director.threat.quiet_time = 1000.0
	director.threat.drop_hold = 1000.0
	for i in director.threat.wave_sizes.size():
		director.threat.wave_sizes[i] = 0
	await wait_physics(1)


func test_a_half_built_sculpture_lures_the_nearest_pack() -> void:
	var near := director.add_pack(SPOT + Vector3(400.0, 0.0, 0.0))
	var far := director.add_pack(SPOT + Vector3(-900.0, 0.0, 0.0))
	var mass := await _make_sculpture(SPOT)
	mass.cloud_progress = director.get_lure_start() - 0.1
	await wait_seconds(1.0)
	check(director.get_lured_packs().is_empty(), "below lure_start nobody comes")
	mass.cloud_progress = director.get_lure_start() + 0.05
	var lured := await wait_until(func() -> bool: return not director.get_lured_packs().is_empty(), 2.0)
	if not check(lured, "past it, a pack is lured"):
		return
	var info: Dictionary = director.get_lured_packs()[0]
	check_equal(info.index, near, "the nearest pack")
	check_equal(director.get_lured_packs().size(), 1, "only that one")
	check_equal(director.get_threat_level(), 0, "set-up: still calm on its way")
	var arrived := await wait_until(func() -> bool:
		var all := director.get_lured_packs()
		return not all.is_empty() and all[0].arrived, director.get_lure_arrive_time() + 3.0)
	check(arrived, "it arrives")
	var distance := Vector2(director.get_pack_center(near).x - mass.global_position.x,
			director.get_pack_center(near).z - mass.global_position.z).length()
	check_near(distance, director.lure_standoff, 25.0, "lure_standoff short of the sculpture")
	check_near(director.threat.score, director.get_lure_arrival_score(), 0.01, "its arrival nudges the wanted score by the stage's amount")
	check_equal(director.get_threat_level(), 0, "early on, not enough by itself to turn the Zurds Hostile")
	check(director.get_lured_packs().all(func(info: Dictionary) -> bool: return info.index != far),
			"the other pack isn't lured")


func test_the_nearest_pack_comes_however_far_and_fast() -> void:
	var index := director.add_pack(Vector3(-1100.0, 100.0, 300.0))
	var mass := await _make_sculpture(SPOT)
	mass.cloud_progress = 0.9
	var lured := await wait_until(func() -> bool: return not director.get_lured_packs().is_empty(), 2.0)
	check(lured, "a pack 1.1 km away is lured")
	var arrived := await wait_until(func() -> bool:
		var all := director.get_lured_packs()
		return not all.is_empty() and all[0].arrived, director.get_lure_arrive_time() + 3.0)
	check(arrived, "and arrives within about lure_arrive_time")
	check(director.get_pack_center(index).distance_to(SPOT) < 200.0, "beside the sculpture")


func test_the_lure_ends_with_the_sculpture() -> void:
	var index := director.add_pack(SPOT + Vector3(300.0, 0.0, 0.0))
	var mass := await _make_sculpture(SPOT)
	mass.cloud_progress = 0.9
	check(await wait_until(func() -> bool: return not director.get_lured_packs().is_empty(), 2.0), "set-up: lured")
	mass.is_cloud = true
	var released := await wait_until(func() -> bool: return director.get_lured_packs().is_empty(), 2.0)
	check(released, "a cloud lures no more, and the pack roams again")
	mass.is_cloud = false
	check(await wait_until(func() -> bool: return not director.get_lured_packs().is_empty(), 2.0), "set-up: lured again")
	mass.queue_free()
	released = await wait_until(func() -> bool: return director.get_lured_packs().is_empty(), 2.0)
	check(released, "a sculpture that's gone lures no more")
	check(index >= 0, "set-up: the pack exists")


func test_each_sculpture_draws_its_own_pack_but_not_the_neighbour() -> void:
	var neighbour := director.add_pack(SPOT + Vector3(50.0, 0.0, 0.0))
	director._packs[neighbour].follows_ship = true
	director.add_pack(SPOT + Vector3(500.0, 0.0, 0.0))
	director.add_pack(SPOT + Vector3(-500.0, 0.0, 0.0))
	var first := await _make_sculpture(SPOT)
	var second := await _make_sculpture(SPOT + Vector3(0.0, 0.0, 200.0))
	first.cloud_progress = 0.9
	second.cloud_progress = 0.9
	var both := await wait_until(func() -> bool: return director.get_lured_packs().size() == 2, 2.0)
	check(both, "two sculptures draw two packs")
	var indices := director.get_lured_packs().map(func(info: Dictionary) -> int: return info.index)
	check(not indices.has(neighbour), "never the neighbour pack")
	check(indices[0] != indices[1], "two different packs")


func test_everything_but_clouds_stays_in_the_play_area() -> void:
	var radius := director.grazing_radius
	ship.global_position = Vector3(radius + 200.0, 100.0, 0.0)
	await wait_physics(2)
	check(_flat(ship.global_position) <= radius + 0.5, "the ship is held at the edge (%.0f m)" % _flat(ship.global_position))
	var zurd := director.spawn_zurd(Vector3(0.0, 100.0, radius + 100.0))
	zurd.movement_component.wander_speed = 0.0
	var body := spawn_object(SLAB, Vector3(-radius - 100.0, 100.0, 0.0), 1.0, Vector3(-30.0, 0.0, 0.0))
	await wait_physics(3)
	check(_flat(zurd.global_position) <= radius + 0.5, "a Zurd past the edge is brought back")
	check(_flat(body.global_position) <= radius + 0.5, "so is a loose object")
	check(body.linear_velocity.x > -1.0, "which loses its outward speed")
	var mass := await _make_sculpture(SPOT)
	mass.global_position = Vector3(0.0, 100.0, -radius - 150.0)
	await wait_physics(3)
	check(_flat(mass.global_position) <= radius + 0.5, "and a sculpture")
	mass.is_cloud = true
	mass.global_position = Vector3(0.0, 1200.0, -radius - 800.0)
	await wait_physics(3)
	check(_flat(mass.global_position) > radius + 500.0, "but a cloud in the sky is left alone")


func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	for i in get_mass_manager(world).hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	return fused[-1][0]


func _flat(point: Vector3) -> float:
	return Vector2(point.x - director.grazing_center.x, point.z - director.grazing_center.y).length()


func test_the_lure_ramps_up_with_the_clouds_made() -> void:
	# Plan 2026-12-13-gentler-lure-ramp.
	director.clouds_made = 0
	check_equal(director.get_lure_stage(), 0, "no clouds yet: the first stage")
	var first := director.get_lure_start()
	check(first < 0.5, "luring early, while the first sculpture is being built (plan 2026-12-14-scent)")
	director.clouds_made = 2
	var second := director.get_lure_start()
	check(second <= first, "two clouds: no later than before")
	director.clouds_made = 7
	check(director.get_lure_start() <= second, "four or more: no later still")
	check(director.get_lure_arrive_time() < 25.0, "arriving sooner")
	check(director.get_lure_arrival_score() > director.lure_arrival_score_stages[0], "and nudging harder")
	director.clouds_made = 0
	director.add_pack(SPOT + Vector3(300.0, 0.0, 0.0))
	var mass := await _make_sculpture(SPOT)
	mass.cloud_progress = (director.lure_start_stages[0] + director.lure_start_stages[-1]) / 2.0
	await wait_seconds(1.0)
	check(director.get_lured_packs().is_empty(), "with no clouds yet, a sculpture between the first and last stages' starts lures nobody")
	director.clouds_made = 4
	check(await wait_until(func() -> bool: return not director.get_lured_packs().is_empty(), 2.0),
			"after four clouds it does")
