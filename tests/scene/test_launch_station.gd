extends "res://tests/test_case.gd"

## Launching (Ship-Controls Design Doc §5.3, §5.5, Launch-Station Design Doc): the one launch button and
## where it launches from, launch speed and stop distance, what launched objects carry, the launch
## station's selection (Random's flicking, choosing and stepping, the choice running out; plan
## 2026-12-05-random-cycle-selection), launch stamina, and station activity. The world
## has no terrain and the ship hovers high, so launched objects fly free.

var world: Node3D
var ship: PlayerShip
var launcher: LaunchObjectComponent
var station: LaunchStation
## Every launch_selection_changed emission: [station id, scene].
var selections: Array
## Every launched object: [body, position in launcher space, velocity, the scene the pedestal showed],
## at launch.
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
			launched.append([body, launcher.global_transform.affine_inverse() * body.global_position, body.linear_velocity,
					station.preview.get_shown_scene()]))
	await wait_physics(1)


func test_starts_random_flicking_through_the_objects() -> void:
	await wait_seconds(0.6)
	check(selections.is_empty(), "no launch_selection_changed at startup")
	check(not station.is_chosen, "the station starts random")
	check(station.preview.pedestal.visible, "the pedestal is up")
	check(station.preview.get_shown_scene() == station.get_launch_scene(), "showing the object a launch would fire, never a ?")
	var seen := {}
	for i in 20:
		seen[station.preview.get_shown_scene()] = true
		await wait_seconds(station.cycle_interval)
	check(seen.size() >= 5, "the shown object keeps changing: it flicks through the objects (%d seen)" % seen.size())


func test_the_flicking_shows_every_object_each_pass_without_repeats() -> void:
	# Stop _process from advancing, and walk the order directly.
	station.cycle_interval = 1000.0
	var count := launcher.get_object_count()
	var shown: Array[int] = []
	for i in count * 3:
		station._advance_cycle()
		shown.append(station.selected_index)
	var missing := range(count).filter(func(index: int) -> bool: return not shown.has(index))
	check(missing.is_empty(), "every object shows (missing %s)" % [missing])
	var repeats := range(1, shown.size()).filter(func(i: int) -> bool: return shown[i] == shown[i - 1])
	check(repeats.is_empty(), "never the same object twice in a row")
	check(station.preview.get_shown_scene() == station.get_launch_scene(), "the pedestal shows each one")


func test_random_launches_fire_the_object_shown_at_that_moment() -> void:
	for i in 3:
		await tap(station.fire_action)
		await wait_seconds(0.25)
	if not check_equal(launched.size(), 3, "one object per press"):
		return
	for i in launched.size():
		check_equal(launched[i][0].scene_file_path, (launched[i][3] as PackedScene).resource_path, "launch %d fires the object shown" % i)
	check(not station.is_chosen, "launching doesn't choose")
	check(selections.is_empty(), "nor change the selection")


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


func test_the_first_step_press_stops_on_the_shown_object() -> void:
	var interval := station.cycle_interval
	station.cycle_interval = 1000.0
	await get_tree().process_frame
	var index := station.selected_index
	var shown := station.preview.get_shown_scene()
	await _tap_step(station.next_action)
	check(station.is_chosen, "a step press chooses")
	check_equal(station.selected_index, index, "the object that was shown, without stepping")
	check(station.preview.get_shown_scene() == shown, "and the pedestal keeps showing it")
	_check_last_selection(shown, "the signal carries the chosen object's scene")
	station.cycle_interval = interval
	await wait_seconds(1.0)
	check_equal(station.selected_index, index, "the flicking stops while an object is chosen")


