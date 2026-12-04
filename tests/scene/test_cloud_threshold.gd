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
	manager.form_cloud_near(waiting.global_position, AREA)
	await wait_physics(2)
	check_equal(manager.get_cloud_threshold(), 9, "a cheat cloud raises it too, with no cap in sight")


func test_a_step_of_zero_keeps_the_threshold_fixed() -> void:
	manager.cloud_threshold_count = 3
	manager.cloud_threshold_step = 0
	var mass := await _make_mass(FAR)
	await _add_third(mass)
	check(mass.is_cloud, "set-up: a cloud formed")
	check_equal(manager.get_cloud_threshold(), 3, "the threshold doesn't move")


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
