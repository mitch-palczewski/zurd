extends "res://tests/test_case.gd"

## Cloud targets (plan 2026-12-06-cloud-targets): after every 5 launched objects join a sculpture it
## gets a cyan ring with triangles around it; a fresh launch through it joins the sculpture and turns
## it into a cloud; 2 misses hide it and start the count again; while they're on, sculptures don't
## become clouds by size. They're separate from shape targets: each is switched on by itself, each
## counts its own misses, and a launch through the shape ring counts toward the next cloud target.
## Hits are made by emitting the target area's body_entered, as the physics engine does. The world has
## no terrain.

## Six different models, so the test sculptures' objects fuse side by side rather than combine.
const MODELS: Array[String] = [
	"res://scenes/objects/rigid/GEO_Stock_02_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_03_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_04_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn",
]
const SHIP_AT := Vector3(0.0, 150.0, 0.0)
const AREA := Vector3(0.0, 150.0, -200.0)
const RoundKeeperScript := preload("res://scenes/world/round_keeper.gd")
const ShipInteriorScript := preload("res://scenes/characters/player/interior/ship_interior.gd")

var world: Node3D
var manager: MassManager
var shaper: SculptureShaper
var _next_model := 0


func before_each() -> void:
	await _load(false)


func after_each() -> void:
	get_tree().paused = false
	Difficulty.set_shape_targets(false)
	Difficulty.set_cloud_targets(false)


func test_a_cloud_target_comes_after_five_launched_joins() -> void:
	var mass := await _make_sculpture(AREA)
	check_equal(mass.cloud_target_count, 0, "a sculpture of objects nobody launched counts nothing")
	await _add_to(mass)
	check_equal(mass.cloud_target_count, 0, "nor does another of them joining")
	for join in shaper.cloud_target_every - 1:
		await _launched_join(mass)
	await wait_physics(3)
	check(shaper.get_cloud_target(mass) == null, "no cloud target after %d launched joins" % (shaper.cloud_target_every - 1))
	await _launched_join(mass)
	var target := await _wait_for_cloud_target(mass)
	if not check(target != null, "one after the %dth" % shaper.cloud_target_every):
		return
	check(target.get_parent() == mass, "a child of the sculpture, so it goes with it")
	check_equal(mass.cloud_target_count, 0, "the count starts again")
	check(shaper.get_target(mass) == null, "shape targets are off: no shape target")
	var material := target.ring.material_override as StandardMaterial3D
	check(Color(material.albedo_color, 1.0).is_equal_approx(shaper.cloud_target_color), "in the cloud target's colour")
	var triangles := target.get(&"triangles") as MeshInstance3D
	if check(triangles != null and triangles.get_parent() == target.ring, "with triangles on the ring"):
		check_equal((triangles.mesh as ArrayMesh).surface_get_array_len(0), int(target.get(&"triangle_count")) * 6, "%d of them, seen from both sides" % target.get(&"triangle_count"))
		var turn := triangles.rotation.y
		await wait_frames(10)
		check(not is_equal_approx(triangles.rotation.y, turn), "turning around it")
	var camera := get_viewport().get_camera_3d()
	var toward := (camera.global_position - mass.global_transform * mass.center_of_mass).normalized()
	check((target.global_position - mass.global_transform * mass.center_of_mass).dot(toward) > 0.0, "in front of the sculpture, toward the camera")


func test_a_new_sculpture_of_two_launched_objects_counts_once() -> void:
	var fused := watch(EventBus.object_fused)
	var first := _launched(spawn_object(MODELS[0], AREA))
	var second := _launched(spawn_beside(MODELS[1], first, Vector3.DOWN))
	_hit(first, second)
	await wait_physics(2)
	if not check(fused.size() == 2, "set-up: the two fused into a new sculpture"):
		return
	var mass: SculptureMass = fused[-1][0]
	check_equal(mass.cloud_target_count, 1, "counted as one join")


