extends "res://tests/test_case.gd"

## Launching (Ship-Controls Design Doc §5.3, §5.5, Launch-Station Design Doc): the one launch button and
## where it launches from, launch speed and stop distance, what launched objects carry, the launch
## station's selection (random, stepping, the lock), launch stamina, and station activity. The world
## has no terrain and the ship hovers high, so launched objects fly free.

var world: Node3D
var ship: PlayerShip
var launcher: LaunchObjectComponent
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
	station = ship.get_node(^"Stations/StationLaunch")
	launched = []
	listen(EventBus.spawn_requested, func(node: Node3D) -> void:
		var body := node as RigidBody3D
		if body and not body is SculptureMass:
			launched.append([body, launcher.global_transform.affine_inverse() * body.global_position, body.linear_velocity]))
	await wait_physics(1)


func test_starts_random_showing_the_next_object() -> void:
	await wait_seconds(0.6)
	check(selections.is_empty(), "no launch_selection_changed at startup")
	check(not station.is_locked, "the selection starts unlocked (random)")
	check(station.get_launch_scene() != null, "the next object is already rolled")
	check(station.preview.pedestal.visible, "the pedestal is up")
	check(station.preview.get_shown_scene() == station.get_launch_scene(), "showing that object, never a ?")
	check(not station.preview.is_lock_shown(), "with no lock sign")


func test_random_launches_fire_the_shown_object_then_roll_a_new_one() -> void:
	# Rolls can repeat an object, so watch the selection signal rather than compare objects.
	for i in 3:
		var shown := station.get_launch_scene()
		var rolls := selections.size()
		await tap(station.fire_action)
		if not check_equal(launched.size(), i + 1, "one object per press"):
			return
		check_equal(launched[i][0].scene_file_path, shown.resource_path, "launch %d fires the shown object" % i)
		check(selections.size() > rolls or station.get_launch_scene() == shown, "then a new object is rolled")
		check(station.preview.get_shown_scene() == station.get_launch_scene(), "and shown")
	check(not station.is_locked, "short presses never lock")


func test_the_station_is_the_one_launch_and_fires_from_the_middle() -> void:
	var stations := ship.get_node(^"Stations").get_children().filter(func(node: Node) -> bool: return node is LaunchStation)
	check_equal(stations.size(), 1, "the launch station is the ship's one launch button")
	check(not InputMap.has_action(&"ship_launch"), "the pilot launch is gone")
	var keys := InputMap.action_get_events(station.fire_action).filter(func(event: InputEvent) -> bool: return event is InputEventKey).map(
			func(event: InputEventKey) -> Key: return event.physical_keycode)
	check(keys.has(KEY_SPACE) and keys.has(KEY_K), "Space and K both launch")
	await tap(station.fire_action)
	if not check_equal(launched.size(), 1, "one object per press"):
		return
	check_near(launched[0][1].x, 0.0, 0.001, "it launches from the middle of the ship")
	check(station.preview.position.x > 0.1, "while its pedestal stays on the station's side, to the right")


func test_launch_speed_and_stop_distance() -> void:
	await tap(station.fire_action)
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
	await tap(station.fire_action)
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


func test_stepping_goes_from_the_shown_object_and_wraps() -> void:
	var count := launcher.get_object_count()
	# The shown object is a random roll; start the walk from a known one.
	station.step(-station.selected_index)
	check_equal(station.selected_index, 0, "set-up: the first object is shown")
	await _tap_step(station.next_action)
	check_equal(station.selected_index, 1, "next steps up one")
	_check_last_selection(launcher.get_object_scene(1), "the signal carries the shown object's scene")
	await _tap_step(station.prev_action)
	await _tap_step(station.prev_action)
	check_equal(station.selected_index, count - 1, "previous from the first object wraps to the last")
	check(station.preview.get_shown_scene() == launcher.get_object_scene(count - 1), "and the pedestal shows it")
	await _tap_step(station.next_action)
	check_equal(station.selected_index, 0, "next from the last wraps to the first")


func test_unlocked_a_stepped_object_fires_once_then_random_resumes() -> void:
	await _tap_step(station.next_action)
	var chosen := station.get_launch_scene()
	await tap(station.fire_action)
	if not check_equal(launched.size(), 1, "one launch"):
		return
	check_equal(launched[0][0].scene_file_path, chosen.resource_path, "the stepped-to object fires")
	check(not station.is_locked, "stepping doesn't lock")
	# The next object is a fresh roll: launch a few and check they follow the pedestal, not the choice.
	for i in 3:
		var shown := station.get_launch_scene()
		await tap(station.fire_action)
		check_equal(launched[-1][0].scene_file_path, shown.resource_path, "later launches fire what's shown (%d)" % i)


func test_holding_a_step_button_locks_the_shown_object() -> void:
	var shown := station.get_launch_scene()
	var index := station.selected_index
	await get_tree().process_frame
	hold(station.next_action)
	await wait_frames(3)
	check_equal(station.selected_index, index, "the press doesn't step")
	await wait_seconds(station.lock_hold_time - 0.4)
	check(not station.is_locked, "a shorter hold doesn't lock")
	await wait_seconds(0.6)
	check(station.is_locked, "the full hold locks")
	check(station.get_launch_scene() == shown, "the object that was shown")
	check(station.preview.is_lock_shown(), "with the lock sign")
	await wait_seconds(station.lock_hold_time + 0.3)
	check(station.is_locked, "holding on doesn't toggle again")
	release(station.next_action)
	await wait_frames(3)
	check_equal(station.selected_index, index, "and the release doesn't step")
	for i in 3:
		await tap(station.fire_action)
	check_equal(launched.size(), 3, "set-up: three launches")
	for i in launched.size():
		check_equal(launched[i][0].scene_file_path, shown.resource_path, "locked launch %d fires the locked object" % i)


