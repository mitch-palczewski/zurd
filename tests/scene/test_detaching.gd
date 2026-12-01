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


func test_a_shed_launched_object_keeps_its_mark() -> void:
	# So the shed object may fuse again straight away (refuse_delay counts real time).
	manager.refuse_delay = 0.0
	var mass := await _make_sculpture(AREA, 3, true)
	check(mass.has_launched_object, "set-up: a sculpture of objects the players launched")
	var broken := watch(EventBus.objects_broken_off)
	if not check(await wait_until(func() -> bool: return not broken.is_empty(), 4.0), "set-up: it sheds an object"):
		return
	var loose: RigidBody3D = (broken[0][1] as Array)[0]
	check(loose.has_meta(LaunchObjectComponent.LAUNCHED_META), "an object the players launched keeps its mark when it leaves")
	# Well away from its old sculpture, so the new one can't merge back into it.
	loose.global_position = AREA + Vector3(0.0, 0.0, 150.0)
	loose.linear_velocity = Vector3.ZERO
	await wait_physics(2)
	var fused := watch(EventBus.object_fused)
	_hit(loose, spawn_beside(SLAB, loose, Vector3.DOWN))
	await wait_physics(2)
	if not check(not fused.is_empty() and is_instance_valid(fused[-1][0]), "set-up: it fuses into a new sculpture"):
		return
	check((fused[-1][0] as SculptureMass).has_launched_object, "so the sculpture it joins next gets the HUD's marker")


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


## A sculpture of [param parts] objects at [param at]; with [param launched], every object carries the
## players' launch mark.
func _make_sculpture(at: Vector3, parts: int, launched := false) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	if launched:
		first.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
		second.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	_hit(first, second)
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	var models := [THIRD, SLAB, OTHER]
	for i in range(2, parts):
		await _add_to(mass, models[(i - 2) % models.size()], launched)
	return mass


func _add_to(mass: SculptureMass, path: String, launched := false) -> void:
	var body := spawn_beside(path, mass, Vector3.UP)
	if launched:
		body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	_hit(body, mass)
	await wait_physics(2)


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in manager.hits_to_fuse:
		body.body_entered.emit(other)
