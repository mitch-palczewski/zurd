extends "res://tests/test_case.gd"

## Launching (Ship-Controls Design Doc §5.3, §5.5, Launch-Station Design Doc): launch points, launch
## speed and stop distance, what launched objects carry, the launch station's selection and preview
## timing, launch stamina, and station activity. The world has no terrain and the ship hovers high, so
## launched objects fly free.

var world: Node3D
var ship: PlayerShip
var launcher: LaunchObjectComponent
var pilot: LaunchStation
var station: LaunchStation
## Every launch_selection_changed emission: [station id, scene].
var selections: Array
## Every launched object: [body, position in launcher space, velocity], at launch.
var launched: Array


func before_each() -> void:
	selections = watch(EventBus.launch_selection_changed)
	world = await load_world(false)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	launcher = ship.get_node(^"LaunchMuzzle")
	pilot = ship.get_node(^"Stations/PilotLaunch")
	station = ship.get_node(^"Stations/StationLaunch")
	launched = []
	listen(EventBus.spawn_requested, func(node: Node3D) -> void:
		var body := node as RigidBody3D
		if body and not body is SculptureMass:
			launched.append([body, launcher.global_transform.affine_inverse() * body.global_position, body.linear_velocity]))
	await wait_physics(1)


func test_starts_on_the_random_slot_with_the_pedestal_up() -> void:
	await wait_seconds(0.6)
	check(selections.is_empty(), "no launch_selection_changed at startup")
	check_equal(station.selected_index, LaunchStation.RANDOM_INDEX, "the selection starts on Random")
	check(station.get_launch_scene() == null and pilot.get_launch_scene() == null, "so both buttons launch random objects")
	check(station.preview.pedestal.visible, "the pedestal is up")
	check(station.preview.is_showing_random(), "showing the Random icon")


func test_each_button_launches_from_its_side() -> void:
	await tap(pilot.fire_action)
	await tap(station.fire_action)
	if not check_equal(launched.size(), 2, "one object per press"):
		return
	check_near(launched[0][1].x, pilot.side_offset, 0.001, "the pilot's button launches from the middle")
	check_near(launched[1][1].x, station.side_offset, 0.001, "the launch station launches from its own side")


func test_launch_speed_and_stop_distance() -> void:
	await tap(pilot.fire_action)
	if not check_equal(launched.size(), 1, "one object launched"):
		return
	var body: RigidBody3D = launched[0][0]
	var velocity: Vector3 = launched[0][2]
	var carried := ship.velocity.length() * launcher.ship_velocity_carry_over
	check_near(velocity.length(), launcher.launch_speed, carried + 0.01, "it leaves at launch_speed")
	var off_axis := rad_to_deg(velocity.angle_to(-launcher.global_basis.z))
	check(off_axis <= launcher.spread_degrees * sqrt(2.0) + 0.5, "straight ahead, within spread_degrees (%.1f°)" % off_axis)
	var start := launcher.global_transform * (launched[0][1] as Vector3)
	# Five time constants of the braking: all but 1% of the way.
	await wait_seconds(5.0 * launcher.target_stop_distance / launcher.launch_speed)
	var travelled := body.global_position.distance_to(start)
	check_near(travelled, launcher.target_stop_distance, launcher.target_stop_distance * 0.1, "it stops about target_stop_distance away")


func test_launched_objects_are_tracked_grouped_and_clear_the_ship() -> void:
	await tap(pilot.fire_action)
	if not check_equal(launched.size(), 1, "one object launched"):
		return
	var body: RigidBody3D = launched[0][0]
	check(ObjectTracker.active_objects.has(body), "a launched object is a Zurd target")
	var entry := launcher.catalog.find_entry(load(body.scene_file_path) as PackedScene)
	check(entry != null, "it's an object from the catalog")
	if entry:
		check_equal(ObjectCatalog.group_of(body), entry.group, "it carries its catalog group")
	var cleared := await wait_until(func() -> bool: return not body.get_collision_exceptions().has(ship), 3.0)
	check(cleared, "it collides with the ship once the two are apart")


