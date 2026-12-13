extends "res://tests/test_case.gd"

## The neighbour pack (plan 2026-11-24-never-alone-grazers): one Grazer pack grazes around the ship
## wherever it goes, and catches up out of view when left far behind. Retired (off by default) since
## plan 2026-12-13-retire-neighbour-pack; the other tests here make a pack the neighbour by hand. The
## world has no terrain. The ship hovers at 100 m.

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


func test_the_neighbour_pack_is_retired_by_default() -> void:
	# Plan 2026-12-13-retire-neighbour-pack: the sculpture lure brings packs to the players instead.
	check(not director.neighbour_pack_enabled, "the neighbour pack is off by default")
	director.spawn_at_start = true
	director.grazer_count = 6
	director.pack_count = 3
	director.shadow_count = 0
	director.blast_calm_time = 0.1
	director.cloud_blast()
	await wait_until(func() -> bool: return not director.is_post_blast_calm(), 1.0)
	check(director.get_pack_count() > 0, "the cast has packs")
	check_equal(director.get_neighbour_pack(), -1, "but none of them follows the ship")


func test_turned_on_the_cast_has_one_neighbour_pack_nearest_the_ship() -> void:
	director.neighbour_pack_enabled = true
	director.spawn_at_start = true
	director.grazer_count = 6
	director.pack_count = 3
	director.shadow_count = 0
	director.blast_calm_time = 0.1
	director.cloud_blast()
	await wait_until(func() -> bool: return not director.is_post_blast_calm(), 1.0)
	var neighbour := director.get_neighbour_pack()
	check(neighbour >= 0, "the cast has a neighbour pack")
	var nearest := true
	for i in director.get_pack_count():
		nearest = nearest and _flat(director.get_pack_center(neighbour)) <= _flat(director.get_pack_center(i)) + 0.01
	check(nearest, "the pack nearest the ship")


func test_the_neighbour_pack_roams_around_the_ship() -> void:
	# Since plan 2026-12-13-sculpture-lure (Q6) every pack, this one too, stays on the grazing disc, and the
	# ship can't leave it either.
	var index := director.add_pack(Vector3(100.0, 100.0, 0.0))
	director.set_neighbour_pack(index)
	ship.global_position = Vector3(director.grazing_radius - 100.0, 100.0, 0.0)
	await wait_seconds(1.5)
	var goal := director.get_pack_goal(index)
	check(_flat(goal) <= director.neighbour_range.y + 1.0 and _flat(goal) >= director.neighbour_range.x - 1.0,
			"it picks its roam spots within range of the ship")
	var center := director.get_pack_center(index)
	check(Vector2(center.x, center.z).length() <= director.grazing_radius + 0.5, "its middle stays on the disc")
	check(_flat(director.get_pack_center(index)) <= director.neighbour_catch_up_distance,
			"and is near the ship")


func test_a_far_neighbour_pack_catches_up_out_of_view() -> void:
	var index := director.add_pack(Vector3(0.0, 100.0, 200.0))
	var members: Array[Zurd] = []
	for i in 3:
		var zurd := director.spawn_zurd(Vector3(i * 10.0, 100.0, 200.0), director.grazer_role)
		director.join_pack(zurd, index)
		members.append(zurd)
	director.set_neighbour_pack(index)
	ship.global_position = Vector3(1200.0, 100.0, 0.0)
	await wait_physics(2)
	var ok := await wait_until(func() -> bool:
		return _flat(director.get_pack_center(index)) <= director.grazer_return_distance.y + 1.0, 2.0)
	check(ok, "left far behind, the pack moves near the ship")
	var near := true
	var hidden := true
	for zurd in members:
		near = near and _flat(zurd.global_position) <= director.grazer_return_distance.y + director.pack_radius + 5.0
		hidden = hidden and not camera.is_position_in_frustum(zurd.global_position)
	check(near, "its members come with it")
	check(hidden, "out of view")


func test_a_dispatched_member_is_left_out_of_the_catch_up() -> void:
	var index := director.add_pack(Vector3(0.0, 100.0, 200.0))
	var members: Array[Zurd] = []
	for i in 3:
		var zurd := director.spawn_zurd(Vector3(i * 10.0, 100.0, 200.0), director.grazer_role)
		director.join_pack(zurd, index)
		members.append(zurd)
	director.set_neighbour_pack(index)
	await wait_physics(2)
	members[0].dispatch_swats = 1
	members[0].take_swat(Vector3.RIGHT * 20.0)
	check(members[0].is_dispatched(), "set-up: one member is dispatched")
	ship.global_position = Vector3(1200.0, 100.0, 0.0)
	var caught_up := await wait_until(func() -> bool: return _flat(director.get_pack_center(index)) <= director.grazer_return_distance.y + 1.0, 2.0)
	check(caught_up, "the pack still catches up")
	check(_flat(members[1].global_position) <= director.grazer_return_distance.y + director.pack_radius + 5.0, "with the members that are around")
	check(_flat(members[0].global_position) > director.neighbour_catch_up_distance, "but the dispatched one isn't moved: it drifts off")


func test_other_packs_stay_on_the_disc() -> void:
	var index := director.add_pack(Vector3(director.grazing_radius - 50.0, 100.0, 0.0))
	ship.global_position = Vector3(director.grazing_radius + 1500.0, 100.0, 0.0)
	await wait_seconds(1.5)
	var center := director.get_pack_center(index)
	check(Vector2(center.x, center.z).length() <= director.grazing_radius + 1.0, "an ordinary pack keeps to the disc")
	check(director.get_neighbour_pack() == -1, "and isn't a neighbour pack")


## Distance from the ship on the ground plane.
func _flat(point: Vector3) -> float:
	var at := ship.global_position
	return Vector2(point.x - at.x, point.z - at.z).length()