func test_a_fresh_launch_through_it_makes_a_cloud() -> void:
	var mass := await _make_sculpture_with_cloud_target()
	var target := shaper.get_cloud_target(mass)
	if not check(target != null, "set-up: a cloud target"):
		return
	check(mass.get_part_count() < manager.cloud_threshold_count, "set-up: well under the cloud size")
	var hits := watch(EventBus.cloud_target_hit)
	var formed := watch(EventBus.cloud_formed)
	var parts := mass.get_part_count()
	var body := _launched(spawn_object(MODELS[5], target.global_position))
	target.area.body_entered.emit(body)
	await wait_physics(2)
	check(not is_instance_valid(body), "the object left its loose body")
	check_equal(mass.get_part_count(), parts + 1, "and joined the sculpture")
	check(hits.size() == 1 and hits[0][0] == mass, "cloud_target_hit names the sculpture")
	check(mass.is_cloud and formed.size() == 1 and formed[0][0] == mass, "the sculpture becomes a cloud at once")
	check(shaper.get_cloud_target(mass) == null and (not is_instance_valid(target) or target.is_popping()), "the ring pops")


func test_only_fresh_launches_count() -> void:
	shaper.target_hit_window = 0.5
	var mass := await _make_sculpture_with_cloud_target()
	var target := shaper.get_cloud_target(mass)
	if not check(target != null, "set-up: a cloud target"):
		return
	var broken_off := spawn_object(MODELS[5], target.global_position)
	broken_off.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	var not_launched := spawn_object(MODELS[4], target.global_position + Vector3(0.0, 30.0, 0.0))
	var stale := _launched(spawn_object(MODELS[3], target.global_position + Vector3(0.0, -30.0, 0.0)))
	await wait_seconds(shaper.target_hit_window + 0.5)
	for body in [broken_off, not_launched, stale]:
		target.area.body_entered.emit(body)
	await wait_physics(2)
	check(not mass.is_cloud, "objects knocked off a sculpture, never launched, or launched longer ago than the window make no cloud")
	check(shaper.get_cloud_target(mass) == target, "and the target stays")


func test_two_misses_hide_it_then_five_more_joins_bring_it_back() -> void:
	var mass := await _make_sculpture_with_cloud_target()
	var target := shaper.get_cloud_target(mass)
	if not check(target != null, "set-up: a cloud target"):
		return
	await _add_to(mass)
	check_equal(mass.cloud_target_misses, 0, "an object nobody launched joining isn't a miss")
	await _launched_join(mass)
	check_equal(mass.cloud_target_misses, 1, "a fresh launch joining without going through the ring is")
	check(shaper.get_cloud_target(mass) == target, "one miss leaves it")
	await _launched_join(mass)
	check(shaper.get_cloud_target(mass) == null and (not is_instance_valid(target) or target.is_popping()), "the 2nd miss hides it")
	check(mass.cloud_target_misses == 0 and mass.cloud_target_count == 0, "and starts the count again")
	for join in shaper.cloud_target_every - 1:
		await _launched_join(mass)
	await wait_physics(3)
	check(shaper.get_cloud_target(mass) == null, "still hidden after %d more launched joins" % (shaper.cloud_target_every - 1))
	await _launched_join(mass)
	check(await _wait_for_cloud_target(mass) != null, "back after the %dth, for good: it always comes back" % shaper.cloud_target_every)


func test_no_clouds_by_size_while_cloud_targets_are_on() -> void:
	manager.cloud_threshold_count = 3
	check(not manager.clouds_by_size, "set-up: cloud targets on turn clouds by size off")
	var mass := await _make_sculpture(AREA)
	await _add_to(mass)
	await _add_to(mass)
	check(mass.get_part_count() > manager.cloud_threshold_count and not mass.is_cloud, "a sculpture past the cloud size stays a sculpture")
	shaper.cloud_targets_on = false
	await wait_physics(2)
	check(manager.clouds_by_size, "with cloud targets off, clouds by size are back")
	check(mass.is_cloud, "and the sculpture past the size becomes a cloud")


