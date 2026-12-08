extends "res://tests/test_case.gd"

## Targets on sculptures and the shapes they build (plan 2026-12-03-sculpture-shape-targets): a
## target appears once a sculpture holds enough objects, a fresh launch into it joins the sculpture,
## and each hit moves every object part of the way to its place in a random shape; the targets keep
## coming. The target sits in front of the sculpture toward the camera. Hits are made by
## emitting the target area's body_entered, as the physics engine does;
## one test flies an object through the ring for real. The world has no terrain.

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
## How close a glided object must come to where it should be, in metres.
const NEAR := 0.01

var world: Node3D
var manager: MassManager
var shaper: SculptureShaper


func before_each() -> void:
	world = await load_world(false)
	manager = get_mass_manager(world)
	# Sculptures keep their objects for the length of a test.
	manager.detach_interval = 0.0
	shaper = world.find_child("SculptureShaper", true, false) as SculptureShaper
	# Both kinds of target start off (the main menu's checkboxes); these tests are about shape targets.
	shaper.shape_targets_on = true
	shaper.cloud_targets_on = false
	shaper.target_respawn_delay = 0.2
	shaper.step_time = 0.3
	get_ship(world).global_position = SHIP_AT
	await wait_physics(2)


func test_a_target_appears_once_a_sculpture_holds_enough_objects() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts - 1)
	await wait_physics(3)
	check(shaper.get_target(mass) == null, "no target on a sculpture of %d objects" % mass.get_part_count())
	await _add_to(mass, MODELS[(shaper.target_min_parts - 1) % MODELS.size()])
	var target := await _wait_for_target(mass)
	if not check(target != null, "a target appears once it holds %d" % shaper.target_min_parts):
		return
	check(target.get_parent() == mass, "a child of the sculpture, so it goes with it")
	check_equal(mass.get_children().filter(func(node: Node) -> bool: return node is SculptureTarget).size(), 1, "one target per sculpture")
	_check_in_front(mass, target, "")
	check_near(target.radius, shaper.get_radius(mass), 0.01, "placed by the sculpture's radius")
	mass.angular_velocity = Vector3(0.0, 1.5, 0.7)
	mass.linear_velocity = Vector3(4.0, 0.0, 0.0)
	await wait_seconds(0.5)
	_check_in_front(mass, target, "with the sculpture spinning and drifting: ")
	# Spinning doesn't move it: it keeps the same distance from the sculpture's centre, frame to frame.
	var distances := PackedFloat32Array()
	for frame in 60:
		await wait_physics(1)
		distances.append((target.global_position - mass.global_transform * mass.center_of_mass).length())
	var steadiest := Array(distances).min() as float
	var widest := Array(distances).max() as float
	check(widest - steadiest < 0.2, "while it spins the ring stays put on it, not jittering (its distance from the centre varied %.3f m)" % (widest - steadiest))
	mass.angular_velocity = Vector3.ZERO
	await _add_to(mass, MODELS[5])
	await wait_seconds(shaper.target_ease_time * 2.0)
	check_near(target.radius, shaper.get_radius(mass), 0.05, "and settles at the grown sculpture's radius")
	_check_in_front(mass, target, "with the sculpture grown: ")


func test_combined_objects_count_every_part() -> void:
	shaper.target_min_parts = maxi(shaper.target_min_parts, 3)
	# Two objects well apart, and gentle growth, so the growing one never knocks the other off.
	manager.combine_size_mode = ObjectParts.SizeMode.ADD_VOLUMES
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(MODELS[0], AREA)
	_hit(first, spawn_beside(MODELS[1], first, Vector3.DOWN, 6.0))
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	var piece: MassPiece = mass.pieces[0]
	for i in shaper.target_min_parts - 3:
		await _combine_into(piece)
	await wait_physics(3)
	check(mass.get_part_count() == shaper.target_min_parts - 1 and shaper.get_target(mass) == null, "set-up: no target one part short")
	await _combine_into(piece)
	check(mass.get_part_count() == shaper.target_min_parts and mass.pieces.size() == 2, "set-up: combining brought its two objects to the minimum")
	check(await _wait_for_target(mass) != null, "a combined object counts every part toward the target")