func test_selection_steps_through_random_and_wraps() -> void:
	var count := launcher.get_object_count()
	await tap(station.next_action)
	check_equal(station.selected_index, 0, "next from Random is the first object")
	_check_last_selection(launcher.get_object_scene(0), "the signal carries the shown object's scene")
	await tap(station.next_action)
	check_equal(station.selected_index, 1, "next steps to object 1")
	_check_last_selection(launcher.get_object_scene(1), "the signal carries the new scene")
	await tap(station.prev_action)
	await tap(station.prev_action)
	check_equal(station.selected_index, LaunchStation.RANDOM_INDEX, "previous from the first object is Random")
	_check_last_selection(null, "the signal sends null for Random")
	check(station.preview.is_showing_random(), "and the pedestal shows the Random icon")
	await tap(station.prev_action)
	check_equal(station.selected_index, count - 1, "previous from Random wraps to the last object")
	_check_last_selection(launcher.get_object_scene(count - 1), "the signal carries the last object's scene")
	await tap(station.next_action)
	check_equal(station.selected_index, LaunchStation.RANDOM_INDEX, "next from the last object wraps to Random")


func test_both_buttons_fire_the_shown_object() -> void:
	await tap(station.next_action)
	await tap(station.next_action)
	var shown := launcher.get_object_scene(1).resource_path
	await tap(station.fire_action)
	await tap(pilot.fire_action)
	if not check_equal(launched.size(), 2, "one object per button"):
		return
	check_equal(launched[0][0].scene_file_path, shown, "the launch station fires the shown object")
	check_equal(launched[1][0].scene_file_path, shown, "and so does the pilot's button")
	check(station.preview.pedestal.visible, "the pedestal stays up after a launch")


func test_a_selection_stays_until_it_is_changed() -> void:
	await tap(station.next_action)
	await tap(station.next_action)
	var shown := station.selected_index
	await tap(station.fire_action)
	await wait_seconds(8.0)
	check_equal(station.selected_index, shown, "it doesn't time out")
	check(station.preview.pedestal.visible, "and the pedestal stays up")
	check(station.get_launch_scene() == launcher.get_object_scene(shown), "and it's still what launches")


func test_holding_a_select_button_returns_to_random() -> void:
	await tap(station.next_action)
	await get_tree().process_frame
	hold(station.next_action)
	await get_tree().process_frame
	check_equal(station.selected_index, 1, "the press still steps once")
	await wait_seconds(station.hold_to_random_time - 0.5)
	check_equal(station.selected_index, 1, "a shorter hold changes nothing more")
	await wait_seconds(1.0)
	check_equal(station.selected_index, LaunchStation.RANDOM_INDEX, "the full hold goes back to Random")
	_check_last_selection(null, "the signal sends null for Random")
	check(station.preview.is_showing_random(), "and the pedestal shows the Random icon")
	await wait_seconds(station.hold_to_random_time + 0.5)
	check_equal(station.selected_index, LaunchStation.RANDOM_INDEX, "holding on does nothing more")
	release(station.next_action)
	await wait_frames(2)
	await tap(station.prev_action)
	await get_tree().process_frame
	check_equal(station.selected_index, launcher.get_object_count() - 1, "after letting go, the buttons step again")


func test_every_scroll_control_steps_and_holds_to_random() -> void:
	const PAD := 7
	Controllers.connect_device(PAD, "Test Pad", "test-pad")
	var count := launcher.get_object_count()
	var controls: Array = [
		[_pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, true), _pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, false), count - 1, "RB"],
		[_pad_trigger(PAD, JOY_AXIS_TRIGGER_RIGHT, 1.0), _pad_trigger(PAD, JOY_AXIS_TRIGGER_RIGHT, 0.0), count - 1, "RT"],
		[_pad_button(PAD, JOY_BUTTON_LEFT_SHOULDER, true), _pad_button(PAD, JOY_BUTTON_LEFT_SHOULDER, false), 0, "LB"],
		[_pad_trigger(PAD, JOY_AXIS_TRIGGER_LEFT, 1.0), _pad_trigger(PAD, JOY_AXIS_TRIGGER_LEFT, 0.0), 0, "LT"],
	]
	for control: Array in controls:
		Input.parse_input_event(control[0])
		await wait_frames(3)
		check_equal(station.selected_index, control[2], "%s steps the selection once" % control[3])
		await wait_seconds(station.hold_to_random_time + 0.2)
		check_equal(station.selected_index, LaunchStation.RANDOM_INDEX, "holding %s returns to Random" % control[3])
		Input.parse_input_event(control[1])
		await wait_frames(3)
	Controllers.disconnect_device(PAD)


