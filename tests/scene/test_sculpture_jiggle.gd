extends "res://tests/test_case.gd"

## Nearing a cloud shows as a jiggle (plan 2026-12-08-jiggle-colour-card): past the jiggle's start,
## some of a sculpture's objects swell and shrink, their meshes only, never their collision shapes, and
## every mesh is back at rest the moment it becomes a cloud. A grown loose object jiggles too.
## Contacts are emitted as in test_cloud_threshold.gd.

const AREA := Vector3(0.0, 100.0, 300.0)
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
const CLEAR_GAP := 6.0

var world: Node3D
var manager: MassManager
var jiggle: SculptureJiggle
## Every object_fused emission: [mass, piece].
var fused: Array


func before_each() -> void:
	CloudLog.clear()
	world = await load_world(false)
	manager = get_mass_manager(world)
	jiggle = world.find_child("SculptureJiggle", true, false) as SculptureJiggle
	fused = watch(EventBus.object_fused)
	# Two objects of three are past this start; two of five aren't.
	jiggle.jiggle_start = 0.5


func after_each() -> void:
	CloudLog.clear()


func test_a_sculpture_short_of_the_start_stays_still() -> void:
	manager.cloud_threshold_count = 5
	var mass := await _make_mass(AREA)
	await wait_frames(20)
	check(mass.cloud_progress < jiggle.jiggle_start, "set-up: the sculpture is short of the start")
	for piece in mass.pieces:
		check(not jiggle.is_jiggling(piece), "none of its objects jiggle")
		for mesh in piece.get_meshes():
			check(not mesh.has_meta(SculptureJiggle.REST_META), "or are moved by the jiggle")


func test_past_the_start_its_objects_jiggle_but_not_their_shapes() -> void:
	manager.cloud_threshold_count = 3
	var mass := await _make_mass(AREA)
	if not check(not mass.is_cloud and mass.cloud_progress >= jiggle.jiggle_start, "set-up: past the start, not a cloud"):
		return
	var shapes := _shape_transforms(mass)
	var moved := false
	for frame in 30:
		await wait_frames(1)
		for piece in mass.pieces:
			for mesh in piece.get_meshes():
				if mesh.has_meta(SculptureJiggle.REST_META) and not mesh.transform.is_equal_approx(mesh.get_meta(SculptureJiggle.REST_META)):
					moved = true
	check(moved, "its objects' meshes swell and shrink")
	var jiggling := 0
	for piece in mass.pieces:
		if jiggle.is_jiggling(piece):
			jiggling += 1
	check(jiggling >= 1, "at least one object jiggles")
	check(_shape_transforms(mass) == shapes, "its collision shapes never move")


func test_its_meshes_are_at_rest_when_it_becomes_a_cloud() -> void:
	manager.cloud_threshold_count = 3
	var mass := await _make_mass(AREA)
	# Past the fuse punch, so each mesh's rest is settled.
	await wait_frames(40)
	var rests := {}
	for piece in mass.pieces:
		for mesh in piece.get_meshes():
			rests[mesh] = mesh.get_meta(SculptureJiggle.REST_META, mesh.transform)
	var at_rest := []
	# Checked as the cloud forms, before anything else moves them (the puff scales the pieces, not
	# their meshes).
	listen(EventBus.cloud_formed, func(cloud: SculptureMass) -> void:
		if cloud != mass:
			return
		var still := true
		for mesh: MeshInstance3D in rests:
			if not mesh.transform.is_equal_approx(rests[mesh]) or mesh.has_meta(SculptureJiggle.REST_META):
				still = false
		at_rest.append(still))
	await _add_third(mass)
	if not check(mass.is_cloud, "set-up: a cloud formed"):
		return
	check(at_rest == [true], "every mesh is back at rest as it becomes a cloud")
	await wait_frames(10)
	for piece in mass.pieces:
		check(not jiggle.is_jiggling(piece), "and a cloud doesn't jiggle")


func test_a_grown_loose_object_jiggles() -> void:
	manager.cloud_threshold_count = 3
	var body := spawn_object(SLAB, AREA)
	ObjectParts.of(body).absorb(ObjectParts.new(1.0), manager.combine_size_mode)
	await wait_frames(5)
	check(jiggle.is_jiggling(body), "an object grown past the start jiggles on its own")
	var single := spawn_object(OTHER, AREA + Vector3(20.0, 0.0, 0.0))
	await wait_frames(5)
	check(not jiggle.is_jiggling(single), "a single object doesn't")


func _shape_transforms(mass: SculptureMass) -> Array:
	var transforms := []
	for child in mass.get_children():
		if child is CollisionShape3D:
			transforms.append((child as CollisionShape3D).transform)
	return transforms


## A mass of two different objects at [param at], apart enough not to touch.
func _make_mass(at: Vector3) -> SculptureMass:
	var a := spawn_object(SLAB, at)
	var b := spawn_beside(OTHER, a, Vector3.DOWN, CLEAR_GAP)
	for i in manager.hits_to_fuse:
		a.body_entered.emit(b)
	await wait_physics(2)
	return fused[-1][0] as SculptureMass


## Fuses a third, different object into [param mass].
func _add_third(mass: SculptureMass) -> void:
	var third := spawn_beside(THIRD, mass, Vector3.UP, CLEAR_GAP)
	for i in manager.hits_to_fuse:
		third.body_entered.emit(mass)
	await wait_physics(2)