func test_the_ring_rocks_while_it_faces_the_camera() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	var target := await _wait_for_target(mass)
	if not check(target != null, "set-up: a target"):
		return
	var limit := deg_to_rad(shaper.target_sway_degrees) * (1.0 + SculptureTarget.PITCH_SHARE)
	var most := 0.0
	var moved := false
	var start := target.ring.position
	for frame in int(shaper.target_sway_period * 60.0):
		await wait_physics(1)
		most = maxf(most, target.get_sway())
		moved = moved or not target.ring.position.is_equal_approx(start)
	check(most > deg_to_rad(shaper.target_sway_degrees) * 0.5 and most <= limit + 0.01, "over one period the ring tilts off facing the camera, but only by the sway (most %.3f rad)" % most)
	check(moved, "and bobs")
	_check_in_front(mass, target, "rocking: ")


func test_a_fresh_launch_into_the_target_joins_and_counts() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	var target := await _wait_for_target(mass)
	if not check(target != null, "set-up: a target"):
		return
	var hits := watch(EventBus.sculpture_target_hit)
	var parts := mass.get_part_count()
	var pieces := mass.pieces.size()
	# Still: a launched object that bounced and slowed down counts too.
	var body := _launched_object_at(target)
	target.area.body_entered.emit(body)
	await wait_physics(2)
	check(not is_instance_valid(body), "the object left its loose body")
	check(mass.get_part_count() == parts + 1 and mass.pieces.size() == pieces + 1, "and fused into that sculpture at once, touching no match")
	check(hits.size() == 1 and hits[0][0] == mass and hits[0][1] == 1, "sculpture_target_hit names the sculpture and its first hit")
	check(mass.shape != null and shaper.shapes.has(mass.shape), "the first hit picks one of the shapes")
	check(shaper.get_target(mass) == null and (not is_instance_valid(target) or target.is_popping()), "the hit target pops")
	check(await _wait_for_target(mass) != null, "a new target comes after the pause")


func test_only_fresh_launches_count() -> void:
	shaper.target_hit_window = 0.5
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	var target := await _wait_for_target(mass)
	if not check(target != null, "set-up: a target"):
		return
	var broken_off := spawn_object(MODELS[5], target.global_position)
	broken_off.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	var not_launched := spawn_object(MODELS[4], target.global_position + Vector3(0.0, 30.0, 0.0))
	var stale := _launched_object_at(target, Vector3(0.0, -30.0, 0.0))
	await wait_seconds(shaper.target_hit_window + 0.5)
	for body in [broken_off, not_launched, stale]:
		target.area.body_entered.emit(body)
	await wait_physics(2)
	check_equal(mass.shape_hits, 0, "objects knocked off a sculpture, never launched, or launched longer ago than the window don't count")
	check(is_instance_valid(broken_off) and is_instance_valid(not_launched) and is_instance_valid(stale), "they stay loose")
	check(shaper.get_target(mass) == target, "and the target stays")


func test_a_launched_object_flying_through_the_ring_counts() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	var target := await _wait_for_target(mass)
	if not check(target != null, "set-up: a target"):
		return
	var outward := (get_viewport().get_camera_3d().global_position - target.global_position).normalized()
	var body := _launched_object_at(target, outward * 25.0)
	body.linear_velocity = -outward * 30.0
	check(await wait_until(func() -> bool: return mass.shape_hits == 1, 3.0), "an object flying into the ring is a hit, as the physics engine reports it")