func test_each_kind_is_switched_on_by_itself() -> void:
	shaper.cloud_targets_on = false
	shaper.shape_targets_on = true
	var mass := await _make_sculpture(AREA)
	# No shape target yet, or these launches would be its misses and hide it.
	var min_parts := shaper.target_min_parts
	shaper.target_min_parts = 100
	for join in shaper.cloud_target_every:
		await _launched_join(mass)
	shaper.target_min_parts = min_parts
	await _wait_for_shape_target(mass)
	check(shaper.get_target(mass) != null, "shape targets alone: a shape target")
	check(shaper.get_cloud_target(mass) == null and mass.cloud_target_count == 0, "and no cloud target, nothing counted toward one")
	shaper.cloud_targets_on = true
	mass.cloud_target_count = shaper.cloud_target_every
	check(await _wait_for_cloud_target(mass) != null, "set-up: both on, both targets")
	check(shaper.get_target(mass) != null, "(the shape one stays)")
	shaper.cloud_targets_on = false
	await wait_physics(2)
	check(shaper.get_cloud_target(mass) == null and shaper.get_target(mass) != null, "switching cloud targets off takes only the cloud target")
	shaper.cloud_targets_on = true
	mass.cloud_target_count = shaper.cloud_target_every
	await _wait_for_cloud_target(mass)
	shaper.shape_targets_on = false
	await wait_physics(2)
	check(shaper.get_target(mass) == null and shaper.get_cloud_target(mass) != null, "switching shape targets off takes only the shape target")
	shaper.enabled = false
	await wait_physics(2)
	check(shaper.get_target(mass) == null and shaper.get_cloud_target(mass) == null, "switched off in the world, neither")
	check(manager.clouds_by_size, "and clouds form by size again")


func test_with_both_the_rings_keep_apart_and_count_separately() -> void:
	shaper.shape_targets_on = true
	var mass := await _make_sculpture(AREA)
	for join in shaper.target_min_parts - mass.get_part_count():
		await _add_to(mass)
	var shape_target := await _wait_for_shape_target(mass)
	if not check(shape_target != null, "set-up: a shape target"):
		return
	mass.cloud_target_count = shaper.cloud_target_every - 1
	var body := _launched(spawn_object(MODELS[5], shape_target.global_position))
	shape_target.area.body_entered.emit(body)
	await wait_physics(2)
	check_equal(mass.shape_hits, 1, "set-up: a launch through the shape ring hits it")
	var cloud_target := await _wait_for_cloud_target(mass)
	if not check(cloud_target != null, "and counts toward the cloud target, bringing it"):
		return
	shape_target = await _wait_for_shape_target(mass)
	if not check(shape_target != null, "set-up: the next shape target"):
		return
	await wait_physics(2)
	var toward := (get_viewport().get_camera_3d().global_position - cloud_target.global_position).normalized()
	var apart := cloud_target.global_position - shape_target.global_position
	apart -= toward * apart.dot(toward)
	check(apart.length() >= shaper.cloud_target_gap - 0.3, "the two rings keep apart as the players see them (%.2f m)" % apart.length())
	body = _launched(spawn_object(MODELS[4], shape_target.global_position))
	shape_target.area.body_entered.emit(body)
	await wait_physics(2)
	check(mass.shape_hits == 2 and mass.cloud_target_misses == 0, "a launch through the shape ring isn't a cloud-target miss")
	await _wait_for_shape_target(mass)
	await _launched_join(mass)
	check(mass.target_misses == 1 and mass.cloud_target_misses == 1, "a launch through neither is a miss for each, counted separately")


func test_a_cloud_target_hit_during_a_glide_waits_for_it() -> void:
	shaper.shape_targets_on = true
	shaper.step_time = 0.3
	var mass := await _make_sculpture(AREA)
	for join in shaper.target_min_parts - mass.get_part_count():
		await _add_to(mass)
	if not check(await _wait_for_shape_target(mass) != null, "set-up: a shape target"):
		return
	mass.cloud_target_count = shaper.cloud_target_every
	if not check(await _wait_for_cloud_target(mass) != null, "set-up: a cloud target"):
		return
	shaper.hit_target(mass)
	check(shaper.is_gliding(mass), "set-up: a shape step glides")
	shaper.hit_cloud_target(mass)
	check(not mass.is_cloud, "no cloud while the objects glide")
	check(await wait_until(func() -> bool: return mass.is_cloud, shaper.step_time + 1.0), "the cloud forms once the glide ends")


func test_f10_hits_a_cloud_target() -> void:
	var mass := await _make_sculpture_with_cloud_target()
	if not check(shaper.get_cloud_target(mass) != null, "set-up: a cloud target"):
		return
	check(shaper.hit_nearest_target(get_ship(world).global_position) == mass, "the cheat finds the nearest target, a cloud target too")
	check(mass.is_cloud, "and the sculpture becomes a cloud")


func test_merging_keeps_the_kept_sculptures_count() -> void:
	var big := await _make_sculpture(AREA)
	await _add_to(big)
	big.cloud_target_count = 3
	var small := await _make_sculpture(AREA + Vector3(0.0, 0.0, -60.0))
	small.cloud_target_count = 4
	big.body_shape_entered.emit(small.get_rid(), small, _shape_index(small, small.pieces[0]), _shape_index(big, big.pieces[0]))
	await wait_physics(2)
	if not check(not is_instance_valid(small), "set-up: the smaller sculpture merged into the bigger"):
		return
	check_equal(big.cloud_target_count, 3, "the kept sculpture keeps its own count; the other's is lost")