func test_stepping_goes_from_the_chosen_object_and_wraps() -> void:
	var count := launcher.get_object_count()
	await _tap_step(station.next_action)
	# The chosen object is wherever the flicking stopped; start the walk from a known one.
	station.step(-station.selected_index)
	check_equal(station.selected_index, 0, "set-up: the first object is chosen")
	await _tap_step(station.next_action)
	check_equal(station.selected_index, 1, "next steps up one")
	_check_last_selection(launcher.get_object_scene(1), "the signal carries the chosen object's scene")
	await _tap_step(station.prev_action)
	await _tap_step(station.prev_action)
	check_equal(station.selected_index, count - 1, "previous from the first object wraps to the last")
	check(station.preview.get_shown_scene() == launcher.get_object_scene(count - 1), "and the pedestal shows it")
	await _tap_step(station.next_action)
	check_equal(station.selected_index, 0, "next from the last wraps to the first")


func test_every_launch_fires_the_chosen_object() -> void:
	await _tap_step(station.next_action)
	await _tap_step(station.next_action)
	var chosen := station.get_launch_scene()
	for i in 3:
		await tap(station.fire_action)
	if not check_equal(launched.size(), 3, "set-up: three launches"):
		return
	for i in launched.size():
		check_equal(launched[i][0].scene_file_path, chosen.resource_path, "launch %d fires the chosen object" % i)
	check(station.is_chosen and station.get_launch_scene() == chosen, "and it stays chosen")


func test_a_choice_runs_out_without_a_press_or_launch() -> void:
	station.selection_time = 1.0
	await _tap_step(station.next_action)
	check(station.is_chosen, "set-up: an object is chosen")
	await wait_seconds(0.7)
	await tap(station.fire_action)
	await wait_seconds(0.7)
	check(station.is_chosen, "a launch restarts the timer")
	await _tap_step(station.next_action)
	await wait_seconds(0.7)
	check(station.is_chosen, "so does a step press")
	await wait_seconds(0.5)
	check(not station.is_chosen, "with neither for selection_time, the station goes back to random")
	_check_last_selection(null, "launch_selection_changed says so (null)")
	var shown := station.preview.get_shown_scene()
	var flicking := await wait_until(func() -> bool: return station.preview.get_shown_scene() != shown, 1.0)
	check(flicking, "and the pedestal flicks through the objects again")


func test_holding_launch_only_launches() -> void:
	var count := launched.size()
	await get_tree().process_frame
	hold(station.fire_action)
	await wait_seconds(1.5)
	release(station.fire_action)
	await wait_frames(2)
	check_equal(launched.size(), count + 1, "holding launch launches once")
	check(not station.is_chosen, "and doesn't choose")


func test_rb_steps_up_and_lb_steps_down() -> void:
	const PAD := 7
	Controllers.connect_device(PAD, "Test Pad", "test-pad")
	station.cycle_interval = 1000.0
	var count := launcher.get_object_count()
	var first := station.selected_index
	Input.parse_input_event(_pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, true))
	await wait_frames(3)
	Input.parse_input_event(_pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, false))
	await wait_frames(3)
	check(station.is_chosen and station.selected_index == first, "the first RB press stops on the shown object")
	var before_triggers := station.selected_index
	Input.parse_input_event(_pad_trigger(PAD, JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await wait_frames(3)
	Input.parse_input_event(_pad_trigger(PAD, JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await wait_frames(3)
	check_equal(station.selected_index, before_triggers, "the triggers don't step: they strafe")
	var controls: Array = [
		[_pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, true), _pad_button(PAD, JOY_BUTTON_RIGHT_SHOULDER, false), 1, "RB"],
		[_pad_button(PAD, JOY_BUTTON_LEFT_SHOULDER, true), _pad_button(PAD, JOY_BUTTON_LEFT_SHOULDER, false), -1, "LB"],
	]
	for control: Array in controls:
		var before := station.selected_index
		Input.parse_input_event(control[0])
		await wait_frames(3)
		check_equal(station.selected_index, wrapi(before + control[2], 0, count), "%s steps %s on press" % [control[3], "up" if control[2] > 0 else "down"])
		Input.parse_input_event(control[1])
		await wait_frames(3)
		check_equal(station.selected_index, wrapi(before + control[2], 0, count), "and not again on release")
	Controllers.disconnect_device(PAD)


## Taps a step button and waits two more frames, so the press has been handled.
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
	await _tap_step(station.next_action)
	check(station.is_chosen, "choosing works right after a launch")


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
