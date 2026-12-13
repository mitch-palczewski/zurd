extends "res://tests/test_case.gd"

## The Zurds in the game world (Zurd Core Design Doc Â§5, Â§6, Â§12): the starting cast, feeding and
## grazing, Hostility by the wanted level, the roles' homes and hunting (Grazer packs, Shadows
## swooping back into view), three swats that dispatch, ramming, objects thrown to a Zurd, growth, and the
## space Zurds keep around each other and the ship. The world has no terrain unless a test needs it.
## The ship hovers at the origin's height of 100 m; Zurds are placed beside it. Many Zurds here are
## held still (wander speed 0), so they stay where a test puts them.

const AREA := Vector3(150.0, 100.0, 0.0)
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
## A small object to feed Zurds with: the slab at this size is 1.4 Ã— 0.9 Ã— 0.2 m.
const SMALL := 0.3

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


# ==============================================================================
# THE CAST
# ==============================================================================

func test_world_starts_with_its_cast() -> void:
	await _setup(true)
	await wait_frames(2)
	var shadows := director.get_zurds_with_role(director.shadow_role)
	var grazers := director.get_zurds_with_role(director.grazer_role)
	check(shadows.size() == director.shadow_count and grazers.size() == director.grazer_count,
			"the world starts with its cast: %d Shadows, %d Grazers" % [shadows.size(), grazers.size()])
	var placed := true
	var calm := true
	for zurd in director.get_zurds():
		placed = placed and zurd.get_parent() == world.get_node(^"Actors/Zurds") and zurd.global_basis.get_scale().is_equal_approx(Vector3.ONE)
		calm = calm and not zurd.is_hostile
	check(placed, "each is in Actors/Zurds, its body unscaled (Godot advises against scaling physics bodies)")
	check(calm, "each starts Passive")
	var sized := true
	for zurd in director.get_zurds():
		sized = sized and zurd.size >= zurd.role.body.x - 0.001 and zurd.size <= zurd.role.body.y + 0.001
	check(sized, "each starts at its own size, within its role's range")
	check_equal(director.get_pack_count(), director.pack_count, "the Grazers form their packs")
	var shares := true
	var with_pack := true
	for index in director.get_pack_count():
		var members := director.get_pack_members(index).size()
		shares = shares and absf(members - float(director.grazer_count) / director.pack_count) < 1.0
		for other in director.get_pack_count():
			with_pack = with_pack and (other == index or _flat(director.get_pack_center(index), director.get_pack_center(other)) >= director.pack_spacing)
	for grazer in grazers:
		with_pack = with_pack and grazer.pack_index >= 0 and _ground_distance_to(grazer, director.get_pack_center(grazer.pack_index)) <= director.pack_radius + 1.0
	check(shares, "the Grazers are shared out evenly between the packs")
	check(with_pack, "each Grazer starts by its pack's middle, the packs well apart")
	var in_view := true
	for shadow in shadows:
		in_view = in_view and _bearing_from_ship(shadow) <= director.shadow_role.view_arc + 5.0
		var distance := _ground_distance(shadow, ship)
		in_view = in_view and distance >= director.shadow_role.ship_distance.x - 30.0 and distance <= director.shadow_role.ship_distance.y + 30.0
	check(in_view, "each Shadow starts at its spot, in the players' view at its distance from the ship")


func test_grazer_keeps_to_its_pack() -> void:
	await _setup()
	# A pack that stays put, so only the Grazer moves.
	director.pack_speed = 0.0
	director.patrol_pack_speed = 0.0
	var pack := director.add_pack(AREA)
	var grazer := director.spawn_zurd(AREA + Vector3(400.0, 0.0, 0.0))
	director.join_pack(grazer, pack)
	var came_back := await wait_until(func() -> bool: return _ground_distance_to(grazer, AREA) <= director.pack_radius, 60.0)
	check(came_back, "a Grazer away from its pack heads back to it")
	var furthest := 0.0
	for frame in 30 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		furthest = maxf(furthest, _ground_distance_to(grazer, AREA))
	check(furthest <= director.pack_radius * 1.25, "and wanders around its middle (%.0f m out at most, pack radius %.0f m)" % [furthest, director.pack_radius])


func test_packs_head_for_loose_objects_they_smell() -> void:
	await _setup()
	director.pack_speed = 40.0
	director.patrol_pack_speed = 40.0
	var near := director.add_pack(AREA)
	var other := director.add_pack(AREA + Vector3(0.0, 0.0, 900.0))
	var food := spawn_object(OTHER, AREA + Vector3(400.0, 60.0, 0.0))
	var theirs := spawn_object(OTHER, AREA + Vector3(0.0, 0.0, 500.0))
	await wait_physics(2)
	check(director.is_pack_smelling_food(near) and _flat(director.get_pack_goal(near), food.global_position) < 1.0,
			"a pack heads for the nearest loose object within its scent")
	check(_flat(director.get_pack_goal(other), theirs.global_position) < 1.0,
			"and leaves an object nearer another pack to that pack")
	var arrived := await wait_until(func() -> bool: return director.get_pack_center(near).distance_to(food.global_position) <= 5.0, 20.0)
	check(arrived, "its middle gets there, rising to it")
	var grazer := director.spawn_zurd(director.get_pack_center(other))
	director.join_pack(grazer, other)
	await wait_physics(2)
	check(grazer.pack_center.is_equal_approx(director.get_pack_center(other)), "its members wander around its middle as it moves")