func test_each_hit_moves_every_object_part_of_the_way() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts + 1)
	# Picked here so this test knows the places before the first hit.
	mass.shape = shaper.shapes[0]
	mass.shape_origin = mass.center_of_mass
	mass.angular_velocity = Vector3(0.0, 0.4, 0.0)
	var start_basis := mass.global_basis
	var hits := 6
	for hit in hits:
		if not check(await _wait_for_target(mass) != null, "a target for hit %d: they keep coming" % (hit + 1)):
			return
		var before := _layout_transforms(mass)
		var layout := shaper.make_layout(mass)
		shaper.hit_target(mass)
		await wait_physics(1)
		var after_one_frame := _layout_transforms(mass)
		var glided := true
		for index in before.size():
			var full_step := before[index].origin.distance_to(before[index].origin.lerp(layout.places[index].origin, shaper.step_share))
			if full_step > 0.05 and before[index].origin.distance_to(after_one_frame[index].origin) > full_step * 0.5:
				glided = false
		check(glided, "hit %d: the objects glide, they don't jump" % (hit + 1))
		await wait_until(func() -> bool: return not shaper.is_gliding(mass), shaper.step_time + 1.0)
		var after := _layout_transforms(mass)
		var off: Array[int] = []
		for index in before.size():
			var place := layout.places[index]
			var expected_origin := before[index].origin.lerp(place.origin, shaper.step_share)
			var expected_basis := before[index].basis.slerp(place.basis, shaper.step_share)
			if after[index].origin.distance_to(expected_origin) > NEAR or not after[index].basis.is_equal_approx(expected_basis):
				off.append(index)
		check(off.is_empty(), "hit %d: every object moved and turned step_share of the remaining way to its place (off: %s)" % [hit + 1, off])
	check(not mass.global_basis.is_equal_approx(start_basis) and not mass.lock_rotation, "the sculpture spun freely meanwhile")
	check_equal(mass.shape_hits, hits, "every hit counts")
	check(await _wait_for_target(mass) != null, "and the targets keep coming")


func test_each_object_keeps_its_tilt() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	await _wait_for_target(mass)
	shaper.hit_target(mass)
	var tilts: Array[Vector2] = []
	var lowest := deg_to_rad(shaper.shape_tilt) * SculptureShaper.MIN_TILT_SHARE
	var in_range := true
	for piece in mass.pieces:
		tilts.append(piece.shape_tilt)
		in_range = in_range and piece.shape_tilt.x >= lowest - 0.0001 and piece.shape_tilt.x <= deg_to_rad(shaper.shape_tilt) + 0.0001
	check(in_range, "each object leans off its stroke by some of shape_tilt, never none")
	await _wait_for_target(mass)
	shaper.hit_target(mass)
	var kept := true
	for index in mass.pieces.size():
		kept = kept and mass.pieces[index].shape_tilt == tilts[index]
	check(kept, "and keeps that tilt from one hit to the next")


func test_gliding_never_combines_matching_objects() -> void:
	# The sixth object is the same model as the first, fused at the other end of the column.
	var mass := await _make_sculpture(AREA, maxi(shaper.target_min_parts, MODELS.size() + 1))
	var matching := mass.pieces.filter(func(piece: MassPiece) -> bool: return piece.source_scene_path == MODELS[0])
	if not check(matching.size() == 2, "set-up: two separate objects of one model"):
		return
	var sizes: Array[float] = []
	for piece in mass.pieces:
		sizes.append(piece.parts.get_size())
	var combined := watch(EventBus.objects_combined)
	for hit in 5:
		await _wait_for_target(mass)
		shaper.hit_target(mass)
		await wait_until(func() -> bool: return not shaper.is_gliding(mass), shaper.step_time + 1.0)
	check(combined.is_empty(), "objects gliding past each other never combine")
	var same := mass.pieces.size() == sizes.size()
	for index in mass.pieces.size():
		same = same and is_equal_approx(mass.pieces[index].parts.get_size(), sizes[index])
	check(same, "every object stays at its own size")


func test_a_target_hit_combines_with_a_touching_match_and_bumps_nothing_off() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	var target := await _wait_for_target(mass)
	if not check(target != null, "set-up: a target"):
		return
	# The top object, just above the one below it: grown, it pushes into that neighbour.
	var top: MassPiece = mass.pieces[-1]
	var body := spawn_beside_box(top.source_scene_path, _piece_box(top), Vector3.RIGHT, 0.05)
	body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	EventBus.object_launched.emit(body)
	# The contact physics reports as it touches the top object.
	body.body_shape_entered.emit(mass.get_rid(), mass, _shape_index(mass, top), 0)
	var pieces := mass.pieces.size()
	var broken := watch(EventBus.objects_broken_off)
	target.area.body_entered.emit(body)
	await wait_physics(2)
	check(is_instance_valid(top) and top.parts.count() == 2 and mass.pieces.size() == pieces, "touching a match, the object that hit the target combines with it, and nothing breaks off")
	check_equal(mass.shape_hits, 1, "and counts the hit")
	await wait_until(func() -> bool: return not shaper.is_gliding(mass), shaper.step_time + 1.0)
	check(broken.is_empty() and mass.pieces.size() == pieces, "growing in a sculpture with a shape bumps nothing off: the others move aside")


