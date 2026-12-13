extends "res://tests/test_case.gd"

## The ship's HUD and bank (plan 2026-11-26-compass-cloud-marker-and-bank):
## - The compass's N follows north (the ship's spawn facing) along the arc. It stops at an end past
##   90° and fades toward straight behind.
## - Every sculpture holding a launched object gets a marker on the frame's edge while it's off screen,
##   more see-through when close. Not for sculptures with no launched object, nor clouds.
## - Turning banks the cockpit interior into the turn while the camera stays level.
## The world has no terrain.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

var world: Node3D
var ship: PlayerShip
var hud: ShipHud


func before_each() -> void:
	world = await load_world(false)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	ship.global_rotation = Vector3.ZERO
	hud = ship.get_node(^"ShipHud") as ShipHud
	hud.set_north(Vector3.FORWARD)
	await wait_physics(2)


# ==============================================================================
# EXHAUSTION
# ==============================================================================

func test_exhaustion_pulses_a_red_vignette() -> void:
	# Plan 2026-12-13-tuning-batch.
	var vignette := hud.get_node(^"ExhaustVignette") as ColorRect
	check(not ship.stamina.is_exhausted and hud.get_vignette_strength() == 0.0 and not vignette.visible,
			"no vignette while the ship isn't exhausted")
	ship.stamina.recover_rate = 0.0
	ship.stamina.add_strain(ship.stamina.max_stamina * 2.0)
	check(ship.stamina.is_exhausted, "set-up: exhausted")
	var most := 0.0
	for frame in 90:
		await wait_frames(1)
		most = maxf(most, hud.get_vignette_strength())
		if vignette.visible:
			break
	check(vignette.visible, "exhausted, the vignette shows")
	check(most > 0.0 and most <= hud.exhausted_screen_alpha + 0.001, "pulsing up to exhausted_screen_alpha")


# ==============================================================================
# COMPASS
# ==============================================================================

func test_north_is_the_ships_spawn_facing() -> void:
	var fresh := ShipHud.new()
	fresh.ship = ship
	ship.add_child(fresh)
	await wait_frames(2)
	check_near(fresh.north, -ship.global_basis.z, 0.001, "north is where the ship faced on its first frame")
	fresh.queue_free()


func test_the_n_follows_north_along_the_arc() -> void:
	check_near(hud.get_compass_position(), 0.0, 0.001, "north ahead: the N is in the middle")
	check_near(hud.get_compass_alpha(), hud.north_color.a, 0.001, "at full strength")
	ship.global_rotation = Vector3(0.0, deg_to_rad(-45.0), 0.0)
	check_near(hud.get_compass_position(), -0.5, 0.01, "turned 45° right: north is halfway to the left end")
	ship.global_rotation = Vector3(0.0, deg_to_rad(45.0), 0.0)
	check_near(hud.get_compass_position(), 0.5, 0.01, "turned 45° left: halfway to the right end")
	ship.global_rotation = Vector3(0.0, deg_to_rad(-90.0), 0.0)
	check_near(hud.get_compass_position(), -1.0, 0.01, "90°: at the end")


func test_past_the_arc_the_n_stays_at_the_end_and_fades() -> void:
	ship.global_rotation = Vector3(0.0, deg_to_rad(-135.0), 0.0)
	check_near(hud.get_compass_position(), -1.0, 0.001, "past 90° it stays at the end")
	var halfway := hud.get_compass_alpha()
	check(halfway < hud.north_color.a and halfway > hud.north_behind_alpha, "and is fainter")
	ship.global_rotation = Vector3(0.0, deg_to_rad(179.0), 0.0)
	check_near(hud.get_compass_alpha(), hud.north_behind_alpha, 0.01, "faintest with north straight behind")


func test_the_arc_hugs_the_top_and_dips_in_the_middle() -> void:
	var screen := Vector2(1920.0, 1080.0)
	var left := hud.get_arc_point(-1.0, screen)
	var middle := hud.get_arc_point(0.0, screen)
	var right := hud.get_arc_point(1.0, screen)
	check_near(right.x - left.x, screen.x * hud.arc_width, 0.5, "the arc spans its share of the width")
	check(middle.y > left.y and middle.y > right.y, "it curves down from its ends")
	check(middle.y < screen.y * 0.1, "and stays near the top")


func test_the_arc_breaks_around_the_n_which_is_brighter_than_the_line() -> void:
	check(hud.north_color.a > hud.arc_color.a, "the N is more opaque than the arc")
	var screen := Vector2(1920.0, 1080.0)
	for angle in [0.0, -30.0, 60.0]:
		ship.global_rotation = Vector3(0.0, deg_to_rad(angle), 0.0)
		var n_x := hud.get_arc_point(hud.get_compass_position(), screen).x
		var clearance := hud.get_north_clearance(screen)
		var pieces := hud.get_arc_pieces(screen)
		check_equal(pieces.size(), 2, "the arc runs on both sides of the N (turned %d°)" % angle)
		var nearest := INF
		for piece in pieces:
			for point in piece:
				nearest = minf(nearest, absf(point.x - n_x))
		check(nearest >= clearance - 0.5, "and stops short of it with room to spare (turned %d°)" % angle)