func test_packs_keep_apart_and_on_the_disc() -> void:
	await _setup()
	director.pack_speed = 40.0
	director.patrol_pack_speed = 40.0
	director.grazing_radius = 1000.0
	var first := director.add_pack(Vector3(0.0, 100.0, 0.0))
	var second := director.add_pack(Vector3(100.0, 100.0, 0.0))
	var stray := director.add_pack(Vector3(1600.0, 100.0, -1600.0))
	await wait_physics(2)
	check(Vector2(director.get_pack_center(stray).x, director.get_pack_center(stray).z).length() <= director.grazing_radius + 1.0,
			"a pack off the grazing disc is brought back onto it")
	var apart := await wait_until(func() -> bool: return _flat(director.get_pack_center(first), director.get_pack_center(second)) >= director.pack_spacing * 0.75, 10.0)
	check(apart, "packs too close move apart (%.0f m, spacing %.0f m)" % [_flat(director.get_pack_center(first), director.get_pack_center(second)), director.pack_spacing])
	var on_disc := true
	for frame in 5 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		for index in director.get_pack_count():
			var center := director.get_pack_center(index)
			on_disc = on_disc and Vector2(center.x, center.z).length() <= director.grazing_radius + 1.0
	check(on_disc, "and every pack roams within the disc")


func test_shadow_keeps_its_spot_in_view() -> void:
	await _setup()
	var shadow := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 250.0), director.shadow_role)
	var arc := director.shadow_role.view_arc
	var at_spot := func() -> bool: return shadow.global_position.distance_to(shadow.get_ship_spot()) <= shadow.role.home_radius * 1.5
	var arrived: bool = await wait_until(at_spot, 30.0)
	check(arrived, "a Shadow behind the ship comes round to its spot")
	check(_bearing_from_ship(shadow) <= arc + 10.0, "in the players' view (%.0fÂ° off the heading, arc %.0fÂ°)" % [_bearing_from_ship(shadow), arc])
	# Arrived means within 1.5 roaming radii of its spot, so that's the margin on its distance too.
	var margin := shadow.role.home_radius * 1.5
	check(_ground_distance(shadow, ship) >= shadow.role.ship_distance.x - margin, "at its distance, not on the ship's tail")
	hold(&"ship_forward")
	await wait_seconds(3.0)
	release(&"ship_forward")
	var kept_up: bool = await wait_until(at_spot, 30.0)
	check(kept_up, "when the ship flies on, it catches up to its spot again")


func test_shadow_out_of_view_swoops_back() -> void:
	await _setup()
	var camera := ship.get_viewport().get_camera_3d()
	var shadow := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 300.0), director.shadow_role)
	await wait_physics(2)
	check(camera != null and not camera.is_position_in_frustum(shadow.global_position), "set-up: a Shadow behind the ship, out of view")
	var swooped := await wait_until(func() -> bool: return shadow.is_swooping(), shadow.view_lost_time + 0.5)
	check(swooped, "out of view for view_lost_time, it swoops back")
	var fastest := 0.0
	var time := 0.0
	while not camera.is_position_in_frustum(shadow.global_position) and time < 10.0:
		await get_tree().physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
		fastest = maxf(fastest, shadow.velocity.length())
	check(camera.is_position_in_frustum(shadow.global_position), "and is back in view within seconds (%.1f s)" % time)
	check(fastest > shadow.role.travel_speed * 1.2, "faster than it travels (%.0f m/s, travel speed %.0f)" % [fastest, shadow.role.travel_speed])
	await wait_physics(2)
	check(not shadow.is_swooping(), "back in view, it stops swooping")


# ==============================================================================
# FEEDING AND APPETITE
# ==============================================================================

func test_passive_zurd_feeds_on_loose_objects_it_sees() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	zurd.graze_delay = 0.0
	var food := spawn_object(OTHER, AREA + Vector3(30.0, 0.0, 0.0))
	var out_of_sight := spawn_object(OTHER, AREA + Vector3(0.0, 0.0, zurd.sight_component.sight_radius + 50.0))
	var food_ref: WeakRef = weakref(food)
	var fastest := 0.0
	var time := 0.0
	var eating_from := -1.0
	while food_ref.get_ref() != null and time < 30.0:
		await get_tree().physics_frame
		time += 1.0 / Engine.physics_ticks_per_second
		if eating_from < 0.0 and zurd.mouth_component.is_eating():
			eating_from = time
		# The approach: holding the bite in its mouth can pull it along a little faster.
		if eating_from < 0.0:
			fastest = maxf(fastest, zurd.velocity.length())
	check(food_ref.get_ref() == null, "a Passive Zurd goes after a loose object it sees and eats it")
	check(not zurd.is_hostile, "while staying Passive")
	check(fastest <= zurd.movement_component.feeding_speed + 0.5, "it goes to it no faster than its feeding_speed (%.1f m/s, feeding speed %.1f)" % [fastest, zurd.movement_component.feeding_speed])
	check_near(time - eating_from, zurd.passive_eat_time, 1.0, "it eats a bite in its Passive bite time")
	check(is_instance_valid(out_of_sight), "it leaves an object out of sight alone")


func test_calm_zurds_graze_every_object_once_it_has_been_loose_a_while() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	zurd.graze_delay = 2.0
	var food := spawn_object(OTHER, AREA + Vector3(30.0, 0.0, 0.0))
	await wait_seconds(1.0)
	check(zurd.get_target() == null and is_instance_valid(food), "a fresh object is left alone")
	var grazing := await wait_until(func() -> bool: return zurd.get_target() == food, 3.0)
	check(grazing, "once it has been loose for graze_delay, the Zurd goes for it")
	check(not zurd.is_hostile, "while staying Passive")