func test_the_round_counts_it_and_drops_the_next_size() -> void:
	Difficulty.set_cloud_targets(true)
	world.queue_free()
	await wait_frames(2)
	await _load(true)
	var keeper := world.find_child("RoundKeeper", true, false) as RoundKeeperScript
	check(shaper.cloud_targets_on and not manager.clouds_by_size, "the world takes the main menu's Cloud targets choice")
	check(not shaper.shape_targets_on, "and its Sculpture targets choice (off)")
	check(not keeper.shows_cloud_size() and not keeper.get_round_text().contains("next"), "the round's text has no next cloud size (%s)" % keeper.get_round_text())
	var interior := get_ship(world).get_node(^"Cockpit/Interior/ShipInterior") as ShipInteriorScript
	await wait_frames(2)
	check_equal(interior.round_label.text, "clouds 0", "nor does the cockpit's round gauge")
	var mass := await _make_sculpture_with_cloud_target()
	shaper.hit_cloud_target(mass)
	await wait_frames(2)
	check(mass.is_cloud, "set-up: a cloud from a cloud target")
	check_equal(keeper.clouds_made, 1, "it counts for the round")
	check_equal(keeper.get_intensity_text(), "1.00 (Easy)", "and steps the Zurds up, as in Progression")


# ==============================================================================
# HELPERS
# ==============================================================================

## Loads the world with cloud targets on (from the main menu's choice when [param with_round], else set
## here) and shape targets off.
func _load(with_round: bool) -> void:
	world = await load_world(false, false, with_round)
	manager = get_mass_manager(world)
	# Sculptures keep their objects, and launches stick at once.
	manager.detach_interval = 0.0
	manager.launch_no_stick_time = 0.0
	shaper = world.find_child("SculptureShaper", true, false) as SculptureShaper
	if not with_round:
		shaper.cloud_targets_on = true
		shaper.shape_targets_on = false
	shaper.target_respawn_delay = 0.2
	get_ship(world).global_position = SHIP_AT
	await wait_physics(2)


## A sculpture of two objects nobody launched, at [param at].
func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(MODELS[0], at)
	var second := spawn_beside(MODELS[1], first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	return fused[-1][0]


## A sculpture that has just got its cloud target.
func _make_sculpture_with_cloud_target() -> SculptureMass:
	var mass := await _make_sculpture(AREA)
	for join in shaper.cloud_target_every:
		await _launched_join(mass)
	await _wait_for_cloud_target(mass)
	return mass


## Fuses an object nobody launched on top of [param mass].
func _add_to(mass: SculptureMass) -> void:
	var body := spawn_beside(_model(), mass, Vector3.UP)
	_hit(body, mass)
	await wait_physics(2)


## A fresh launch fusing on top of [param mass] without going through a ring.
func _launched_join(mass: SculptureMass) -> void:
	var body := _launched(spawn_beside(_model(), mass, Vector3.UP))
	_hit(body, mass)
	await wait_physics(2)


## Marks [param body] as launched from the ship just now, as the launcher does.
func _launched(body: RigidBody3D) -> RigidBody3D:
	body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	EventBus.object_launched.emit(body)
	return body


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in manager.hits_to_fuse:
		body.body_entered.emit(other)


## The next of [constant MODELS] in turn, so joins fuse side by side.
func _model() -> String:
	_next_model += 1
	return MODELS[(_next_model + 2) % MODELS.size()]


func _shape_index(mass: SculptureMass, piece: MassPiece) -> int:
	for i in PhysicsServer3D.body_get_shape_count(mass.get_rid()):
		if mass.get_piece_for_shape_index(i) == piece:
			return i
	return -1


func _wait_for_cloud_target(mass: SculptureMass) -> SculptureTarget:
	await wait_until(func() -> bool: return shaper.get_cloud_target(mass) != null, 1.0)
	return shaper.get_cloud_target(mass)


func _wait_for_shape_target(mass: SculptureMass) -> SculptureTarget:
	await wait_until(func() -> bool: return shaper.get_target(mass) != null, shaper.target_respawn_delay + 1.0)
	return shaper.get_target(mass)