# ==============================================================================
# SCULPTURE MARKERS
# ==============================================================================

func test_an_off_screen_sculpture_holding_a_launched_object_gets_a_marker() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, 60.0), true)
	check(mass.has_launched_object, "set-up: the sculpture knows it holds a launched object")
	await wait_frames(2)
	var marker := _marker_for(mass)
	check(not marker.is_empty(), "a sculpture behind the ship is marked")
	if marker.is_empty():
		return
	check(not marker.on_screen, "as off screen")
	var screen := (hud.get_node(^"Canvas") as Control).size
	var at: Vector2 = marker.position
	check(Rect2(Vector2.ZERO, screen).has_point(at), "inside the frame")
	var edge_gap := minf(minf(at.x, screen.x - at.x), minf(at.y, screen.y - at.y))
	check(edge_gap < screen.y * 0.05, "hugging its edge")


func test_an_on_screen_sculpture_gets_a_marker_above_it() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0), true)
	await wait_frames(2)
	var marker := _marker_for(mass)
	if not check(not marker.is_empty(), "a sculpture in view is marked too"):
		return
	check(marker.on_screen, "as on screen")
	var middle := get_viewport().get_camera_3d().unproject_position(mass.get_global_center_of_mass())
	var at: Vector2 = marker.position
	check(absf(at.x - middle.x) < 1.0 and at.y < middle.y, "floating just above its middle")


func test_a_sculpture_with_no_launched_object_has_no_marker() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, 60.0), false)
	await wait_frames(2)
	check(not mass.has_launched_object, "set-up: nothing launched in it")
	check(_marker_for(mass).is_empty(), "it isn't marked")


func test_a_marker_goes_when_its_sculpture_becomes_a_cloud() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, 60.0), true)
	await wait_frames(2)
	check(not _marker_for(mass).is_empty(), "set-up: marked")
	mass.force_cloud()
	await wait_frames(2)
	check(_marker_for(mass).is_empty(), "a cloud isn't marked")


func test_closer_markers_are_more_see_through_but_never_vanish() -> void:
	check_near(hud.get_marker_alpha(5.0), hud.near_alpha, 0.001, "close: faintest")
	check(hud.near_alpha > 0.0, "but still visible")
	check_near(hud.get_marker_alpha(1000.0), hud.far_alpha, 0.001, "far: full strength")
	var middle := hud.get_marker_alpha((hud.near_distance + hud.far_distance) * 0.5)
	check(middle > hud.near_alpha and middle < hud.far_alpha, "in between in between")


# ==============================================================================
# BANK
# ==============================================================================

func test_turning_banks_the_interior_into_the_turn_and_the_view_stays_level() -> void:
	var controller := ship.flight_controller
	var interior := ship.get_node(^"Cockpit/Interior") as Node3D
	hold(&"ship_turn_left")
	await wait_seconds(1.0)
	check(interior.rotation.z > deg_to_rad(controller.max_bank_degrees * 0.8), "turning left leans the left side down")
	check_near(ship.camera.global_basis.x.y, 0.0, 0.0001, "the camera doesn't roll")
	release(&"ship_turn_left")
	hold(&"ship_turn_right")
	await wait_seconds(1.0)
	check(interior.rotation.z < -deg_to_rad(controller.max_bank_degrees * 0.8), "turning right leans the right side down")
	release(&"ship_turn_right")
	await wait_seconds(1.5)
	check_near(interior.rotation.z, 0.0, deg_to_rad(1.0), "with no turn it eases back to level")


# ==============================================================================

func _marker_for(mass: SculptureMass) -> Dictionary:
	for marker in hud.get_markers():
		if marker.mass == mass:
			return marker
	return {}


func _make_sculpture(at: Vector3, launched: bool) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	if launched:
		first.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	for i in get_mass_manager(world).hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	return fused[-1][0]


func test_the_wanted_level_shows_as_pips_that_pulse_when_it_rises() -> void:
	# Plan 2026-12-12-zurd-wanted-level: the Threat Level as lit pips, a placeholder look.
	check_equal(hud.wanted_level, 0, "it starts at level 0")
	EventBus.threat_level_changed.emit(2)
	check_equal(hud.wanted_level, 2, "it follows the level")
	await wait_physics(3)
	check(hud.get_pip_scale(1) > 1.0, "a newly lit pip pulses")
	await wait_seconds(hud.pip_pulse_time + 0.1)
	check_equal(hud.get_pip_scale(1), 1.0, "then settles")
	EventBus.threat_level_changed.emit(0)
	check_equal(hud.wanted_level, 0, "and goes back down with it")