func test_hostile_zurds_eat_fresh_objects_too() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	zurd.graze_delay = 1000.0
	var fresh := spawn_object(OTHER, AREA + Vector3(30.0, 0.0, 0.0))
	await wait_seconds(1.0)
	check(zurd.get_target() == null, "set-up: the Passive Zurd leaves the fresh object alone")
	_raise_level()
	var hunted := await wait_until(func() -> bool: return zurd.is_hostile and zurd.get_target() == fresh, 2.0)
	check(hunted, "once Hostile, it goes after it anyway")


func test_a_grown_object_is_tougher_to_chew() -> void:
	# Plans 2026-12-07-tough-big-objects, 2026-12-12-shrink-while-chewed: a bite of an object grown from
	# copies of one asset takes its copies left ^ big_bite_exponent (0.5) times as long, and takes one copy.
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	_raise_level()
	var single := spawn_object(SLAB, AREA + Vector3(20.0, 0.0, 0.0), SMALL)
	var aimed := await wait_until(func() -> bool: return zurd.is_hostile and zurd.get_target() == single, 2.0)
	check(aimed, "set-up: the Hostile Zurd goes for a single object")
	var single_speed := zurd.mouth_component.get_eat_speed()
	single.queue_free()
	await wait_physics(2)
	var grown := _grow(spawn_object(SLAB, AREA + Vector3(20.0, 0.0, 0.0), SMALL), 4)
	var parts := ObjectParts.of(grown)
	aimed = await wait_until(func() -> bool: return zurd.get_target() == grown, 2.0)
	check(aimed, "set-up: then for an object grown to 4 copies")
	check_near(zurd.mouth_component.get_eat_speed(), single_speed / 2.0, 0.001,
			"it chews the 4-copy object twice as slowly (exponent 0.5)")
	check_equal(zurd.get_toughness(single if is_instance_valid(single) else null), 1.0, "anything else is as tough as a single object")
	zurd.big_bite_exponent = 0.0
	check_equal(zurd.get_toughness(grown), 1.0, "exponent 0 turns it off")
	zurd.big_bite_exponent = 0.5
	zurd.mouth_component.eat_duration = 0.05
	var eaten := watch(EventBus.object_eaten)
	var bitten := await wait_until(func() -> bool: return eaten.size() > 0, 10.0)
	check(bitten, "it takes a bite")
	check(is_instance_valid(grown) and parts.count() == 3, "of one copy, the object still there (%d copies)" % parts.count())


func test_a_grown_object_shrinks_a_step_every_bite() -> void:
	# Plan 2026-12-12-shrink-while-chewed.
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	_raise_level()
	zurd.mouth_component.eat_duration = 0.3
	var grown := _grow(spawn_object(SLAB, AREA + Vector3(20.0, 0.0, 0.0), SMALL), 3)
	var parts := ObjectParts.of(grown)
	var sizes: Array[float] = [parts.get_size()]
	var counts: Array[int] = [parts.count()]
	var id := grown.get_instance_id()
	listen(EventBus.object_eaten, func(_eater: Node3D, obj: Node3D, _mass: Variant) -> void:
		if is_instance_valid(obj) and obj.get_instance_id() == id:
			counts.append(parts.count())
			sizes.append(parts.get_size()))
	var gone := await wait_until(func() -> bool: return _is_gone(id), 20.0)
	check(gone, "the Zurd eats the whole grown object")
	await wait_physics(1)
	check_equal(sizes.size(), 4, "in three bites, one per copy")
	# Each object_eaten fires before its copy goes, so the record lags a step: compare the sizes between.
	var shrank := true
	for i in range(2, sizes.size()):
		shrank = shrank and sizes[i] < sizes[i - 1]
	check(shrank, "getting smaller with every bite (%s)" % [sizes])


func test_zurds_share_a_grown_object_by_its_copies() -> void:
	# Plan 2026-12-12-shrink-while-chewed: a grown object has room for one Zurd per copy left, at most
	# max_chewers (3); a single object takes one.
	await _setup()
	var zurds: Array[Zurd] = []
	for offset in [Vector3(-25.0, 0.0, 0.0), Vector3(0.0, 0.0, 25.0), Vector3(0.0, 0.0, -25.0), Vector3(25.0, 0.0, 0.0)]:
		var zurd := _spawn_still_zurd(AREA + offset)
		zurd.mouth_component.eat_duration = 1000.0
		zurd.large_first_chance = 0.0
		zurds.append(zurd)
	_raise_level()
	var grown := _grow(spawn_object(SLAB, AREA, SMALL), 5)
	check_equal(director.get_chewer_room(grown), 3, "a 5-copy object has room for max_chewers (3)")
	var three := await wait_until(func() -> bool: return director.get_chewers(grown).size() == 3, 3.0)
	check(three, "three of the four Zurds go after it (%d)" % director.get_chewers(grown).size())
	var both := await wait_until(func() -> bool:
		return director.get_chewers(grown).filter(func(z: Zurd) -> bool: return z.mouth_component.is_eating()).size() >= 2, 15.0)
	check(both, "and several chew on it at once")
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	check(fx.is_bite_pulsing(grown), "it pulses red")
	# It shrinks to 2 copies: the room falls to 2 and the last to come leaves.
	var order := director.get_chewers(grown)
	var parts := ObjectParts.of(grown)
	while parts.count() > 2:
		parts.remove_last()
	check_equal(director.get_chewer_room(grown), 2, "a 2-copy object has room for two")
	var two := await wait_until(func() -> bool: return director.get_chewers(grown).size() == 2, 3.0)
	check(two, "so one Zurd leaves it (%d left)" % director.get_chewers(grown).size())
	var kept := director.get_chewers(grown)
	check(order[2] not in kept, "the last to come, not the first")
	# A chewer swatted off: the pulse holds while another still bites.
	var biting := kept.filter(func(z: Zurd) -> bool: return z.mouth_component.is_eating())
	if biting.size() == 2:
		(biting[0] as Zurd).take_swat(Vector3.RIGHT * 10.0)
		await wait_physics(2)
		check(fx.is_bite_pulsing(grown), "the pulse holds until the last chewer stops")
	check_equal(director.get_chewer_room(spawn_object(OTHER, AREA + Vector3(0.0, 200.0, 0.0))), 1, "a single object has room for one")


