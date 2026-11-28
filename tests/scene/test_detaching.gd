extends "res://tests/test_case.gd"

## Sculptures letting go of objects over time (plan 2026-11-28-detach-grazing-markers-strafe): an
## unchanged sculpture sheds its last-added object every interval, a changing one doesn't, a
## two-object one breaks up, and a cloud keeps everything. Short timings so the tests run quickly.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
const AREA := Vector3(150.0, 100.0, 0.0)

var world: Node3D
var manager: MassManager


func before_each() -> void:
	world = await load_world(false)
	manager = get_mass_manager(world)
	manager.detach_interval = 0.5
	manager.detach_settle_time = 2.0


func test_an_unchanged_sculpture_sheds_its_last_object_each_interval() -> void:
	var mass := await _make_sculpture(AREA, 4)
	var last: MassPiece = mass.pieces[-1]
	var broken := watch(EventBus.objects_broken_off)
	check(await wait_until(func() -> bool: return mass.get_part_count() == 3, 4.0), "once settled it lets go of one object")
	check(not is_instance_valid(last) or last.mass != mass, "the one added last")
	check(not broken.is_empty() and not (broken[0][1] as Array).is_empty(), "which floats off loose")
	check(await wait_until(func() -> bool: return mass.get_part_count() == 2, 1.5), "then another an interval later")


func test_a_changing_sculpture_keeps_its_objects() -> void:
	# Two different objects, then a third different one: it fuses on rather than combining.
	var mass := await _make_sculpture(AREA, 2)
	await wait_seconds(1.5)
	if not check(is_instance_valid(mass) and mass.get_part_count() == 2, "set-up: still whole after 1.5 s"):
		return
	await _add_to(mass, THIRD)
	if not check(is_instance_valid(mass) and mass.get_part_count() == 3, "set-up: the new object joined"):
		return
	await wait_physics(2)
	check(manager.get_unchanged_time(mass) < 0.5, "a new object counts as a change")
	await wait_seconds(1.0)
	check_equal(mass.get_part_count(), 3, "so it doesn't shed anything yet")


func test_a_two_object_sculpture_breaks_up() -> void:
	var mass := await _make_sculpture(AREA, 2)
	var broken := watch(EventBus.objects_broken_off)
	check(await wait_until_freed(mass, 4.0), "the sculpture is gone")
	var loose := 0
	for args in broken:
		loose += (args[1] as Array).size()
	check_equal(loose, 2, "both objects float off loose")


func test_a_cloud_keeps_its_objects() -> void:
	var mass := await _make_sculpture(AREA, 3)
	var cloud := manager.form_cloud_near(mass.global_position, AREA)
	if not check(cloud == mass and mass.is_cloud, "set-up: it became a cloud"):
		return
	var count := mass.get_part_count()
	await wait_seconds(3.5)
	check_equal(mass.get_part_count(), count, "a cloud never sheds objects")


func _make_sculpture(at: Vector3, parts: int) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	var models := [THIRD, SLAB, OTHER]
	for i in range(2, parts):
		await _add_to(mass, models[(i - 2) % models.size()])
	return mass


func _add_to(mass: SculptureMass, path: String) -> void:
	_hit(spawn_beside(path, mass, Vector3.UP), mass)
	await wait_physics(2)


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in manager.hits_to_fuse:
		body.body_entered.emit(other)
