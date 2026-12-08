extends "res://tests/test_case.gd"

## The dev cheats: F9 (plan 2026-11-25-cloud-payoff) turns the sculpture nearest the ship into a cloud,
## or makes one ahead of the ship when there's none, so the whole cloud payoff plays; F10 (plan
## 2026-12-03-sculpture-shape-targets) hits the target of the sculpture nearest the ship. The world has
## no terrain. The ship hovers at 100 m.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
## Different models for a sculpture big enough for a target.
const MODELS: Array[String] = [
	"res://scenes/objects/rigid/GEO_Stock_02_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_03_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_04_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn",
]

var world: Node3D
var ship: PlayerShip
var manager: MassManager
var cheats: DevCheats


func before_each() -> void:
	world = await load_world(false)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	manager = get_mass_manager(world)
	cheats = world.find_child("DevCheats", true, false) as DevCheats
	await wait_physics(2)


func test_the_cheat_is_on_f9() -> void:
	check(InputMap.has_action(&"dev_form_cloud"), "the action exists")
	var on_f9 := InputMap.action_get_events(&"dev_form_cloud").any(func(event: InputEvent) -> bool:
		return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F9)
	check(on_f9, "on F9")
	check(cheats != null and cheats.mass_manager == manager, "the world has the cheats, wired to its manager")


func test_the_nearest_sculpture_becomes_a_cloud() -> void:
	var near := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	var far := await _make_sculpture(Vector3(0.0, 100.0, -400.0))
	var formed := watch(EventBus.cloud_formed)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F9
	key.pressed = true
	Input.parse_input_event(key)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await wait_frames(2)
	check(near.is_cloud, "pressing F9 turns the nearest sculpture into a cloud")
	check_equal(formed.size(), 1, "one cloud forms")
	check(not far.is_cloud, "the other is left alone")


func test_with_no_sculpture_it_makes_a_cloud_ahead() -> void:
	var formed := watch(EventBus.cloud_formed)
	var cloud := cheats.form_cloud()
	check(cloud != null and cloud.is_cloud, "a new cloud forms")
	check_equal(formed.size(), 1, "once")
	var camera := get_viewport().get_camera_3d()
	var ahead := camera.global_position - camera.global_basis.z * cheats.ahead_distance
	check(cloud.global_position.distance_to(ahead) < 20.0, "ahead of the ship")


func test_f10_hits_the_nearest_target() -> void:
	check(InputMap.has_action(&"dev_target_hit"), "the action exists")
	var on_f10 := InputMap.action_get_events(&"dev_target_hit").any(func(event: InputEvent) -> bool:
		return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F10)
	check(on_f10, "on F10")
	var shaper := world.find_child("SculptureShaper", true, false) as SculptureShaper
	check(shaper != null and cheats.sculpture_shaper == shaper, "the cheats are wired to the world's sculpture shaper")
	shaper.shape_targets_on = true
	manager.detach_interval = 0.0
	var near := await _make_big_sculpture(Vector3(0.0, 100.0, -80.0), shaper.target_min_parts)
	var far := await _make_big_sculpture(Vector3(0.0, 100.0, -400.0), shaper.target_min_parts)
	if not check(await wait_until(func() -> bool: return shaper.get_target(near) != null and shaper.get_target(far) != null, 2.0), "set-up: both sculptures have a target"):
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F10
	key.pressed = true
	Input.parse_input_event(key)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await wait_frames(2)
	check_equal(near.shape_hits, 1, "pressing F10 hits the target of the sculpture nearest the ship")
	check_equal(far.shape_hits, 0, "and only that one")


func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	for i in manager.hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	return fused[-1][0]


## A sculpture of [param count] different objects in a column at [param at].
func _make_big_sculpture(at: Vector3, count: int) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(MODELS[0], at)
	var second := spawn_beside(MODELS[1], first, Vector3.DOWN)
	for i in manager.hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	for index in range(2, count):
		var body := spawn_beside(MODELS[index % MODELS.size()], mass, Vector3.UP)
		for i in manager.hits_to_fuse:
			body.body_entered.emit(mass)
		await wait_physics(2)
	return mass