func test_the_last_copy_is_eaten_once_by_two_chewers() -> void:
	# Plan 2026-12-12-shrink-while-chewed: two Zurds biting the last copies together don't eat more than
	# there is.
	await _setup()
	var first := _spawn_still_zurd(AREA + Vector3(-12.0, 0.0, 0.0))
	var second := _spawn_still_zurd(AREA + Vector3(12.0, 0.0, 0.0))
	_raise_level()
	var grown := _grow(spawn_object(SLAB, AREA, SMALL), 2)
	for zurd in [first, second]:
		zurd.mouth_component.eat_duration = 1000.0
	var both := await wait_until(func() -> bool: return first.mouth_component.is_eating() and second.mouth_component.is_eating(), 15.0)
	if not check(both, "set-up: both Zurds chew on the 2-copy object"):
		return
	var eaten: Array = []
	var id := grown.get_instance_id()
	listen(EventBus.object_eaten, func(_eater: Node3D, obj: Node3D, _mass: Variant) -> void:
		if is_instance_valid(obj) and obj.get_instance_id() == id:
			eaten.append(id))
	for zurd in [first, second]:
		zurd.mouth_component.eat_duration = 0.05
	var gone := await wait_until(func() -> bool: return _is_gone(id), 10.0)
	check(gone, "they finish it")
	await wait_physics(3)
	check(eaten.size() <= 2, "in no more bites than it had copies (%d)" % eaten.size())


func test_a_zurd_bites_a_large_object_from_its_surface_while_it_pulses_red() -> void:
	# Plan 2026-12-12-zurd-feeding-large-objects: the mouth holds where it first touched, so the Zurd
	# doesn't sink into a large object, and the object pulses red while the bite is under way.
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	_raise_level()
	zurd.big_bite_exponent = 0.0
	zurd.mouth_component.eat_duration = 1.5
	var grown := spawn_object(SLAB, AREA + Vector3(30.0, 0.0, 0.0), 1.0)
	var parts := ObjectParts.of(grown)
	for i in 26:
		parts.absorb(ObjectParts.new(1.0), ObjectParts.SizeMode.ADD_VOLUMES)
	ObjectParts.resize_children(grown, 1.0, parts.get_size())
	var bounds := get_body_bounds(grown)
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	var started := await wait_until(func() -> bool: return zurd.mouth_component.is_eating(), 10.0)
	if not check(started, "set-up: it starts biting the large object"):
		return
	check(fx.is_bite_pulsing(grown), "the object pulses red while the bite is under way")
	var meshes := grown.find_children("*", "MeshInstance3D", true, false)
	check(not meshes.is_empty() and meshes.all(func(m: MeshInstance3D) -> bool: return m.material_overlay != null), "on its meshes")
	var eaten := watch(EventBus.object_eaten)
	var deepest := -INF
	var body_inside := false
	for frame in 240:
		if not eaten.is_empty() or not is_instance_valid(grown):
			break
		await wait_physics(1)
		if not zurd.mouth_component.is_eating():
			continue
		deepest = maxf(deepest, _depth_inside(bounds, grown.to_local(zurd.mouth_component.get_mouth_position())))
		body_inside = body_inside or _depth_inside(bounds, grown.to_local(zurd.global_position)) > 0.0
	check(not eaten.is_empty(), "it takes a bite")
	check(deepest < 0.5, "its mouth stays at the surface, not in the middle (%.2f m deep, the object's half-thickness %.2f m)" % [deepest, bounds.size[bounds.get_shortest_axis_index()] * 0.5])
	check(not body_inside, "its body never sinks inside the object")
	await wait_physics(2)
	check(not fx.is_bite_pulsing(grown) or zurd.mouth_component.is_eating(), "the pulse ends with the bite")


func test_the_red_pulse_stops_when_a_bite_is_interrupted() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	_raise_level()
	zurd.mouth_component.eat_duration = 100.0
	var single := spawn_object(SLAB, AREA + Vector3(20.0, 0.0, 0.0), SMALL)
	var other := spawn_object(SLAB, AREA + Vector3(-60.0, 0.0, 0.0), SMALL)
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	if not check(await wait_until(func() -> bool: return zurd.mouth_component.is_eating(), 10.0), "set-up: biting"):
		return
	check(fx.is_bite_pulsing(single), "a single object pulses red too")
	check(not fx.is_bite_pulsing(other), "only the object being bitten")
	single.global_position += Vector3(0.0, 80.0, 0.0)
	single.linear_velocity = Vector3.UP * 100.0
	await wait_physics(3)
	check(not zurd.mouth_component.is_eating(), "set-up: the bite is interrupted")
	check(not fx.is_bite_pulsing(single), "the pulse stops")
	var meshes := single.find_children("*", "MeshInstance3D", true, false)
	check(meshes.all(func(m: MeshInstance3D) -> bool: return m.material_overlay == null), "and its meshes are back to normal")


