extends "res://tests/test_case.gd"

## The dev cheat (plan 2026-12-08-progress-grid): F10 makes a cloud of a few random objects ahead of the
## ship at once, with the whole payoff, and the cloud log records it. F9 was removed. The world has no
## terrain. The ship hovers at 100 m.

var world: Node3D
var ship: PlayerShip
var manager: MassManager
var cheats: DevCheats


func before_each() -> void:
	CloudLog.clear()
	world = await load_world(false)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	manager = get_mass_manager(world)
	cheats = world.find_child("DevCheats", true, false) as DevCheats
	await wait_physics(2)


func after_each() -> void:
	CloudLog.clear()


func test_the_cheat_is_on_f10_and_f9_is_gone() -> void:
	var action := DevCheats.RECORD_CLOUD_ACTION
	check(InputMap.has_action(action), "the action exists")
	var on_f10 := InputMap.action_get_events(action).any(func(event: InputEvent) -> bool:
		return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_F10)
	check(on_f10, "on F10")
	check(not InputMap.has_action(&"dev_form_cloud"), "the F9 cheat is gone")
	check(cheats != null and cheats.mass_manager == manager, "the world has the cheats, wired to its manager")


func test_f10_makes_a_recorded_cloud_ahead() -> void:
	var formed := watch(EventBus.cloud_formed)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F10
	key.pressed = true
	Input.parse_input_event(key)
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await wait_frames(2)
	if not check_equal(formed.size(), 1, "pressing F10 forms one cloud"):
		return
	var cloud := formed[0][0] as SculptureMass
	check(cloud.is_cloud, "it is a cloud")
	check(cloud.get_part_count() >= MassManager.CHEAT_MIN_OBJECTS, "of a few objects")
	var camera := get_viewport().get_camera_3d()
	var ahead := camera.global_position - camera.global_basis.z * cheats.ahead_distance
	check(cloud.global_position.distance_to(ahead) < 30.0, "ahead of the ship")
	check_equal(CloudLog.records.size(), 1, "the cloud log records it, so the overlay shows it")


func test_every_press_makes_another() -> void:
	for i in 3:
		check(cheats.form_cloud() != null, "press %d makes a cloud" % (i + 1))
	await wait_frames(1)
	check_equal(CloudLog.records.size(), 3, "each one recorded")
