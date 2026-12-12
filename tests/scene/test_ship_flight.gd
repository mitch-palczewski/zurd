extends "res://tests/test_case.gd"

## The ship's flight in the game world (Ship-Controls Design Doc §5.2): top speed, coasting to a
## hover, turning, the hover drift, the ceiling, the ground clearance and the lowest altitude, and
## breaking objects off a mass by ramming it. Expected values come from the flight controller.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const EXTRA_OBJECTS: Array[String] = [
	"res://scenes/objects/rigid/GEO_Stock_02_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_03_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_04_rigid.tscn",
	"res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn",
]

var world: Node3D
var ship: PlayerShip
var flight: PlayerFlightController


func before_each() -> void:
	world = await load_world()
	ship = get_ship(world)
	flight = ship.flight_controller
	ship.global_position = Vector3(0.0, flight.altitude_ceiling - 20.0, 0.0)
	await wait_physics(1)


func test_reaches_top_speed_gradually() -> void:
	hold(&"ship_forward")
	var speeding_up := flight.max_forward_speed / flight.acceleration
	await wait_seconds(speeding_up * 0.5)
	check(flight.forward_speed < flight.max_forward_speed * 0.9, "the ship speeds up gradually (acceleration), not at once")
	var fastest := 0.0
	for i in ceili((speeding_up * 0.5 + flight.input_ramp_time + 0.5) * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		fastest = maxf(fastest, flight.forward_speed)
	check_near(flight.forward_speed, flight.max_forward_speed, 0.01, "it reaches max_forward_speed")
	check(fastest <= flight.max_forward_speed + 0.001, "and never goes faster")
	var horizontal := Vector3(ship.velocity.x, 0.0, ship.velocity.z)
	check_near(horizontal.length(), flight.max_forward_speed, 0.05, "the ship moves at that speed")
	check_near(horizontal.normalized(), -ship.global_basis.z, 0.01, "straight ahead")


func test_coasts_to_a_hover() -> void:
	hold(&"ship_forward")
	await wait_until(func() -> bool: return is_equal_approx(flight.forward_speed, flight.max_forward_speed), 10.0)
	release(&"ship_forward")
	await wait_seconds(flight.coast_to_hover_time * 0.5)
	check(flight.forward_speed > 0.0, "released, the ship doesn't stop at once")
	await wait_seconds(flight.coast_to_hover_time * 0.5 + flight.input_ramp_time + 0.1)
	check_near(flight.forward_speed, 0.0, 0.001, "it slows to a stop in coast_to_hover_time")
	await wait_seconds(flight.hover_blend_time + 0.1)
	check_near(flight.hover_amount, 1.0, 0.001, "then it hovers")
	var horizontal := Vector2(ship.velocity.x, ship.velocity.z)
	check_near(horizontal.length(), 0.0, 0.001, "and stays where it is until it starts to float")


func test_strafes_sideways_without_turning() -> void:
	var facing := ship.global_rotation.y
	var start := ship.global_position
	hold(&"ship_strafe_right")
	await wait_seconds(flight.input_ramp_time + 0.5)
	var sideways := ship.velocity.dot(ship.global_basis.x)
	check_near(sideways, flight.max_strafe_speed, 0.5, "holding strafe right moves the ship to its right at max_strafe_speed")
	check_near(ship.global_rotation.y, facing, 0.001, "without turning")
	check_near(ship.global_basis.y, Vector3.UP, 0.001, "or tilting")
	check((ship.global_position - start).dot(ship.global_basis.x) > 1.0, "it has moved right")
	release(&"ship_strafe_right")
	hold(&"ship_strafe_left")
	await wait_seconds(flight.input_ramp_time * 2.0 + 0.5)
	check(ship.velocity.dot(ship.global_basis.x) < -flight.max_strafe_speed * 0.9, "strafe left goes the other way")
	release(&"ship_strafe_left")


func test_a_dodge_darts_the_ship_sideways_by_dodge_distance() -> void:
	var facing := ship.global_rotation.y
	var start := ship.global_position
	var base_fov := flight.camera.fov
	check(flight.dodge(1.0), "a dodge starts")
	check(flight.is_dodging(), "and is under way")
	var widest := 0.0
	var leaned := 0.0
	var rolled := 0.0
	while flight.is_dodging():
		await wait_physics(1)
		widest = maxf(widest, flight.camera.fov)
		leaned = minf(leaned, flight.interior.rotation.z)
		rolled = maxf(rolled, absf(flight.camera.global_basis.x.y))
	await wait_physics(2)
	var moved := ship.global_position - start
	check_near(moved.dot(ship.global_basis.x), flight.dodge_distance, 1.0, "it carries the ship dodge_distance to its right")
	check(absf(moved.dot(ship.global_basis.z)) < 0.5, "straight sideways")
	check_near(ship.global_rotation.y, facing, 0.001, "without turning")
	check(rad_to_deg(-leaned) > flight.dodge_bank_degrees * 0.5, "the interior banks hard right")
	check(rolled < 0.0001, "the camera never rolls")
	check(widest > base_fov + flight.dodge_fov_kick * 0.5, "the view widens for a moment")
	await wait_seconds(flight.dodge_fov_time + flight.dodge_bank_return + 0.2)
	check_near(flight.camera.fov, base_fov, 0.01, "and comes back")
	check(absf(rad_to_deg(flight.interior.rotation.z)) < 1.0, "and the interior levels out")
	flight.dodge(-1.0)
	start = ship.global_position
	await wait_seconds(flight.dodge_time + 0.1)
	check((ship.global_position - start).dot(ship.global_basis.x) < -flight.dodge_distance * 0.9, "a dodge left goes left")


func test_a_quick_double_tap_dodges_that_way() -> void:
	var start := ship.global_position
	await _tap(&"ship_strafe_right")
	await _tap(&"ship_strafe_right")
	check(flight.is_dodging(), "two quick taps of strafe right dodge")
	await wait_seconds(flight.dodge_time + 0.2)
	check((ship.global_position - start).dot(ship.global_basis.x) > flight.dodge_distance * 0.9, "to the right")
	start = ship.global_position
	await _tap(&"ship_strafe_left")
	await _tap(&"ship_strafe_left")
	check(flight.is_dodging(), "two quick taps of strafe left dodge too")
	await wait_seconds(flight.dodge_time + 0.2)
	check((ship.global_position - start).dot(ship.global_basis.x) < -flight.dodge_distance * 0.9, "to the left")


func test_slow_or_mixed_taps_do_not_dodge() -> void:
	await _tap(&"ship_strafe_right")
	await wait_seconds(flight.dodge_tap_window + 0.1)
	await _tap(&"ship_strafe_right")
	check(not flight.is_dodging(), "taps further apart than dodge_tap_window don't dodge")
	await wait_seconds(flight.dodge_tap_window + 0.1)
	await _tap(&"ship_strafe_left")
	await _tap(&"ship_strafe_right")
	check(not flight.is_dodging(), "a left tap then a right one doesn't")


func test_dodges_can_be_spammed_and_each_costs_stamina() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	var start := stamina.value
	var dodges := 0
	for i in 3:
		await _tap(&"ship_strafe_right")
		await _tap(&"ship_strafe_right")
		if flight.is_dodging():
			dodges += 1
	check_equal(dodges, 3, "back-to-back double taps each dodge, no cooldown")
	check_near(stamina.value - start, stamina.dodge_cost * 3.0, 0.01, "each adding dodge_cost to the launch stamina meter")


func test_an_exhausted_ship_cannot_dodge() -> void:
	var stamina := ship.stamina
	stamina.value = stamina.max_stamina
	stamina.spend()
	if not check(stamina.is_exhausted, "set-up: exhausted"):
		return
	var start := ship.global_position
	check(not flight.dodge(1.0), "a dodge is refused")
	await _tap(&"ship_strafe_right")
	await _tap(&"ship_strafe_right")
	check(not flight.is_dodging(), "a double tap doesn't dodge")
	await wait_seconds(flight.dodge_time)
	check((ship.global_position - start).dot(ship.global_basis.x) < flight.dodge_distance * 0.3, "and the ship only strafes a little")


func test_a_vertical_dodge_darts_the_ship_up_or_down() -> void:
	ship.global_position.y = flight.altitude_ceiling - 40.0
	await wait_physics(2)
	if not check(flight._get_floor_height() < ship.global_position.y - flight.vertical_dodge_distance - 5.0, "set-up: room below"):
		return
	var facing := ship.global_rotation.y
	var start := ship.global_position
	var camera_pitch := flight.camera.rotation.x
	check(flight.dodge_vertical(1.0), "a dodge up starts")
	var nose := 0.0
	var looked := camera_pitch
	while flight.is_dodging():
		await wait_physics(1)
		nose = maxf(nose, flight.interior.rotation.x)
		looked = maxf(looked, flight.camera.rotation.x)
	await wait_physics(2)
	var moved := ship.global_position - start
	check_near(moved.y, flight.vertical_dodge_distance, 1.0, "it carries the ship vertical_dodge_distance up")
	check(Vector2(moved.x, moved.z).length() < 0.5, "straight up")
	check_near(ship.global_rotation.y, facing, 0.001, "without turning")
	check(rad_to_deg(nose) > flight.vertical_dodge_tilt_degrees * 0.5, "the interior's nose tilts up")
	check(looked > camera_pitch + deg_to_rad(flight.vertical_dodge_camera_degrees * 0.5), "the camera looks up a little more")
	check_near(flight.camera.global_basis.x.y, 0.0, 0.0001, "and never rolls")
	await wait_seconds(flight.dodge_bank_return + 0.2)
	check(absf(rad_to_deg(flight.interior.rotation.x)) < 1.0, "then the nose levels out")
	start = ship.global_position
	flight.dodge_vertical(-1.0)
	var lowest := 0.0
	while flight.is_dodging():
		await wait_physics(1)
		lowest = minf(lowest, flight.interior.rotation.x)
	await wait_physics(2)
	check_near(ship.global_position.y - start.y, -flight.vertical_dodge_distance, 1.0, "a dodge down goes down as far")
	check(rad_to_deg(-lowest) > flight.vertical_dodge_tilt_degrees * 0.5, "nose down")


func test_a_dodge_up_stops_at_the_ceiling() -> void:
	ship.global_position.y = flight.altitude_ceiling - 10.0
	await wait_physics(2)
	flight.dodge_vertical(1.0)
	var highest := 0.0
	while flight.is_dodging():
		await wait_physics(1)
		highest = maxf(highest, ship.global_position.y)
	check(highest <= flight.altitude_ceiling + 0.5, "it stops at the altitude ceiling")
	check(highest > flight.altitude_ceiling - 1.0, "after going up to it")


func test_double_taps_of_rise_and_sink_dodge_up_and_down() -> void:
	ship.global_position.y = flight.altitude_ceiling - 40.0
	await wait_physics(2)
	ship.stamina.recover_rate = 0.0
	var spent := ship.stamina.value
	var start := ship.global_position
	await _tap(&"ship_rise")
	await _tap(&"ship_rise")
	check(flight.is_dodging(), "two quick taps of rise dodge")
	await wait_seconds(flight.dodge_time + 0.2)
	check(ship.global_position.y - start.y > flight.vertical_dodge_distance * 0.9, "up")
	check_near(ship.stamina.value - spent, ship.stamina.dodge_cost, 0.01, "for dodge_cost")
	start = ship.global_position
	await _tap(&"ship_sink")
	await _tap(&"ship_sink")
	check(flight.is_dodging(), "two quick taps of sink dodge")
	await wait_seconds(flight.dodge_time + 0.2)
	check(ship.global_position.y - start.y < -flight.vertical_dodge_distance * 0.9, "down")
	await _tap(&"ship_rise")
	await _tap(&"ship_sink")
	check(not flight.is_dodging(), "rise then sink doesn't dodge")


## Taps a control for a few physics frames, so the flight controller sees the press.
func _tap(action: StringName) -> void:
	hold(action)
	await wait_physics(2)
	release(action)
	await wait_physics(2)


func test_rising_tips_the_interior_nose_up_and_sinking_down() -> void:
	var interior := flight.interior
	if not check(interior != null, "set-up: the cockpit has an interior"):
		return
	hold(&"ship_rise")
	await wait_seconds(flight.input_ramp_time + flight.bank_ease_time * 2.0)
	check(interior.rotation.x > 0.0, "rising tips the nose up")
	check(rad_to_deg(interior.rotation.x) <= flight.max_pitch_degrees + 0.01, "by at most max_pitch_degrees")
	check(flight.max_pitch_degrees < flight.max_bank_degrees, "less than the turn bank")
	var look := -flight.camera.global_basis.z
	check(look.y > 0.0, "the camera looks up too")
	check(rad_to_deg(asin(look.y)) <= flight.max_camera_pitch_degrees - flight.camera_tilt_degrees + 0.01, "by at most max_camera_pitch_degrees")
	check(flight.camera_pitch_degrees < flight.pitch_degrees / flight.max_pitch_degrees * flight.max_camera_pitch_degrees, "more gradually than the cockpit leans")
	check_near(flight.camera.global_basis.x.y, 0.0, 0.0001, "without rolling")
	release(&"ship_rise")
	hold(&"ship_sink")
	await wait_seconds(flight.input_ramp_time * 2.0 + flight.bank_ease_time * 2.0)
	check(interior.rotation.x < 0.0, "sinking tips it down")
	check(-flight.camera.global_basis.z.y < 0.0, "and the camera looks down")
	release(&"ship_sink")
	await wait_seconds(flight.input_ramp_time + maxf(flight.bank_ease_time, flight.camera_pitch_ease_time) * 3.0)
	check(absf(rad_to_deg(interior.rotation.x)) < 0.5, "and it levels out again")
	check(absf(flight.camera_pitch_degrees) < 0.5, "and so does the camera")


func test_strafing_leans_the_interior_slightly_into_the_strafe() -> void:
	var interior := flight.interior
	if not check(interior != null, "set-up: the cockpit has an interior"):
		return
	hold(&"ship_strafe_right")
	await wait_seconds(flight.input_ramp_time + flight.bank_ease_time * 2.0)
	check(interior.rotation.z < 0.0, "strafing right leans it right")
	check(rad_to_deg(-interior.rotation.z) <= flight.max_strafe_bank_degrees + 0.01, "by at most max_strafe_bank_degrees")
	check(flight.max_strafe_bank_degrees < flight.max_bank_degrees, "less than the turn bank")
	check_near(flight.camera.global_basis.x.y, 0.0, 0.0001, "the camera doesn't roll")
	release(&"ship_strafe_right")
	hold(&"ship_strafe_left")
	await wait_seconds(flight.input_ramp_time * 2.0 + flight.bank_ease_time * 2.0)
	check(interior.rotation.z > 0.0, "strafing left leans it left")
	release(&"ship_strafe_left")
	await wait_seconds(flight.input_ramp_time + flight.bank_ease_time * 3.0)
	check(absf(rad_to_deg(interior.rotation.z)) < 0.5, "and it levels out again")


func test_turns_at_its_turn_rate_without_tilting() -> void:
	hold(&"ship_turn_left")
	await wait_seconds(flight.input_ramp_time + 0.1)
	# Both readings at the start of a physics frame, so exactly one second of steps lies between.
	await wait_physics(1)
	var start := ship.global_rotation.y
	await wait_physics(Engine.physics_ticks_per_second)
	var turned := rad_to_deg(angle_difference(start, ship.global_rotation.y))
	check_near(turned, flight.max_turn_rate_degrees, 0.5, "holding left turns max_turn_rate_degrees a second, to the left")
	check_near(ship.global_basis.y, Vector3.UP, 0.0001, "the ship never pitches or rolls")


func test_an_idle_ship_holds_still_until_the_float_delay() -> void:
	var spot := ship.global_position
	var heading := ship.global_rotation.y
	await wait_seconds(3.0)
	check(not flight.is_floating(), "it isn't floating yet")
	check_near(ship.global_position, spot, 0.001, "it stays put")
	check_near(ship.global_rotation.y, heading, 0.0001, "and its view doesn't turn")


func test_a_floating_ship_turns_and_orbits_near_its_spot() -> void:
	check(flight.float_orbit_speed < flight.min_impact_speed, "it floats slower than an impact, so resting against a mass breaks nothing")
	flight.float_delay = 0.2
	flight.float_blend_in = 0.1
	var spot := ship.global_position
	var heading := ship.global_rotation.y
	var furthest := 0.0
	var fastest := 0.0
	var turned := 0.0
	var level := true
	for i in 40 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		var offset := ship.global_position - spot
		furthest = maxf(furthest, Vector2(offset.x, offset.z).length())
		fastest = maxf(fastest, Vector2(ship.velocity.x, ship.velocity.z).length())
		turned = maxf(turned, absf(rad_to_deg(angle_difference(heading, ship.global_rotation.y))))
		level = level and ship.global_basis.y.is_equal_approx(Vector3.UP)
	check(furthest >= 5.0, "it travels along an orbit (%.1f m)" % furthest)
	check(furthest <= flight.float_orbit_radius * 4.0, "and stays near where it started (%.1f m)" % furthest)
	check(fastest <= flight.float_orbit_speed + 0.001, "no faster than float_orbit_speed")
	check(turned >= 5.0, "its view slowly turns (%.0f degrees)" % turned)
	check(level, "it never pitches or rolls")
	check_near(ship.global_position.y, spot.y, 0.001, "without changing height (only the cockpit swells)")


func test_any_control_ends_the_float() -> void:
	flight.float_delay = 0.2
	flight.float_blend_in = 0.1
	var controls := PlayerFlightController.get_controls()
	check(ControllerProfile.ACTIONS.all(func(action: StringName) -> bool: return controls.has(action) or action == ProgressOverlay.OPEN_ACTION or action == PauseScreen.PAUSE_ACTION) and controls.has(&"ship_swat"),
			"every controller action, and the mouse swat, counts as playing")
	check(not controls.has(ProgressOverlay.OPEN_ACTION), "but not the progress overlay's button, which pauses the game")
	check(not controls.has(PauseScreen.PAUSE_ACTION), "nor the pause button")
	for action in controls:
		await wait_until(func() -> bool: return is_equal_approx(flight.float_amount, 1.0), 2.0)
		check(flight.is_floating(), "set-up: floating before %s" % action)
		hold(action)
		await wait_physics(2)
		check(not flight.is_floating(), "%s ends the float" % action)
		await wait_seconds(flight.float_blend_out + 0.1)
		check_near(flight.float_amount, 0.0, 0.001, "and it eases out while %s is held" % action)
		release(action)
		await wait_physics(2)


func test_a_floating_ship_keeps_clear_of_the_ground() -> void:
	var ground := _ground_height(ship.global_position)
	if not check(not is_nan(ground), "set-up: there's ground under the ship"):
		return
	ship.global_position.y = ground + flight.ground_clearance + 0.5
	flight.float_delay = 0.2
	flight.float_blend_in = 0.1
	var clear := true
	for i in 15 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		clear = clear and ship.global_position.y >= _ground_height(ship.global_position) + flight.ground_clearance - 0.3
	check(clear, "it stays at its ground clearance")


func test_rising_stops_at_the_ceiling() -> void:
	ship.global_position.y = flight.altitude_ceiling - 3.0
	hold(&"ship_rise")
	var highest := 0.0
	for i in ceili((flight.input_ramp_time + 3.0 / flight.rise_speed + 1.0) * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
		highest = maxf(highest, ship.global_position.y)
	check_near(ship.global_position.y, flight.altitude_ceiling, 0.01, "rising stops at altitude_ceiling")
	check(highest <= flight.altitude_ceiling + 0.001, "and never passes it")


func test_sinking_stops_at_ground_clearance() -> void:
	var ground := _ground_height(ship.global_position)
	if not check(not is_nan(ground), "set-up: there's ground under the ship"):
		return
	ship.global_position.y = ground + flight.ground_clearance + 10.0
	hold(&"ship_sink")
	await wait_seconds(flight.input_ramp_time + 10.0 / flight.rise_speed + 1.0)
	ground = _ground_height(ship.global_position)
	check_near(ship.global_position.y, ground + flight.ground_clearance, 0.05, "sinking stops ground_clearance above the ground")


func test_without_ground_sinking_stops_at_the_lowest_altitude() -> void:
	ship.global_position = Vector3(5000.0, flight.lowest_altitude + 3.0, 5000.0)
	if not check(is_nan(_ground_height(ship.global_position)), "set-up: no ground out here"):
		return
	hold(&"ship_sink")
	await wait_seconds(flight.input_ramp_time + 3.0 / flight.rise_speed + 1.0)
	check_near(ship.global_position.y, flight.lowest_altitude, 0.01, "sinking stops at lowest_altitude")


func test_ramming_a_mass_breaks_off_what_it_hits() -> void:
	var manager := get_mass_manager(world)
	var slab := spawn_object(SLAB, ship.global_position - ship.global_basis.z * 30.0)
	var other := spawn_beside(OTHER, slab, Vector3.UP)
	for i in manager.hits_to_fuse:
		slab.body_entered.emit(other)
	await wait_physics(2)
	if not check(not is_instance_valid(slab), "set-up: a mass right ahead"):
		return
	var broken_off := watch(EventBus.objects_broken_off)
	hold(&"ship_forward")
	var broke := await wait_until(func() -> bool: return not broken_off.is_empty(), 5.0)
	check(broke, "flying into the mass breaks objects off it")
	if broke:
		var bodies: Array = broken_off[0][1]
		check(bodies.any(func(body: RigidBody3D) -> bool: return body.scene_file_path == SLAB), "including the object the ship hit")


func test_a_dash_carries_the_ship_dash_distance_straight_ahead() -> void:
	var facing := ship.global_rotation.y
	var start := ship.global_position
	var base_fov := flight.camera.fov
	check(flight.dash(), "a dash starts")
	var fastest := 0.0
	var widest := 0.0
	var blurred := false
	var dipped := 0.0
	var rolled := 0.0
	while flight.is_dashing():
		await wait_physics(1)
		fastest = maxf(fastest, ship.velocity.length())
		widest = maxf(widest, flight.camera.fov)
		blurred = blurred or flight.is_dash_blur_showing()
		dipped = minf(dipped, flight.interior.rotation.x)
		rolled = maxf(rolled, absf(flight.camera.global_basis.x.y))
	await wait_physics(2)
	var moved := ship.global_position - start
	check_near(moved.dot(-ship.global_basis.z), flight.dash_distance, 5.0, "it carries the ship dash_distance ahead")
	check(absf(moved.dot(ship.global_basis.x)) < 1.0, "straight ahead")
	check_near(ship.global_rotation.y, facing, 0.001, "without turning")
	check(fastest > flight.dash_speed * 0.95, "at up to dash_speed (%.0f m/s)" % fastest)
	check(widest > base_fov + flight.dash_fov_kick * 0.8, "the view widens")
	check(blurred, "the screen's edges blur")
	check(rad_to_deg(-dipped) > flight.dash_tilt_degrees * 0.5, "the interior's nose dips")
	check(rolled < 0.0001, "the camera never rolls")
	await wait_physics(3)
	check(not flight.is_dash_blur_showing(), "afterwards the blur is gone")
	check_near(flight.camera.fov, base_fov, 0.01, "and the view is back")


func test_a_quick_double_tap_of_forward_dashes_for_its_cost() -> void:
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	await _tap(&"ship_forward")
	await _tap(&"ship_forward")
	check(flight.is_dashing(), "two quick taps of forward dash")
	check_near(stamina.value, stamina.dash_cost, 0.01, "for dash_cost")
	await wait_seconds(flight.dodge_tap_window + 0.1)
	stamina.value = stamina.max_stamina - stamina.dash_cost + 5.0
	var count := flight.dash_count
	await _tap(&"ship_forward")
	await _tap(&"ship_forward")
	check_equal(flight.dash_count, count, "with less than dash_cost of room left it doesn't dash")


func test_a_dash_breaks_a_sculpture_apart() -> void:
	var mass := await _make_big_mass(ship.global_position - ship.global_basis.z * 60.0)
	if not check(mass != null and mass.pieces.size() >= 6, "set-up: a sculpture of 6 objects right ahead"):
		return
	var broken_off := watch(EventBus.objects_broken_off)
	ship.stamina.recover_rate = 1000.0
	flight.dash()
	await wait_until(func() -> bool: return not broken_off.is_empty(), 3.0)
	await wait_physics(3)
	var count := 0
	for args: Array in broken_off:
		count += (args[1] as Array).size()
	check(count >= 1 + ceili(5 * flight.dash_break_share), "dashing into it breaks off the object hit and half the rest (%d)" % count)


func test_breaking_apart_takes_the_nearest_share_of_the_rest() -> void:
	var mass := await _make_big_mass(ship.global_position + Vector3(0.0, 0.0, 80.0))
	if not check(mass != null and mass.pieces.size() >= 6, "set-up: a sculpture of 6 objects"):
		return
	var size := mass.pieces.size()
	var hit: MassPiece = mass.pieces[0]
	var broken_off := watch(EventBus.objects_broken_off)
	mass.request_break_apart(hit.shapes[0], 0.5)
	await wait_physics(3)
	var count := 0
	for args: Array in broken_off:
		count += (args[1] as Array).size()
	check(count >= 1 + ceili((size - 1) * 0.5), "the hit object and the nearest half of the rest break off (%d of %d)" % [count, size])


## A sculpture of six different objects at [param at] (different, so none of them combine).
func _make_big_mass(at: Vector3) -> SculptureMass:
	var manager := get_mass_manager(world)
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.UP, 0.05)
	for i in manager.hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	if fused.is_empty():
		return null
	var mass := fused[-1][0] as SculptureMass
	var directions := [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]
	for i in EXTRA_OBJECTS.size():
		var extra := spawn_beside(EXTRA_OBJECTS[i], mass, directions[i], 0.05)
		for j in manager.hits_to_fuse:
			extra.body_entered.emit(mass)
		await wait_physics(2)
	return mass


## The height of the ground (the flight controller's ground layers) under [param point], or NAN.
func _ground_height(point: Vector3) -> float:
	var from := Vector3(point.x, 1000.0, point.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2000.0, flight.ground_mask)
	var hit := ship.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"].y if not hit.is_empty() else NAN