func test_zurds_prefer_large_objects_within_twice_the_distance() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	var sight := zurd.sight_component
	var single := spawn_object(SLAB, AREA + Vector3(20.0, 0.0, 0.0), SMALL)
	var large := spawn_object(SLAB, AREA + Vector3(0.0, 0.0, 35.0), SMALL)
	ObjectParts.of(large).absorb(ObjectParts.new(SMALL), ObjectParts.SizeMode.ADD_VOLUMES)
	await wait_physics(1)
	check(sight.find_loose_target(AREA, Callable(), true) == large, "preferring large, it takes a large object less than twice as far")
	check(sight.find_loose_target(AREA, Callable(), false) == single, "otherwise the nearest")
	check(sight.find_target(AREA, Callable(), true) == large, "a Hostile Zurd's pick too")
	large.global_position = AREA + Vector3(0.0, 0.0, 45.0)
	check(sight.find_loose_target(AREA, Callable(), true) == single, "but not one more than twice as far")
	large.global_position = AREA + Vector3(0.0, 0.0, 35.0)
	zurd.large_first_chance = 1.0
	_raise_level()
	check(await wait_until(func() -> bool: return zurd.get_target() == large, 2.0), "a Zurd with large_first_chance 1 goes for it")


## How far [param point] is inside [param box] (both in the object's space), to its nearest face;
## negative outside.
func _depth_inside(box: AABB, point: Vector3) -> float:
	var depth := INF
	for axis in 3:
		depth = minf(depth, minf(point[axis] - box.position[axis], box.end[axis] - point[axis]))
	return depth


# ==============================================================================
# HUNTING (one rule for every role)
# ==============================================================================

func test_hostile_zurds_of_every_role_go_for_the_nearest_thing_they_see() -> void:
	# Plan 2026-12-12-zurd-wanted-level: loose objects and sculpture pieces alike, nearest to the Zurd,
	# and no sculpture is too small.
	await _setup()
	var sculpture := await _make_sculpture(AREA + Vector3(0.0, 0.0, -40.0), 2)
	var shadow := _spawn_still_zurd(AREA, director.shadow_role)
	var near_shadow := spawn_object(OTHER, AREA + Vector3(20.0, 0.0, 0.0))
	spawn_object(OTHER, AREA + Vector3(-60.0, 0.0, 0.0))
	_raise_level()
	await wait_physics(3)
	check(shadow.is_hostile, "set-up: the Shadow is Hostile")
	check(shadow.get_target() == near_shadow, "a Hostile Shadow goes after the object nearest itself, not the ship")
	near_shadow.queue_free()
	await wait_physics(3)
	var target := shadow.get_target() as MassPiece
	check(target != null and target.mass == sculpture, "a small sculpture nearer than the next loose object comes next")


func test_hostile_grazers_eat_sculptures_calm_ones_leave_them_alone() -> void:
	await _setup()
	var sculpture := await _make_sculpture(AREA + Vector3(0.0, 0.0, -40.0), 2)
	var grazer := _spawn_still_zurd(AREA)
	var loose := spawn_object(OTHER, AREA + Vector3(30.0, 0.0, 0.0))
	await wait_seconds(1.0)
	check(not (grazer.get_target() is MassPiece), "a calm Grazer leaves sculptures alone")
	_raise_level()
	await wait_physics(3)
	check(grazer.get_target() == loose, "a Hostile Grazer goes after the nearest thing: here the loose object")
	loose.queue_free()
	await wait_physics(3)
	var target := grazer.get_target() as MassPiece
	check(target != null and target.mass == sculpture, "then the sculpture")


func test_hostile_zurd_reaches_food_right_beside_it() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	# Off to the side and close: at full speed its turning circle is wider than the gap.
	var food := spawn_object(OTHER, AREA + Vector3(8.0, 0.0, 0.0))
	_raise_level()
	var ate := await wait_until_freed(food, 8.0)
	check(ate, "a Hostile Zurd turns onto food right beside it and eats it, instead of circling it")


func test_one_zurd_per_target() -> void:
	await _setup()
	var first := _spawn_still_zurd(AREA)
	var second := _spawn_still_zurd(AREA + Vector3(40.0, 0.0, 0.0))
	var food := spawn_object(OTHER, AREA + Vector3(10.0, 0.0, 0.0))
	for zurd in [first, second]:
		_raise_level()
	await wait_physics(3)
	check(first.get_target() == food, "the nearer Zurd goes after the object")
	check(second.get_target() != food, "the other leaves it alone (it's claimed)")
	first.take_swat(Vector3.RIGHT * 10.0)
	var taken_over := await wait_until(func() -> bool: return second.get_target() == food, 1.0)
	check(taken_over, "when the first Zurd is swatted off it, the other may take it")


func test_zurds_share_a_sculpture_by_pieces() -> void:
	await _setup()
	var sculpture := await _make_sculpture(AREA + Vector3(0.0, 0.0, -40.0), 3)
	var first := _spawn_still_zurd(AREA)
	var second := _spawn_still_zurd(AREA + Vector3(20.0, 0.0, 0.0))
	for zurd in [first, second]:
		_raise_level()
	await wait_physics(3)
	var a := first.get_target() as MassPiece
	var b := second.get_target() as MassPiece
	check(a != null and b != null and a.mass == sculpture and b.mass == sculpture, "both Zurds go after the sculpture")
	check(a != b, "but after different pieces of it")