func test_between_hits_nothing_moves_and_a_missed_ring_fuses_where_it_lands() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	for hit in 5:
		if not check(await _wait_for_target(mass) != null, "set-up: a target for hit %d" % (hit + 1)):
			return
		shaper.hit_target(mass)
	await wait_until(func() -> bool: return not shaper.is_gliding(mass), shaper.step_time + 1.0)
	# An object fusing on without hitting the ring, as a launch that misses does.
	await _add_to(mass, MODELS[5])
	var newcomer: MassPiece = mass.pieces[-1]
	var fused_at := newcomer.get_layout_transform()
	await wait_seconds(shaper.step_time + 0.3)
	check(newcomer.get_layout_transform().origin.distance_to(fused_at.origin) < NEAR and not shaper.is_gliding(mass), "between hits, even after many, an object fusing on stays where it fused")
	var target := await _wait_for_target(mass)
	if not check(target != null, "the sculpture still has a target"):
		return
	var place := shaper.make_layout(mass).places[mass.pieces.find(newcomer)]
	shaper.hit_target(mass)
	await wait_until(func() -> bool: return not shaper.is_gliding(mass), shaper.step_time + 1.0)
	var expected := fused_at.origin.lerp(place.origin, shaper.step_share)
	check(newcomer.get_layout_transform().origin.distance_to(expected) < NEAR, "the next hit moves it step_share of the way in, with the rest")


func test_each_ring_sits_at_its_own_spot_over_the_sculpture() -> void:
	shaper.target_respawn_delay = 0.0
	var mass := await _make_sculpture(AREA, shaper.target_min_parts + 1)
	var spots: Array[Vector2] = []
	for ring in 6:
		await wait_until(func() -> bool: return not shaper.is_gliding(mass), shaper.step_time + 1.0)
		var target := await _wait_for_target(mass)
		if not check(target != null, "set-up: target %d" % (ring + 1)):
			return
		await wait_physics(2)
		_check_in_front(mass, target, "ring %d: " % (ring + 1))
		spots.append(target.spot)
		shaper.hit_target(mass)
	var away := spots.filter(func(spot: Vector2) -> bool: return spot.length() > 0.1)
	check(not away.is_empty() and spots.all(func(spot: Vector2) -> bool: return spot.length() <= 1.0), "each ring picks its own spot in the disc, not all in the middle (%s)" % [spots])


func test_falling_below_the_minimum_removes_the_target_and_keeps_the_hits() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	await _wait_for_target(mass)
	shaper.hit_target(mass)
	if not check(await _wait_for_target(mass) != null, "set-up: the next target"):
		return
	var eater := Node3D.new()
	add_child(eater)
	EventBus.eat_requested.emit(eater, mass.pieces[0])
	await wait_physics(3)
	check(mass.get_part_count() < shaper.target_min_parts and shaper.get_target(mass) == null, "below the minimum the target goes")
	check(mass.shape_hits == 1 and mass.shape != null, "and the sculpture keeps its shape and hits")


func test_merging_keeps_the_bigger_sculptures_shape() -> void:
	var big := await _make_sculpture(AREA, shaper.target_min_parts + 1)
	await _wait_for_target(big)
	shaper.hit_target(big)
	var shape := big.shape
	var small := await _make_sculpture(AREA + Vector3(0.0, 0.0, -60.0), 2)
	big.body_shape_entered.emit(small.get_rid(), small, _shape_index(small, small.pieces[0]), _shape_index(big, big.pieces[0]))
	await wait_physics(2)
	if not check(not is_instance_valid(small), "set-up: the smaller sculpture merged in"):
		return
	check(big.shape == shape and big.shape_hits == 1, "the bigger one keeps its shape and hits")


func test_a_cloud_loses_its_target_and_stops_gliding() -> void:
	# A glide longer than the pause before the next target.
	shaper.step_time = shaper.target_respawn_delay + 1.0
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	await _wait_for_target(mass)
	shaper.hit_target(mass)
	var target := await _wait_for_target(mass)
	check(shaper.is_gliding(mass), "set-up: gliding")
	mass.force_cloud()
	await wait_physics(2)
	check(shaper.get_target(mass) == null and not is_instance_valid(target), "a sculpture turning into a cloud loses its target")
	check(not shaper.is_gliding(mass), "and its objects stop gliding")


