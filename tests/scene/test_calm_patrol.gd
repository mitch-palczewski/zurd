extends "res://tests/test_case.gd"

## Calm patrols (plan 2026-11-28-strafe-and-calm-patrol): while the world is calm (Threat 0, no Zurd
## Hostile), Grazer packs roam the whole grazing disc and smell loose objects farther away, idle
## Sentinels move between landmarks, and Passive bites are slower. The world has no terrain; the ship
## hovers at a height of 100 m.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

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


func test_the_world_is_calm_at_threat_0_with_no_hostile_zurd() -> void:
	var zurd := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	await wait_physics(1)
	check(director.is_world_calm(), "Threat 0 and nobody Hostile: calm")
	zurd.anger.value = 1.0
	zurd.set_hostile(true)
	check(not director.is_world_calm(), "one Hostile Zurd ends the calm")
	zurd.queue_free()
	await wait_physics(2)
	check(director.is_world_calm(), "set-up: calm again")
	director.threat.add(director.threat.level_scores[1])
	check(not director.is_world_calm(), "and so does any Threat")


func test_calm_packs_roam_the_whole_disc() -> void:
	var center := Vector3(director.grazing_center.x, 100.0, director.grazing_center.y)
	var pack: Variant = director._packs[director.add_pack(center)]
	var farthest := 0.0
	var on_disc := true
	for i in 200:
		var spot: Vector3 = director._pick_roam_spot(pack)
		farthest = maxf(farthest, Vector2(spot.x - center.x, spot.z - center.z).length())
		on_disc = on_disc and Vector2(spot.x - director.grazing_center.x, spot.z - director.grazing_center.y).length() <= director.grazing_radius + 0.01
	check(farthest > director.pack_scent, "while calm a pack roams beyond pack_scent (%.0f m)" % farthest)
	check(on_disc, "but stays on the grazing disc")


func test_calm_packs_smell_food_farther_away() -> void:
	var center := Vector3(director.grazing_center.x, 100.0, director.grazing_center.y)
	var pack: Variant = director._packs[director.add_pack(center)]
	var distance := (director.pack_scent + director.patrol_scent) * 0.5
	var food := spawn_object(OTHER, center + Vector3(distance, 0.0, 0.0), 0.3)
	var loose: Array[RigidBody3D] = [food]
	director._sniff(pack, loose)
	check(pack.smells_food and pack.goal.is_equal_approx(food.global_position), "while calm a pack smells food %.0f m away" % distance)
	var hostile := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 1400.0))
	await wait_physics(1)
	hostile.anger.value = 1.0
	hostile.set_hostile(true)
	pack.smells_food = false
	pack.has_goal = false
	director._sniff(pack, loose)
	check(not pack.smells_food, "but not once the calm is over")


func test_calm_sentinels_move_between_landmarks() -> void:
	var first := _landmark(ship.global_position + Vector3(300.0, 0.0, 0.0))
	_landmark(ship.global_position + Vector3(-300.0, 0.0, 0.0))
	_landmark(ship.global_position + Vector3(0.0, 0.0, 300.0))
	director.sentinel_patrol_interval = 0.5
	var sentinel := director.spawn_zurd(first.global_position, director.sentinel_role)
	sentinel.home_landmark = first
	await wait_physics(1)
	var moved := await wait_until(func() -> bool: director.update_sentinels(); return sentinel.home_landmark != first and sentinel.home_landmark != null, 3.0)
	check(moved, "while calm an idle Sentinel moves on to another landmark")


func test_a_sentinel_watching_a_sculpture_stays_on_it() -> void:
	_landmark(ship.global_position + Vector3(300.0, 0.0, 0.0))
	_landmark(ship.global_position + Vector3(-300.0, 0.0, 0.0))
	director.sentinel_patrol_interval = 0.5
	var mass := await _make_sculpture(ship.global_position + Vector3(150.0, 0.0, 0.0))
	var sentinel := director.spawn_zurd(ship.global_position + Vector3(150.0, 0.0, 40.0), director.sentinel_role)
	sentinel.home_sculpture = mass
	for i in 6:
		director.update_sentinels()
		await wait_seconds(0.25)
	check(sentinel.home_sculpture == mass, "it keeps its sculpture")


func test_calm_passive_bites_are_slower() -> void:
	var zurd := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	await wait_physics(1)
	check_equal(zurd.get_passive_eat_time(), zurd.calm_eat_time, "while calm a Passive bite takes calm_eat_time")
	var hostile := director.spawn_zurd(ship.global_position + Vector3(-300.0, 0.0, 0.0))
	await wait_physics(1)
	hostile.anger.value = 1.0
	hostile.set_hostile(true)
	check_equal(zurd.get_passive_eat_time(), zurd.passive_eat_time, "with a Zurd Hostile elsewhere it's back to passive_eat_time")


func _landmark(at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.add_to_group(ZurdDirector.LANDMARK_GROUP)
	world.add_child(marker)
	marker.global_position = at
	return marker


func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	for i in get_mass_manager(world).hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	return fused[-1][0]