# ==============================================================================
# SWATS AND HITS
# ==============================================================================

func test_swats_stun_a_zurd_and_the_last_dispatches_it() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	zurd.graze_delay = 0.0
	zurd.blast_drift_time = Vector2(1.0, 1.0)
	check_equal(zurd.dispatch_swats, 3, "every Zurd takes three swats")
	var stunned := watch(EventBus.zurd_stunned)
	var dispatched := watch(EventBus.zurd_dispatched)
	var food := spawn_object(SLAB, _in_mouth(zurd), SMALL)
	await wait_seconds(0.5)
	check(zurd.mouth_component.is_eating(), "set-up: the Zurd is nibbling")
	for swat in zurd.dispatch_swats - 1:
		zurd.take_swat(Vector3.RIGHT * 10.0)
		check(zurd.is_stunned() and not zurd.is_driven_off(), "swat %d stuns the Zurd" % (swat + 1))
		check(not zurd.mouth_component.is_eating(), "and stops its bite")
		await wait_seconds(zurd.stun_time + 0.2)
	check(is_instance_valid(food), "a bite cut short leaves the object whole")
	check_equal(stunned.size(), zurd.dispatch_swats - 1, "zurd_stunned fires for each stun")
	zurd.take_swat(Vector3.RIGHT * 10.0)
	check(zurd.is_dispatched() and zurd.is_expelled(), "the last swat dispatches it, like a cloud's blast")
	check_equal(dispatched.size(), 1, "zurd_dispatched fires")
	check(not zurd.is_hostile, "it's calm on its way out")
	check(not director.get_zurds().has(zurd), "and no longer directed")
	await wait_seconds(zurd.hit_cooldown + 0.1)
	zurd.take_swat(Vector3.RIGHT * 10.0)
	check_equal(zurd.swats, zurd.dispatch_swats, "swats don't count any more")
	var gone := await wait_until_freed(zurd, 1.0 + zurd.stun_time + zurd.blast_shrink_time + 2.0)
	check(gone, "it drifts off dazed, then shrinks away and despawns")


func test_every_zurd_takes_the_same_swats() -> void:
	await _setup()
	var timid := _spawn_still_zurd(AREA)
	var bold := _spawn_still_zurd(AREA + Vector3(0.0, 0.0, 60.0), director.shadow_role)
	timid.temperament.boldness = 0.0
	bold.temperament.boldness = 1.0
	bold.set_size(bold.size + 2.0)
	for zurd in [timid, bold]:
		for swat in zurd.dispatch_swats - 1:
			zurd.take_swat(Vector3.RIGHT * 10.0)
			await wait_seconds(zurd.get_stun_time() + 0.2)
	check(not timid.is_driven_off() and not bold.is_driven_off(), "one swat short dispatches neither a timid nor a bold, grown one")
	director.start_threat()
	director.threat.add(1000.0)
	timid.take_swat(Vector3.RIGHT * 10.0)
	bold.take_swat(Vector3.RIGHT * 10.0)
	check(timid.is_dispatched() and bold.is_dispatched(), "the last dispatches both, at any Threat")


func test_each_swat_costs_the_head_detail() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	var other := _spawn_still_zurd(AREA + Vector3(0.0, 0.0, 60.0))
	var mesh := load("res://assets/meshes/Zurd_01.res") as ArrayMesh
	var surfaces: Array = mesh.get(&"_surfaces") if mesh else []
	check(surfaces.any(func(surface: Dictionary) -> bool: return not (surface.get("lods", []) as Array).is_empty()),
			"the head mesh has coarser levels of detail to fall to")
	check_equal(zurd.wound_lods.size(), zurd.dispatch_swats + 1, "one detail step per swat, the last once dispatched")
	var whole := zurd.body_mesh.mesh
	var triangles := Zurd.count_triangles(whole)
	for swat in zurd.dispatch_swats:
		zurd.take_swat(Vector3.RIGHT * 10.0)
		var now := Zurd.count_triangles(zurd.body_mesh.mesh)
		check(now < triangles, "swat %d leaves the head fewer triangles (%d, from %d)" % [swat + 1, now, triangles])
		triangles = now
		await wait_seconds(zurd.get_stun_time() + 0.2)
	check(zurd.is_dispatched(), "set-up: the last swat dispatches it")
	check(zurd.body_mesh.mesh.get(&"_surfaces").all(func(surface: Dictionary) -> bool: return (surface.get("lods", []) as Array).is_empty()),
			"a wounded head has no LODs of its own, so distance doesn't change it")
	check(other.body_mesh.mesh == whole, "another Zurd keeps its whole head: wounds are each Zurd's own")
	var third := _spawn_still_zurd(AREA + Vector3(0.0, 0.0, -60.0))
	other.take_swat(Vector3.RIGHT * 10.0)
	third.take_swat(Vector3.RIGHT * 10.0)
	check(other.body_mesh.mesh == third.body_mesh.mesh, "Zurds with the same wounds share one head mesh")


func test_one_swat_counts_once_and_a_stunned_zurd_is_immune() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	# A swat is a spread of projectiles, several of which can hit the same Zurd at once.
	for projectile in 5:
		zurd.take_swat(Vector3.RIGHT * 10.0)
	check_equal(zurd.swats, 1, "hits within the hit cooldown count once")
	await wait_seconds(zurd.hit_cooldown + 0.1)
	check(zurd.is_stunned() and zurd.is_swat_immune(), "set-up: past the cooldown it's still stunned")
	zurd.take_swat(Vector3.RIGHT * 10.0)
	check_equal(zurd.swats, 1, "a swat while it's stunned doesn't count: no spamming it to dispatch")
	await wait_seconds(zurd.get_stun_time())
	check(not zurd.is_stunned() and not zurd.is_swat_immune(), "set-up: the stun is over")
	zurd.take_swat(Vector3.RIGHT * 10.0)
	check_equal(zurd.swats, 2, "after the stun, the next swat counts")


