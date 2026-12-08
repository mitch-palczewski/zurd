extends "res://tests/test_case.gd"

## The rising cloud threshold (plan 2026-12-04-rising-cloud-threshold, eben/tinker): every cloud
## formed in the world adds the step to the parts the next one needs, with no cap. Sculptures already
## being built follow the new number. Contacts are emitted as in test_sculpture.gd.

const AREA := Vector3(0.0, 100.0, 300.0)
const FAR := Vector3(0.0, 100.0, -300.0)
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
const CLEAR_GAP := 6.0

var world: Node3D
var manager: MassManager
## Every object_fused emission: [mass, piece].
var fused: Array


func before_each() -> void:
	world = await load_world(false)
	manager = get_mass_manager(world)
	fused = watch(EventBus.object_fused)


func test_each_cloud_raises_the_next_threshold_by_the_step() -> void:
	manager.cloud_threshold_count = 3
	manager.cloud_threshold_step = 3
	check_equal(manager.get_cloud_threshold(), 3, "the first cloud needs the base count")
	var waiting := await _make_mass(AREA)
	check_near(waiting.cloud_progress, 2.0 / 3.0, 0.0001, "set-up: a sculpture two parts of three along")
	var first := await _make_mass(FAR)
	await _add_third(first)
	if not check(first.is_cloud, "set-up: another sculpture becomes the first cloud"):
		return
	check_equal(manager.clouds_formed, 1, "the manager counts it")
	check_equal(manager.get_cloud_threshold(), 6, "the next cloud needs the step more")
	await wait_physics(2)
	check_near(waiting.cloud_progress, 2.0 / 6.0, 0.0001, "the waiting sculpture's progress drops at once")
	await _add_third(waiting)
	check(not waiting.is_cloud, "three parts, the old threshold, no longer make a cloud")
	check_near(waiting.cloud_progress, 0.5, 0.0001, "it is half way to the new one")
	waiting.force_cloud()
	await wait_physics(2)
	check_equal(manager.get_cloud_threshold(), 9, "a forced cloud raises it too, with no cap in sight")


func test_a_step_of_zero_keeps_the_threshold_fixed() -> void:
	manager.cloud_threshold_count = 3
	manager.cloud_threshold_step = 0
	var mass := await _make_mass(FAR)
	await _add_third(mass)
	check(mass.is_cloud, "set-up: a cloud formed")
	check_equal(manager.get_cloud_threshold(), 3, "the threshold doesn't move")


func test_an_object_grown_from_one_asset_becomes_a_cloud_by_itself() -> void:
	# Plan 2026-12-07-grown-object-clouds: copies of one asset combine into one loose object, which
	# counts all its parts (Design Doc §4.10) and becomes a cloud at the threshold without a sculpture.
	manager.cloud_threshold_count = 3
	manager.cloud_threshold_step = 0
	var clouds := watch(EventBus.cloud_formed)
	var grown := spawn_object(SLAB, AREA)
	var second := spawn_beside(SLAB, grown, Vector3.DOWN, CLEAR_GAP)
	for i in manager.hits_to_fuse:
		grown.body_entered.emit(second)
	await wait_physics(2)
	var kept := grown if is_instance_valid(grown) and not grown.is_queued_for_deletion() else second
	check(is_instance_valid(kept) and ObjectParts.of(kept).count() == 2, "set-up: two copies combine into one loose object")
	check(clouds.is_empty() and fused.is_empty(), "one part short, it stays loose: no sculpture, no cloud")
	var third := spawn_beside(SLAB, kept, Vector3.UP, CLEAR_GAP)
	for i in manager.hits_to_fuse:
		third.body_entered.emit(kept)
	await wait_physics(2)
	check_equal(clouds.size(), 1, "the third copy makes it a cloud by itself")
	if clouds.is_empty():
		return
	var cloud := clouds[0][0] as SculptureMass
	check(cloud.is_cloud and cloud.pieces.size() == 1, "a cloud of the one grown object")
	check_equal(cloud.get_part_count(), 3, "holding all three copies")
	check_equal(manager.clouds_formed, 1, "and it counts as a cloud")


func test_a_grown_object_drains_of_colour_toward_a_cloud() -> void:
	# Plan 2026-12-08-colour-drain: a loose object grown from copies wears the sculpture look at its
	# parts over the threshold, and follows a rising threshold.
	manager.cloud_threshold_count = 10
	manager.cloud_threshold_step = 5
	var single := spawn_object(OTHER, FAR)
	var grown := spawn_object(SLAB, AREA)
	for i in 2:
		var copy := spawn_beside(SLAB, grown, Vector3.DOWN if i == 0 else Vector3.UP, CLEAR_GAP)
		for hit in manager.hits_to_fuse:
			copy.body_entered.emit(grown)
		await wait_physics(2)
		if not is_instance_valid(grown) or grown.is_queued_for_deletion():
			grown = copy
	if not check_equal(ObjectParts.of(grown).count(), 3, "set-up: three copies grew into one"):
		return
	check_near(manager.get_grown_progress(grown), 0.3, 0.001, "it wears the drain at its parts over the threshold")
	var meshes := grown.find_children("*", "MeshInstance3D", true, false)
	check(not meshes.is_empty() and (meshes[0] as MeshInstance3D).material_override is ShaderMaterial, "on its own meshes")
	check_equal(manager.get_grown_progress(single), -1.0, "a single object keeps its own look")
	var copy := spawn_beside(SLAB, grown, Vector3.LEFT, CLEAR_GAP)
	for hit in manager.hits_to_fuse:
		copy.body_entered.emit(grown)
	await wait_physics(2)
	if not is_instance_valid(grown) or grown.is_queued_for_deletion():
		grown = copy
	check_near(manager.get_grown_progress(grown), 0.4, 0.001, "another copy drains it further")
	var other := await _make_mass(FAR + Vector3(0.0, 0.0, 60.0))
	other.force_cloud()
	await wait_physics(3)
	check_near(manager.get_grown_progress(grown), 4.0 / 15.0, 0.001, "a rising threshold gives it back some colour")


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