func test_holding_a_step_button_again_unlocks_back_to_random() -> void:
	station.toggle_lock()
	check(station.is_locked and station.preview.is_lock_shown(), "set-up: locked")
	await get_tree().process_frame
	hold(station.prev_action)
	await wait_seconds(station.lock_hold_time + 0.2)
	release(station.prev_action)
	await wait_frames(3)
	check(not station.is_locked, "previous unlocks too")
	check(not station.preview.is_lock_shown(), "the lock sign goes")
	check(station.get_launch_scene() != null, "and the pedestal still shows the next (random) object")


func test_holding_launch_only_launches() -> void:
	var count := launched.size()
	await get_tree().process_frame
	hold(station.fire_action)
	await wait_seconds(station.lock_hold_time + 0.5)
	release(station.fire_action)
	await wait_frames(2)
	check_equal(launched.size(), count + 1, "holding launch launches once")
	check(not station.is_locked, "and doesn't lock")


func test_locked_stepping_changes_the_locked_object() -> void:
	station.toggle_lock()
	var before := station.selected_index
	await _tap_step(station.next_action)
	check(station.is_locked, "stepping keeps the lock")
	check_equal(station.selected_index, wrapi(before + 1, 0, launcher.get_object_count()), "on the next object")
	var locked := station.get_launch_scene()
	await tap(station.fire_action)
	await tap(station.fire_action)
	check(launched.size() == 2 and launched.all(func(item: Array) -> bool: return item[0].scene_file_path == locked.resource_path), "which every launch fires")


func test_rb_steps_up_and_lb_steps_down() -> void:
	const PAD := 7
	Controllers.connect_device(PAD, "Test Pad", "test-pad")
	var count := launcher.get_object_count()
	var controls: Array = [
		[_pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, true), _pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, false), 1, "RB"],
		[_pad_button(PAD, JOY_BUTTON_LEFT_SHOULDER, true), _pad_button(PAD, JOY_BUTTON_LEFT_SHOULDER, false), -1, "LB"],
	]
	var before_triggers := station.selected_index
	Input.parse_input_event(_pad_trigger(PAD, JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await wait_frames(3)
	Input.parse_input_event(_pad_trigger(PAD, JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await wait_frames(3)
	check_equal(station.selected_index, before_triggers, "the triggers don't step: they strafe")
	for control: Array in controls:
		var before := station.selected_index
		Input.parse_input_event(control[0])
		await wait_frames(3)
		check_equal(station.selected_index, before, "%s doesn't step on press" % control[3])
		Input.parse_input_event(control[1])
		await wait_frames(3)
		check_equal(station.selected_index, wrapi(before + control[2], 0, count), "%s steps %s once on release" % [control[3], "up" if control[2] > 0 else "down"])
	# A long hold of RB locks without stepping; one of LB unlocks.
	for control: Array in [controls[0], controls[1]]:
		var before := station.selected_index
		var was_locked := station.is_locked
		Input.parse_input_event(control[0])
		await wait_seconds(station.lock_hold_time + 0.2)
		Input.parse_input_event(control[1])
		await wait_frames(3)
		check(station.is_locked != was_locked, "holding %s toggles the lock" % control[3])
		if not was_locked:
			check_equal(station.selected_index, before, "without stepping")
	Controllers.disconnect_device(PAD)


## Taps a step button and waits a frame: the station steps when the button is released.
func _tap_step(action: StringName) -> void:
	await tap(action)
	await get_tree().process_frame
	await get_tree().process_frame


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


func test_launches_have_no_cooldown_and_fill_the_stamina_bar() -> void:
	var stamina := ship.stamina
	# Nothing drains during the test's own presses.
	stamina.recover_rate = 0.0
	var start := stamina.value
	await tap(station.fire_action)
	await tap(station.fire_action)
	check_equal(launched.size(), 2, "a second press right away launches too")
	check_near(stamina.value, start + stamina.launch_cost * 2.0, 0.5, "each fills the stamina bar")
	var before := station.selected_index
	await _tap_step(station.next_action)
	check_equal(station.selected_index, wrapi(before + 1, 0, launcher.get_object_count()), "selecting works right after a launch")


func test_an_exhausted_ship_cannot_launch() -> void:
	var stamina := ship.stamina
	# Nothing drains during the test's own presses.
	stamina.recover_rate = 0.0
	var to_fill := ceili((stamina.max_stamina - stamina.value) / stamina.launch_cost)
	for i in to_fill:
		await tap(station.fire_action)
	check_equal(launched.size(), to_fill, "launches fire until the bar is full")
	check(stamina.is_exhausted, "then the ship is exhausted")
	await tap(station.fire_action)
	check_equal(launched.size(), to_fill, "and the launch button doesn't fire")


func test_a_swat_spends_its_stamina() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	var volleys := _count_volleys()
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_physics(1)
	check(volleys[0] > 0, "the swat fires")
	check_equal(stamina.value, stamina.swat_cost, "and adds its cost to the meter")
	check(stamina.swat_cost < stamina.launch_cost, "less than a launch")


func test_a_swat_that_cannot_fire_costs_nothing() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	var volleys := _count_volleys()
	ship.camera.clear_current(false)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_physics(1)
	ship.camera.make_current()
	check_equal(volleys[0], 0, "with no camera to aim from, a swat fires nothing")
	check_equal(stamina.value, 0.0, "and costs nothing")


func test_a_lockout_slows_swatting_but_doesnt_stop_it() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	stamina.exhausted_recover_rate = 0.0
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