func test_ramming_a_zurd_counts_as_a_swat() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(ship.global_position - ship.global_basis.z * 25.0)
	hold(&"ship_forward")
	var hit := await wait_until(func() -> bool: return zurd.swats >= 1, 5.0)
	release(&"ship_forward")
	check(hit, "flying the ship into a Zurd counts as a swat")


func test_a_launched_object_feeds_the_zurd_it_hits() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	var size := zurd.size
	var stunned := watch(EventBus.zurd_stunned)
	var eaten := watch(EventBus.object_eaten)
	var thrown := spawn_object(SLAB, AREA + Vector3(30.0, 0.0, 0.0), 0.5, Vector3(-30.0, 0.0, 0.0))
	var caught := await wait_until(func() -> bool: return zurd.get_target() == thrown, 3.0)
	check(caught, "a launched object flying into a Zurd is food: it goes for it at once")
	var ate := await wait_until_freed(thrown, 4.0)
	check(ate and eaten.any(func(event: Array) -> bool: return event[0] == zurd), "and eats it quickly")
	check(stunned.is_empty() and zurd.swats == 0, "no stun, and not a swat")
	check_near(zurd.size, size + zurd.growth_per_bite, 0.0001, "it grows, like every bite")


# ==============================================================================
# GROWTH
# ==============================================================================

func test_eating_grows_a_zurd_up_to_the_cap() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	var food := spawn_object(SLAB, _in_mouth(zurd), SMALL)
	var size := zurd.size
	check(await wait_until_freed(food, zurd.passive_eat_time + 2.0), "set-up: the Zurd eats an object")
	check_near(zurd.size, size + zurd.growth_per_bite, 0.0001, "each part it eats grows it by growth_per_bite")
	var crumb := Node3D.new()
	for bite in ceili(zurd.max_size / zurd.growth_per_bite) + 5:
		EventBus.object_eaten.emit(zurd, crumb, null)
	crumb.free()
	check_near(zurd.size, zurd.max_size, 0.0001, "up to max_size")
	await wait_seconds(1.0)
	check_near(zurd.size, zurd.max_size, 0.0001, "and it stays big")


func test_a_growing_zurd_scales_all_its_parts_together() -> void:
	await _setup()
	var zurd := _spawn_still_zurd(AREA)
	var other := _spawn_still_zurd(AREA + Vector3(0.0, 0.0, 60.0))
	var parts := _parts_at_size_one(zurd)
	zurd.set_size(3.0)
	await wait_physics(1)
	var grown := _parts_at_size_one(zurd)
	var together := true
	for i in parts.size():
		together = together and is_equal_approx(grown[i], parts[i])
	check(together, "its mesh, body, mouth, hit area and health bar all grow with it %s" % [grown])
	check(zurd.global_basis.get_scale().is_equal_approx(Vector3.ONE), "its body node stays unscaled")
	check(other.get_body_radius() < zurd.get_body_radius() * 0.5, "the other Zurds keep their size: the shapes are its own")
	check(is_equal_approx(_parts_at_size_one(other)[0], parts[0]), "the other Zurd's parts are as they were")


func test_bigger_zurds_are_slower() -> void:
	await _setup()
	var zurd := director.spawn_zurd(AREA)
	var speed := zurd.movement_component.hunting_speed
	var size := zurd.size
	zurd.set_size(size + 2.0)
	check_near(zurd.movement_component.hunting_speed, speed * pow(zurd.size / size, -zurd.size_slowdown), 0.001, "bigger is slower")
	check_equal(zurd.dispatch_swats, 3, "but no tougher: three swats still dispatch it")


# ==============================================================================
# GETTING AROUND
# ==============================================================================

func test_zurds_keep_out_of_each_others_bubbles() -> void:
	await _setup()
	var first := _spawn_still_zurd(AREA)
	var second := _spawn_still_zurd(AREA + Vector3(1.0, 0.0, 0.0))
	var reach := func() -> float: return first.movement_component.get_bubble_radius(first) + first.movement_component.get_bubble_radius(second)
	var apart := func() -> bool: return first.global_position.distance_to(second.global_position) >= reach.call() * 0.75
	check(await wait_until(apart, 3.0), "two Zurds on top of each other push apart, out of most of their bubbles")
	first.set_size(3.0)
	check(await wait_until(apart, 3.0), "a Zurd's bubble grows with it (%.0f m apart, bubbles %.0f m)" % [first.global_position.distance_to(second.global_position), reach.call()])


func test_zurds_keep_out_of_the_ships_space() -> void:
	await _setup()
	var idle := _spawn_still_zurd(ship.global_position + Vector3(10.0, 0.0, 0.0))
	var space := idle.movement_component.ship_space
	var out := await wait_until(func() -> bool: return idle.global_position.distance_to(ship.global_position) >= space * 0.85, 6.0)
	check(out, "a Zurd inside the space around the ship is pushed out of it")
	var hungry := _spawn_still_zurd(ship.global_position + Vector3(0.0, 0.0, 90.0))
	hungry.graze_delay = 0.0
	var food := spawn_object(OTHER, ship.global_position + Vector3(0.0, 0.0, 20.0))
	var fetched := await wait_until_freed(food, 25.0)
	check(fetched, "but one may dip in for food there")
	var left := await wait_until(func() -> bool: return hungry.global_position.distance_to(ship.global_position) >= space * 0.85, 8.0)
	check(left, "and leaves again after")