func test_a_hit_that_makes_a_cloud_lets_the_step_finish_first() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	var target := await _wait_for_target(mass)
	if not check(target != null, "set-up: a target"):
		return
	manager.cloud_threshold_count = mass.get_part_count() + 1
	var body := _launched_object_at(target)
	target.area.body_entered.emit(body)
	await wait_physics(2)
	check(mass.get_part_count() >= manager.cloud_threshold_count and shaper.is_gliding(mass), "set-up: the object that hit the ring joined, reaching the cloud count, and the step glides")
	check(not mass.is_cloud, "no cloud while the objects glide")
	var frames := 2
	var limit := int((shaper.step_time + 1.0) * 60.0)
	while is_instance_valid(mass) and not mass.is_cloud and frames < limit:
		await wait_physics(1)
		frames += 1
	if not check(is_instance_valid(mass) and mass.is_cloud, "the cloud forms once the glide ends"):
		return
	check(frames >= int(shaper.step_time * 60.0) - 2, "and not before: after %d frames, the glide takes %d" % [frames, int(shaper.step_time * 60.0)])
	check(not mass.cloud_held, "and lets go of the hold")


func test_only_fresh_launches_joining_without_the_ring_are_misses() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	if not check(await _wait_for_target(mass) != null, "set-up: a target"):
		return
	await _add_to(mass, MODELS[5])
	check_equal(mass.target_misses, 0, "an object that wasn't launched joining isn't a miss")
	await _miss(mass)
	check_equal(mass.target_misses, 1, "a fresh launch joining without going through the ring is")
	check(shaper.get_target(mass) != null, "one miss leaves the target")
	await _wait_for_target(mass)
	shaper.hit_target(mass)
	check_equal(mass.target_misses, 0, "a target hit resets the streak")


func test_miss_streaks_hide_the_target_then_end_it() -> void:
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	# With a shape, misses that combine and grow knock nothing off, so the sculpture keeps its parts.
	mass.shape = shaper.shapes[0]
	mass.shape_origin = mass.center_of_mass
	for miss in 2:
		if not check(await _wait_for_target(mass) != null, "set-up: a target for miss %d" % (miss + 1)):
			return
		await _miss(mass)
	check(shaper.get_target(mass) == null and mass.target_hidden_joins == 1, "2 misses in a row hide the target for 1 join")
	await _add_to(mass, MODELS[4])
	check_equal(mass.target_misses, 2, "a join while it's hidden isn't a miss")
	check(await _wait_for_target(mass) != null, "after that join it comes back")
	for miss in 3:
		if not check(await _wait_for_target(mass) != null, "set-up: a target for miss %d" % (miss + 3)):
			return
		await _miss(mass)
	check(shaper.get_target(mass) == null and mass.target_hidden_joins == 3, "the 5th miss in a row hides it for 3 joins")
	for join in 2:
		await _add_to(mass, MODELS[join % MODELS.size()])
	await wait_seconds(shaper.target_respawn_delay + 0.3)
	check(shaper.get_target(mass) == null, "still hidden after 2 of them")
	await _add_to(mass, MODELS[3])
	check(await _wait_for_target(mass) != null, "back after the 3rd")
	mass.target_misses = 10
	await _miss(mass)
	check(mass.targets_ended and shaper.get_target(mass) == null, "the 11th miss in a row ends its targets")
	await _add_to(mass, MODELS[2])
	await wait_seconds(shaper.target_respawn_delay + 0.3)
	check(shaper.get_target(mass) == null, "for good")


func test_switched_off_there_are_no_targets() -> void:
	shaper.enabled = false
	var mass := await _make_sculpture(AREA, shaper.target_min_parts)
	await wait_physics(5)
	check(shaper.get_target(mass) == null, "switched off in the world, no target appears")
	shaper.enabled = true
	if not check(await _wait_for_target(mass) != null, "set-up: switched on, a target appears"):
		return
	shaper.shape_targets_on = false
	await wait_physics(2)
	check(shaper.get_target(mass) == null, "switched off on the main menu, the target goes")