func _pad_button(device: int, index: JoyButton, pressed: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = pressed
	return event


func _pad_trigger(device: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	return event


func test_launches_have_no_cooldown_and_share_one_stamina_bar() -> void:
	var stamina := ship.stamina
	# Long enough a pause that nothing refills during the test's own presses.
	stamina.recover_delay = 100.0
	var start := stamina.value
	await tap(station.fire_action)
	await tap(station.fire_action)
	check_equal(launched.size(), 2, "a second press right away launches too")
	await tap(pilot.fire_action)
	check_equal(launched.size(), 3, "and so does the other button")
	check_near(stamina.value, start + stamina.launch_cost * 3.0, 0.5, "all three fill one bar")
	await tap(station.next_action)
	check_equal(station.selected_index, 0, "selecting works right after a launch")


func test_an_exhausted_ship_cannot_launch() -> void:
	var stamina := ship.stamina
	# Long enough a pause that nothing refills during the test's own presses.
	stamina.recover_delay = 100.0
	var to_fill := ceili((stamina.max_stamina - stamina.value) / stamina.launch_cost)
	for i in to_fill:
		await tap(pilot.fire_action if i % 2 == 0 else station.fire_action)
	check_equal(launched.size(), to_fill, "launches fire until the bar is full")
	check(stamina.is_exhausted, "then the ship is exhausted")
	await tap(pilot.fire_action)
	await tap(station.fire_action)
	check_equal(launched.size(), to_fill, "and neither button fires")


func test_a_swat_spends_its_stamina() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	var volleys := _count_volleys()
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_physics(1)
	check(volleys[0] > 0, "the swat fires")
	check_equal(stamina.value, stamina.swat_cost, "and adds its cost to the meter")
	check(stamina.swat_cost < stamina.launch_cost, "less than a launch")


func test_a_lockout_slows_swatting_but_doesnt_stop_it() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	while stamina.spend():
		pass
	check(stamina.is_exhausted, "set-up: the ship is locked out")
	var volleys := _count_volleys()
	for i in 4:
		EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_physics(1)
	var first := volleys[0]
	check(first > 0, "a swat during a lockout still fires")
	check_equal(stamina.value, stamina.max_stamina, "for nothing")
	await wait_seconds(stamina.exhausted_swat_interval + 0.1)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_physics(1)
	check_equal(volleys[0], first * 2, "presses in quick succession fire once, then again after the interval")


## Counts swat projectiles spawned from now on, in element 0.
func _count_volleys() -> Array[int]:
	var count: Array[int] = [0]
	listen(EventBus.spawn_requested, func(node: Node3D) -> void:
		if node is SwatProjectile:
			count[0] += 1)
	return count


func test_stations_go_active_and_empty() -> void:
	var activity := watch(EventBus.station_activity_changed)
	var pilot_activity: StationActivity = ship.get_node(^"Stations/PilotActivity")
	var station_activity: StationActivity = ship.get_node(^"Stations/LaunchStationActivity")
	await tap(&"ship_forward")
	await tap(station.next_action)
	check(_has_activity(activity, pilot_activity.station_id, true), "flying makes the pilot's station active")
	check(_has_activity(activity, station_activity.station_id, true), "selecting makes the launch station active")
	await wait_seconds(pilot_activity.idle_timeout - 1.0)
	check(pilot_activity.is_active and station_activity.is_active, "they stay active until idle_timeout")
	await wait_seconds(2.0)
	check(not pilot_activity.is_active and not station_activity.is_active, "with no input for idle_timeout, they're empty")
	check(_has_activity(activity, pilot_activity.station_id, false), "station_activity_changed says so")


func _check_last_selection(scene: PackedScene, what: String) -> void:
	if selections.is_empty():
		check(false, what + " (it never fired)")
		return
	var last: Array = selections.back()
	check(last[0] == station.station_id and last[1] == scene, what)


func _has_activity(events: Array, station_id: StringName, active: bool) -> bool:
	return events.any(func(event: Array) -> bool: return event[0] == station_id and event[1] == active)