func test_wandering_zurds_keep_clear_of_the_terrain() -> void:
	world = await load_world(true)
	director = get_zurd_director(world)
	ship = get_ship(world)
	var zurds: Array[Zurd] = []
	for i in 8:
		var angle := TAU * i / 8.0
		var at := Vector3(cos(angle), 0.0, sin(angle)) * 120.0
		at.y = _ground_height(at) + 8.0
		zurds.append(director.spawn_zurd(at))
	var clearance := zurds[0].movement_component.ground_clearance
	var samples := 0
	var scraping := 0
	for frame in 60 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if frame % 10 != 0:
			continue
		for zurd in zurds:
			samples += 1
			if zurd.global_position.y - _ground_height(zurd.global_position) < 2.0:
				scraping += 1
	var share := float(scraping) / samples
	check(share < 0.05, "wandering Zurds stay clear of the terrain: within 2 m of the ground %.1f%% of the time (ground clearance %.0f m)" % [share * 100.0, clearance])


# ==============================================================================
# HELPERS
# ==============================================================================

## Loads the world, with its starting cast when [param with_zurds], and keeps the ship hovering where
## the Zurds are placed relative to it.
func _setup(with_zurds := false) -> void:
	world = await load_world(false, with_zurds)
	director = get_zurd_director(world)
	ship = get_ship(world)
	if not with_zurds:
		ship.global_position = Vector3(0.0, 100.0, 0.0)


## Raises the wanted level to [param level] and holds it there (no decay, no Pursuit waves), so every
## Zurd turns Hostile (plan 2026-12-12-zurd-wanted-level).
func _raise_level(level := 1) -> void:
	director.start_threat()
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	for i in threat.wave_sizes.size():
		threat.wave_sizes[i] = 0
	threat.reset()
	threat.add(threat.level_scores[level])


## A Zurd of [param role] (a Grazer when null) at [param at] that doesn't wander (it still hunts, eats
## and retreats).
func _spawn_still_zurd(at: Vector3, role: ZurdRole = null) -> Zurd:
	var zurd := director.spawn_zurd(at, role)
	zurd.movement_component.wander_speed = 0.0
	return zurd


## Where a small object sits in [param zurd]'s mouth, clear of its body.
func _in_mouth(zurd: Zurd) -> Vector3:
	var radius := 1.0
	for child in zurd.mouth_component.get_children():
		var shape := child as CollisionShape3D
		if shape and shape.shape is SphereShape3D:
			radius = (shape.shape as SphereShape3D).radius
	return zurd.mouth_component.get_mouth_position() - zurd.global_basis.z.normalized() * radius * 0.7


## A sculpture of [param parts] different objects at [param at], fused by contact signals.
func _make_sculpture(at: Vector3, parts: int) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	var models := [THIRD, SLAB, OTHER]
	for i in range(2, parts):
		await _add_to_sculpture(mass, models[(i - 2) % models.size()])
	return mass


func _add_to_sculpture(mass: SculptureMass, path: String) -> void:
	var extra := spawn_beside(path, mass, Vector3.UP)
	_hit(extra, mass)
	await wait_physics(2)


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in get_mass_manager(world).hits_to_fuse:
		body.body_entered.emit(other)


func _ground_height(at: Vector3) -> float:
	var from := Vector3(at.x, 2000.0, at.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4000.0, 1)
	var hit := ship.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"].y if not hit.is_empty() else -1000.0


## [param zurd]'s mesh scale, body, mouth and hit radii and health bar height, each divided by its
## size: the same at any size when its parts grow together.
func _parts_at_size_one(zurd: Zurd) -> Array[float]:
	var radii: Array[float] = []
	for parent: Node in [zurd, zurd.mouth_component, zurd.hit_area]:
		for child in parent.get_children():
			var shape := child as CollisionShape3D
			if shape and shape.shape is SphereShape3D:
				radii.append((shape.shape as SphereShape3D).radius / zurd.size)
				break
	radii.append(zurd.body_mesh.scale.x / zurd.size)
	radii.append(zurd.health_label.position.y / zurd.size)
	return radii


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _ground_distance(a: Node3D, b: Node3D) -> float:
	return _ground_distance_to(a, b.global_position)


func _ground_distance_to(a: Node3D, point: Vector3) -> float:
	var offset := a.global_position - point
	return Vector2(offset.x, offset.z).length()


## How far (degrees) [param zurd] is off the ship's heading, seen from above.
func _bearing_from_ship(zurd: Node3D) -> float:
	var forward := -ship.global_basis.z
	var offset := zurd.global_position - ship.global_position
	return absf(rad_to_deg(Vector2(forward.x, forward.z).angle_to(Vector2(offset.x, offset.z))))


## Grows [param body] to [param copies] copies of itself, resizing it as the MassManager would.
func _grow(body: RigidBody3D, copies: int) -> RigidBody3D:
	var parts := ObjectParts.of(body)
	while parts.count() < copies:
		var old_size := parts.get_size()
		parts.absorb(ObjectParts.new(SMALL), ObjectParts.SizeMode.ADD_VOLUMES)
		ObjectParts.resize_children(body, old_size, parts.get_size())
	return body


## True once the object with [param id] has been eaten (freed or on its way).
func _is_gone(id: int) -> bool:
	var obj := instance_from_id(id) as Node
	return obj == null or obj.is_queued_for_deletion()