# ==============================================================================
# HELPERS
# ==============================================================================

## A sculpture of [param count] different objects in a column at [param at].
func _make_sculpture(at: Vector3, count: int) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(MODELS[0], at)
	var second := spawn_beside(MODELS[1], first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	for index in range(2, count):
		await _add_to(mass, MODELS[index % MODELS.size()])
	return mass


## Fuses an object of [param path] on top of [param mass].
func _add_to(mass: SculptureMass, path: String) -> void:
	var body := spawn_beside(path, mass, Vector3.UP)
	_hit(body, mass)
	await wait_physics(2)


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in manager.hits_to_fuse:
		body.body_entered.emit(other)


## Fires a loose copy of [param piece]'s object into it, so it combines.
func _combine_into(piece: MassPiece) -> void:
	var mass := piece.mass
	var loose := spawn_object(piece.source_scene_path, mass.global_position + Vector3(0.0, 0.0, 30.0))
	loose.body_shape_entered.emit(mass.get_rid(), mass, _shape_index(mass, piece), 0)
	_hit(loose, mass)
	await wait_physics(2)


## A fresh launch fusing on top of [param mass] without going through its ring: a miss.
func _miss(mass: SculptureMass) -> void:
	# A real launch can't stick for its first half second; here it fuses at once.
	manager.launch_no_stick_time = 0.0
	var body := spawn_beside(MODELS[0], mass, Vector3.UP)
	body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	EventBus.object_launched.emit(body)
	_hit(body, mass)
	await wait_physics(2)


## An object launched from the ship (as the launcher marks it) at [param target], plus [param offset].
func _launched_object_at(target: SculptureTarget, offset := Vector3.ZERO) -> RigidBody3D:
	var body := spawn_object(MODELS[5], target.global_position + offset)
	body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	EventBus.object_launched.emit(body)
	return body


func _wait_for_target(mass: SculptureMass) -> SculptureTarget:
	await wait_until(func() -> bool: return shaper.get_target(mass) != null, shaper.target_respawn_delay + 1.0)
	return shaper.get_target(mass)


func _layout_transforms(mass: SculptureMass) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for piece in mass.pieces:
		transforms.append(piece.get_layout_transform())
	return transforms


## Checks [param target] sits in front of [param mass] toward the camera, its eased radius plus the
## gap out from the centre, at its spot in the disc over the sculpture as the camera sees it, at
## [member SculptureShaper.target_size], facing the camera.
func _check_in_front(mass: SculptureMass, target: SculptureTarget, when: String) -> void:
	var centre := mass.global_transform * mass.center_of_mass
	var camera := get_viewport().get_camera_3d()
	var toward := (camera.global_position - centre).normalized()
	var out := target.global_position - centre
	# The ring was placed before this frame's physics step moved the sculpture: allow a little.
	var slack := 0.05 + target.radius * 0.02
	check(absf(out.dot(toward) - (target.radius + shaper.target_gap)) < slack, when + "its radius plus the gap in front of the sculpture's centre")
	var right := Vector3.UP.cross(toward).normalized()
	var up := toward.cross(right)
	var seen := Vector2(out.dot(right), out.dot(up))
	check(seen.distance_to(target.spot * target.radius * shaper.target_spread) < slack, when + "at its own spot in the disc over the sculpture, as the camera sees it (right and up)")
	check_near(target.global_basis.get_scale(), Vector3.ONE * shaper.target_size, 0.01, when + "at its own size, the same on every sculpture")
	var facing := (camera.global_position - target.global_position).normalized()
	check(absf(target.global_basis.z.normalized().dot(facing)) > 0.999, when + "facing the camera")


func _shape_index(mass: SculptureMass, piece: MassPiece) -> int:
	for i in PhysicsServer3D.body_get_shape_count(mass.get_rid()):
		if mass.get_piece_for_shape_index(i) == piece:
			return i
	return -1


## The box around [param piece]'s collision shapes, in global space.
func _piece_box(piece: MassPiece) -> AABB:
	var box := AABB()
	for i in piece.shapes.size():
		var shape := piece.shapes[i]
		var shape_box := shape.global_transform * MassPiece.get_shape_bounds(shape.shape)
		box = shape_box if i == 0 else box.merge(shape_box)
	return box
