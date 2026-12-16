extends "res://tests/test_case.gd"

## The tougher Zurds of the EK build (plan 2026-11-28-final-thieves-duelists, combining the Thieves and
## Duelists blends of plan 2026-11-28-tougher-zurds-variants), all unlocked or rising with the wanted
## level (plan 2026-12-12-zurd-wanted-level): every Zurd Hostile from level 1, launch stealing from 2,
## charges from 3, latching from 4 (one shared cap by level), and faster hunting, bites and shorter
## stuns toward 5. The world has no terrain; the ship hovers at a height of 100 m.

const OVER_FOOD := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func test_hostile_zurds_hunt_faster_as_the_threat_rises() -> void:
	await _setup()
	var grazer := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	var pursuer := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 300.0), director.pursuit_role)
	await wait_physics(1)
	var own := grazer.movement_component.hunting_speed
	check_equal(grazer.get_hunting_speed(), own, "at Threat 0 a Zurd hunts at its own speed")
	_set_threat(5)
	check(grazer.get_hunting_speed() > own * 1.2, "at Threat 5 it hunts faster")
	check(pursuer.get_hunting_speed() > pursuer.movement_component.hunting_speed, "a Pursuit Zurd too")
	_set_threat(2)
	var middle := grazer.get_hunting_speed()
	check(middle > own and middle < own * grazer.role.full_threat_hunt_boost, "in between at Threat 2")


func test_hostile_bites_get_faster_as_the_threat_rises() -> void:
	await _setup()
	var grazer := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	await wait_physics(1)
	check_equal(grazer.get_hostile_eat_speed(), 1.0, "at Threat 0 a Hostile bite takes the mouth's own time")
	_set_threat(5)
	var bite := grazer.mouth_component.eat_duration / grazer.get_hostile_eat_speed()
	check_near(bite, grazer.full_threat_bite_time, 0.01, "at Threat 5 it takes full_threat_bite_time")


func test_at_full_threat_a_hostile_zurd_steals_a_launch() -> void:
	await _setup()
	_set_threat(5)
	var far := _hostile_zurd(Vector3(-director.steal_reach - 60.0, 0.0, 0.0))
	var thief := _hostile_zurd(Vector3(90.0, 10.0, -40.0))
	await wait_physics(2)
	var obj := _launch()
	check(thief.is_stealing() and thief.get_target() == obj, "the nearest Hostile Zurd goes for the launch")
	check(not far.is_stealing(), "one beyond steal_reach doesn't")
	var eaten := watch(EventBus.object_eaten)
	check(await wait_until_freed(obj, 15.0), "it eats it")
	check(eaten.any(func(args: Array) -> bool: return args[0] == thief), "the thief ate it")
	check(not thief.is_stealing(), "and stops stealing")


func test_a_stunned_zurd_does_not_steal() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(90.0, 10.0, -40.0))
	await wait_physics(2)
	zurd.take_swat(Vector3.RIGHT * 20.0)
	check(zurd.is_stunned(), "set-up: stunned")
	_launch()
	check(not zurd.is_stealing(), "a stunned Zurd can't go for a launch")


func test_below_level_2_launches_are_not_stolen() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -40.0))
	await wait_physics(2)
	_launch()
	check(not zurd.is_hostile and not zurd.is_stealing(), "at level 0 every Zurd is calm and none steals")
	_set_threat(1)
	await wait_physics(2)
	_launch()
	check(zurd.is_hostile and not zurd.is_stealing(), "at level 1 Hostile Zurds hunt but don't steal yet")
	_set_threat(2)
	await wait_physics(2)
	var obj := _launch()
	check(zurd.is_stealing() and zurd.get_target() == obj, "from level 2 the nearest one always steals")


func test_at_full_threat_a_hostile_zurd_latches_on_strains_and_bumps() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 0.0
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0), 1.0)
	var latched := await wait_until(func() -> bool: return zurd.is_latched(), 10.0)
	if not check(latched, "with nothing to eat it goes for the ship and latches on"):
		return
	check(zurd.global_position.distance_to(ship.global_position) <= zurd.latch_distance + zurd.get_body_radius() + 0.5, "close to the ship")
	var shook := await wait_until(func() -> bool: return ship.flight_controller.is_shaking(), 3.0)
	check(shook, "it bumps the ship")
	await wait_seconds(zurd.latch_settle_time + 0.1)
	var offset := ship.to_local(zurd.global_position)
	ship.global_position += Vector3(20.0, 0.0, 0.0)
	await wait_physics(2)
	check(ship.to_local(zurd.global_position).distance_to(offset) < 1.0, "it rides along with the ship")
	await wait_seconds(1.0)
	check(ship.stamina.value > 0.0, "it fills the launch stamina meter")


func test_a_latched_zurd_holds_on_through_swats_rams_and_launches() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	await wait_seconds(10.0)
	check(zurd.is_latched(), "it doesn't let go by itself, even after a long while")
	var swats := zurd.swats
	zurd.take_swat(Vector3.RIGHT * 20.0)
	ship._on_flight_impact(zurd, 100.0, null)
	check(zurd.is_latched() and zurd.swats == swats, "swats and the ship's ramming pass through it")
	var obj := _launch()
	await wait_physics(10)
	check(zurd.is_latched() and zurd.get_target() != obj, "a launch passes through it: it isn't food")
	zurd.expel(ship.global_position)
	check(not zurd.is_latched(), "a cloud's blast clears it")


func test_the_swat_ahead_knocks_the_middle_zurd_off_with_a_swat() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var first := _hostile_zurd(Vector3(30.0, 0.0, -30.0), 1.0)
	if not check(await wait_until(func() -> bool: return first.is_latched(), 10.0), "set-up: the first latched"):
		return
	var second := _hostile_zurd(Vector3(-30.0, 0.0, -30.0), 1.0)
	if not check(await wait_until(func() -> bool: return second.is_latched(), 10.0), "set-up: a second latched"):
		return
	await wait_physics(2)
	check(Zurd.get_middle_latched(get_tree()) == first, "the first one latched is the middle one")
	EventBus.swat_requested.emit(Vector2(0.3, 0.4))
	await wait_physics(2)
	check(first.is_latched() and second.is_latched(), "a swat aimed elsewhere passes through")
	var swats := first.swats
	EventBus.swat_requested.emit(ButtonSwatInput.VIEW_CENTER)
	await wait_physics(2)
	check(not first.is_latched(), "the swat straight ahead knocks the middle Zurd off")
	check_equal(first.swats, swats + 1, "and it takes a swat")
	check(second.is_latched(), "an edge Zurd stays on")
	var edge_slot := second.get_latch_slot()
	await wait_seconds(second.latch_settle_time + 0.2)
	check_equal(second.get_latch_slot(), edge_slot, "and stays at its edge: the middle is left clear")
	check(Zurd.get_middle_latched(get_tree()) == null, "nobody holds the middle")
	var edge_swats := second.swats
	EventBus.swat_requested.emit(ButtonSwatInput.VIEW_CENTER)
	await wait_physics(2)
	check(second.is_latched() and second.swats == edge_swats, "so the swat ahead passes the edge Zurd by")
	var third := _hostile_zurd(Vector3(0.0, 20.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return third.is_latched(), 10.0), "set-up: a third latched"):
		return
	await wait_physics(2)
	check_equal(third.get_latch_slot(), 0, "the next Zurd to latch on takes the empty middle")


func test_no_launching_while_a_zurd_is_latched_on() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var station: LaunchStation = ship.get_node(^"Stations/StationLaunch")
	var launches := watch(EventBus.object_launched)
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	launches.clear()
	await tap(station.fire_action)
	await wait_physics(2)
	check(launches.is_empty(), "the launch button does nothing while a Zurd is latched on")
	zurd.expel(ship.global_position)
	await tap(station.fire_action)
	await wait_physics(2)
	check_equal(launches.size(), 1, "once it's gone the ship launches again")


func test_each_latch_sits_a_little_differently() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	var roll := zurd.latch_jitter
	check(absf(roll.x) <= 1.0 and absf(roll.y) <= 1.0 and roll != Vector2.ZERO, "it rolls where it sits as it latches on")
	var camera := ship.camera
	var size := camera.get_viewport().get_visible_rect().size
	var half_height := size.y * 0.5
	for slot in 2:
		zurd.latch_jitter = Vector2.ZERO
		var plain := camera.unproject_position(camera.global_transform * zurd.get_latch_spot(camera, slot))
		zurd.latch_jitter = Vector2.ONE
		var moved := camera.unproject_position(camera.global_transform * zurd.get_latch_spot(camera, slot))
		var limit := zurd.latch_middle_shift * sqrt(2.0) if slot == 0 else Vector2(zurd.latch_edge_slide, zurd.latch_edge_peek).length()
		var shift := plain.distance_to(moved) / half_height
		check(shift > 0.01 and shift <= limit + 0.01, "slot %d: a roll moves it, but no further than its limits (%.2f)" % [slot, shift])
	zurd.latch_jitter = roll
	await wait_physics(10)
	check_equal(zurd.latch_jitter, roll, "and keeps its roll while it holds on")


func test_the_first_latched_zurd_covers_the_middle_of_the_view() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	zurd.latch_jitter = Vector2.ZERO
	await wait_seconds(zurd.latch_settle_time + 0.2)
	check_equal(zurd.get_latch_slot(), 0, "the first one latched takes the middle")
	var camera := ship.camera
	var size := camera.get_viewport().get_visible_rect().size
	var middle := camera.unproject_position(zurd.global_position)
	check_near(middle / size, Vector2(0.5, 0.5), 0.02, "it sits in the middle of the view")
	var up := camera.global_basis.y * zurd.get_body_radius()
	var cover := absf(camera.unproject_position(zurd.global_position + up).y - camera.unproject_position(zurd.global_position - up).y) / size.y
	check_near(cover, zurd.latch_cover, 0.05, "covering latch_cover of the view's height (%.2f)" % cover)
	check(camera.global_position.direction_to(zurd.global_position).dot(-zurd.global_basis.z) < -0.99, "facing the camera")
	ship.rotate_y(0.8)
	ship.global_position += Vector3(30.0, 5.0, 0.0)
	await wait_physics(2)
	check_near(camera.unproject_position(zurd.global_position) / size, Vector2(0.5, 0.5), 0.02, "and stays there as the ship moves and turns")


func test_later_zurds_sit_at_random_edge_spots_and_keep_them() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var first := _hostile_zurd(Vector3(30.0, 0.0, -30.0), 1.0)
	if not check(await wait_until(func() -> bool: return first.is_latched(), 10.0), "set-up: the first latched"):
		return
	first.shake_off_dodges = Vector2i(1, 1)
	first._dodges_to_shake = 1
	var second := _hostile_zurd(Vector3(-30.0, 0.0, -30.0), 1.0)
	second.shake_off_dodges = Vector2i(3, 3)
	if not check(await wait_until(func() -> bool: return second.is_latched(), 10.0), "set-up: a second latched"):
		return
	second._dodges_to_shake = 3
	second.latch_jitter = Vector2.ZERO
	await wait_seconds(second.latch_settle_time + 0.2)
	var slot := second.get_latch_slot()
	check(slot >= 1 and slot <= Zurd.LATCH_EDGE_SPOTS, "the second takes an edge or corner spot (%d)" % slot)
	var camera := ship.camera
	var size := camera.get_viewport().get_visible_rect().size
	var at := camera.unproject_position(second.global_position) / size
	check(_on_border(at), "its middle on the view's border, so part of it shows (%.2f, %.2f)" % [at.x, at.y])
	var seen := {}
	for i in 30:
		director.on_unlatched(second)
		director.on_latched(second)
		seen[director.get_latch_slot(second)] = true
	check(seen.size() > 2 and seen.keys().all(func(s: int) -> bool: return s >= 1 and s <= Zurd.LATCH_EDGE_SPOTS), "which spot it takes is random: %s" % [seen.keys()])
	director.on_unlatched(second)
	director.on_latched(second)
	slot = director.get_latch_slot(second)
	await wait_seconds(second.latch_settle_time + 0.2)
	at = camera.unproject_position(second.global_position) / size
	ship.flight_controller.dodge(1.0)
	await wait_physics(2)
	check(not first.is_latched(), "set-up: the first is shaken off")
	await wait_seconds(second.latch_settle_time + 0.2)
	check_equal(second.get_latch_slot(), slot, "the second keeps its spot: nobody moves into the middle")
	check(camera.unproject_position(second.global_position).distance_to(at * size) / size.y < 0.03, "and stays where it was")


func test_it_takes_one_to_three_dodges_to_shake_a_latched_zurd_off_with_a_swat() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	var needed: int = zurd._dodges_to_shake
	check(needed >= zurd.shake_off_dodges.x and needed <= zurd.shake_off_dodges.y, "it rolls its dodges to shake off within shake_off_dodges (%d)" % needed)
	var flight := ship.flight_controller
	for i in needed - 1:
		flight.dodge(1.0 if i % 2 == 0 else -1.0)
		await wait_physics(3)
		check(zurd.is_latched(), "dodge %d of %d doesn't free the ship yet" % [i + 1, needed])
	var swats := zurd.swats
	flight.dodge(1.0)
	await wait_physics(2)
	check(not zurd.is_latched(), "the last dodge shakes it off")
	check_equal(zurd.swats, swats + 1, "and it takes a swat")
	check(zurd.is_stunned(), "stunned")
	await wait_seconds(0.5)
	check(not zurd.is_latched(), "it doesn't latch straight back on")


func test_latched_zurds_tend_to_need_different_dodge_counts() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var first := _hostile_zurd(Vector3(30.0, 0.0, -30.0), 1.0)
	first.shake_off_dodges = Vector2i(1, 2)
	if not check(await wait_until(func() -> bool: return first.is_latched(), 10.0), "set-up: the first latched"):
		return
	var second := _hostile_zurd(Vector3(-30.0, 0.0, -30.0), 1.0)
	second.shake_off_dodges = Vector2i(1, 2)
	if not check(await wait_until(func() -> bool: return second.is_latched(), 10.0), "set-up: a second latched"):
		return
	check(first._dodges_to_shake != second._dodges_to_shake, "the second rolls a count the first doesn't have left")
	ship.flight_controller.dodge(1.0)
	await wait_physics(3)
	check(first.is_latched() != second.is_latched(), "so one dodge shakes off one of them, not both")


func test_latched_zurds_have_spots_on_every_edge_and_corner() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(300.0, 0.0, 0.0))
	await wait_physics(1)
	check(director.threat.latcher_caps[ZurdThreat.MAX_LEVEL] <= 1 + Zurd.LATCH_EDGE_SPOTS, "no more latch on at once than there are spots: the middle and eight around it")
	var camera := ship.camera
	var size := camera.get_viewport().get_visible_rect().size
	var seen: Array[Vector2] = []
	for slot in range(1, 9):
		var at := camera.unproject_position(camera.global_transform * zurd.get_latch_spot(camera, slot)) / size
		var on_border := is_zero_approx(snappedf(at.x, 0.01)) or is_equal_approx(snappedf(at.x, 0.01), 1.0) \
				or is_zero_approx(snappedf(at.y, 0.01)) or is_equal_approx(snappedf(at.y, 0.01), 1.0)
		check(on_border, "slot %d sits on the view's border (%.2f, %.2f)" % [slot, at.x, at.y])
		check(seen.all(func(other: Vector2) -> bool: return other.distance_to(at) > 0.1), "slot %d has a spot of its own" % slot)
		seen.append(at)


func test_vertical_dodges_count_toward_the_shake_off() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	zurd.shake_off_dodges = Vector2i(2, 2)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	ship.flight_controller.dodge_vertical(-1.0)
	await wait_physics(3)
	check(zurd.is_latched(), "one dodge down isn't enough")
	ship.flight_controller.dodge_vertical(1.0)
	await wait_physics(2)
	check(not zurd.is_latched() and zurd.is_stunned(), "a second, up, shakes it off with a swat")


func test_a_dash_dispatches_every_latched_zurd_at_once() -> void:
	await _setup()
	_set_threat(5)
	director.threat.ship_attacker_caps[5] = 2
	ship.stamina.recover_rate = 1000.0
	var zurds: Array[Zurd] = [_hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0), _hostile_zurd(Vector3(-40.0, 0.0, -40.0), 1.0)]
	for zurd in zurds:
		zurd.shake_off_dodges = Vector2i(3, 3)
	var both := await wait_until(func() -> bool: return zurds.all(func(z: Zurd) -> bool: return z.is_latched()), 15.0)
	if not check(both, "set-up: two Zurds latched on"):
		return
	var flight := ship.flight_controller
	check(flight.dash(), "the ship dashes")
	await wait_physics(2)
	# Plan 2026-12-13-tuning-batch: the dash is the ultimate.
	for zurd in zurds:
		check(not zurd.is_latched(), "it throws each one off")
		check(zurd.is_dispatched(), "dispatching it")
	await wait_seconds(1.0)
	for zurd in zurds:
		check(zurd.global_position.distance_to(ship.global_position) > 40.0, "and leaves it behind")


func test_ramming_counts_a_swat_but_dashing_into_a_zurd_dispatches_it() -> void:
	# Plan 2026-12-13-tuning-batch.
	await _setup()
	ship.stamina.recover_rate = 1000.0
	var dispatched: Array = []
	listen(EventBus.zurd_dispatched, func(z: Node3D) -> void: dispatched.append(z))
	var rammed := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -300.0))
	ship._on_flight_impact(rammed, 0.0, null)
	check_equal(rammed.swats, 1, "an ordinary ram counts one swat")
	check(not rammed.is_dispatched(), "and doesn't dispatch it")
	var dashed := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -600.0))
	dashed.take_swat(Vector3.RIGHT)
	check(dashed.is_swat_immune(), "set-up: a swat just now leaves it stunned and immune")
	check(ship.flight_controller.dash(), "the ship dashes")
	ship._on_flight_impact(dashed, 0.0, null)
	check(dashed.is_dispatched(), "dashing into it dispatches it at once, stunned or not")
	check(dispatched.has(dashed), "and counts as a dispatch")


func test_a_dash_leaves_a_shadow_behind() -> void:
	await _setup()
	var shadow := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -60.0), director.shadow_role)
	await wait_physics(2)
	shadow.global_position = shadow.get_ship_spot()
	await wait_seconds(1.0)
	var shadow_start := shadow.global_position
	var ship_start := ship.global_position
	var ahead := -ship.global_basis.z
	var flight := ship.flight_controller
	check(flight.dash(), "the ship dashes")
	while flight.is_dashing():
		await wait_physics(1)
	var ship_moved := (ship.global_position - ship_start).dot(ahead)
	var shadow_moved := (shadow.global_position - shadow_start).dot(ahead)
	check(shadow_moved < ship_moved - flight.dash_distance * 0.5,
			"a Shadow moving along with the ship doesn't keep pace with a dash (ship %.0f m, Shadow %.0f m)" % [ship_moved, shadow_moved])


func test_a_charge_misses_a_dodging_ship() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0), 0.0)
	if not check(await wait_until(func() -> bool: return zurd.is_charging(), 5.0), "set-up: charging"):
		return
	# One long, short dodge, so the ship is dodging whenever the charge arrives.
	var flight := ship.flight_controller
	flight.dodge_time = 30.0
	flight.dodge_distance = 1.0
	flight.dodge(1.0)
	var arrived := await wait_until(func() -> bool: return zurd.is_bouncing_back(), 10.0)
	check(arrived, "the charge arrives and it bounces back")
	check(not flight.is_shaking(), "but the bump misses: no shake")


func test_below_level_3_zurds_leave_the_ship_alone() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	for level in [0, 1, 2]:
		_set_threat(level)
		await wait_seconds(2.5)
		check(not zurd.is_attacking_ship() and not zurd.is_latched() and not zurd.is_charging(), "no ship attack at level %d" % level)


func test_level_3_unlocks_charges_and_latching() -> void:
	# Latching from 3 since plan 2026-12-14-latch-at-level-3.
	await _setup()
	_set_threat(3)
	ship.get_node(^"Stations/ArsenalDrain").process_mode = Node.PROCESS_MODE_DISABLED
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0), 0.0)
	var charged := await wait_until(func() -> bool: return zurd.is_charging(), 5.0)
	check(charged, "at level 3 it charges the ship")
	var other := _hostile_zurd(Vector3(-60.0, 0.0, -60.0), 1.0)
	var latching := await wait_until(func() -> bool: return other.is_attacking_ship() or other.is_latched(), 5.0)
	check(latching, "and one may latch on")
	check_equal(director.threat.get_latcher_cap(), 1, "one latcher at a time")
	_set_threat(2)
	var third := _hostile_zurd(Vector3(0.0, 0.0, -90.0), 1.0)
	await wait_seconds(2.5)
	check(not third.is_attacking_ship() and not third.is_latched() and not third.is_charging(), "but not at level 2")


func test_stuns_get_shorter_as_the_threat_rises() -> void:
	await _setup()
	var zurd := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	await wait_physics(1)
	check_equal(zurd.get_stun_time(), zurd.stun_time, "at Threat 0 a swat stuns as long as ever")
	_set_threat(5)
	await wait_physics(2)
	check(zurd.get_stun_time() < zurd.stun_time, "at Threat 5 stuns are shorter")
	check_equal(zurd.dispatch_swats, 3, "but three swats still dispatch it")
	check_equal(zurd.sight_component.sight_radius, zurd.role.sight_radius, "its sight doesn't widen (the Raiders blend was dropped)")


func test_every_zurd_follows_the_wanted_level() -> void:
	await _setup()
	var zurd := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	var shadow := director.spawn_zurd(ship.global_position + Vector3(-300.0, 0.0, 0.0), director.shadow_role)
	await wait_physics(2)
	check(not zurd.is_hostile and not shadow.is_hostile, "at level 0 every Zurd is calm")
	zurd.set_hostile(true)
	await wait_physics(2)
	check(not zurd.is_hostile, "and one can't stay Hostile by itself")
	_set_threat(1)
	await wait_physics(2)
	check(zurd.is_hostile and shadow.is_hostile, "from level 1 every Zurd is Hostile, whatever its role")
	var late := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 300.0))
	await wait_physics(2)
	check(late.is_hostile, "a Zurd spawned while the level is up arrives Hostile")
	director.threat.quiet_time = 0.0
	director.threat.drop_hold = 0.0
	director.threat.decay_rate = 1000.0
	var calmed := await wait_until(func() -> bool: return director.get_threat_level() == 0 and not zurd.is_hostile, 2.0)
	check(calmed, "when the level drains to 0, it calms")
	check(not shadow.is_hostile and not late.is_hostile, "and so does every other Zurd, together")


func test_a_latched_zurd_lets_go_when_the_level_drains_to_0() -> void:
	await _setup()
	_set_threat(5)
	ship.stamina.recover_rate = 1000.0
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	director.threat.quiet_time = 0.0
	director.threat.drop_hold = 0.0
	director.threat.decay_rate = 1000.0
	var let_go := await wait_until(func() -> bool: return not zurd.is_latched(), 2.0)
	check(let_go and not zurd.is_hostile, "at level 0 it calms and lets go of the ship")
	check_equal(zurd.swats, 0, "without a swat")


func test_at_full_threat_a_hostile_zurd_charges_bumps_and_bounces_back() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0), 0.0)
	var charged := await wait_until(func() -> bool: return zurd.is_charging(), 5.0)
	if not check(charged, "with nothing to eat it charges the ship"):
		return
	var start := ship.global_position
	var bumped := await wait_until(func() -> bool: return ship.flight_controller.is_shaking(), 10.0)
	check(bumped, "and bumps it")
	check(zurd.is_bouncing_back(), "then bounces back")
	await wait_physics(10)
	check(ship.global_position.distance_to(start) > 0.1, "the bump shoves the ship")
	var away := await wait_until(func() -> bool: return not zurd.is_bouncing_back(), 10.0)
	check(away and zurd.global_position.distance_to(ship.global_position) >= zurd.bounce_back_distance - 5.0, "to bounce_back_distance")
	await wait_seconds(1.0)
	check(not zurd.is_charging(), "and waits before charging again")


func test_a_charge_flies_at_the_threat_boosted_hunting_speed() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(90.0, 0.0, -90.0), 0.0)
	if not check(await wait_until(func() -> bool: return zurd.is_charging(), 5.0), "set-up: charging"):
		return
	var fastest := 0.0
	while zurd.is_charging() and zurd.global_position.distance_to(ship.global_position) > 60.0:
		await wait_physics(1)
		fastest = maxf(fastest, zurd.velocity.length())
	check(fastest > zurd.movement_component.hunting_speed * 1.2,
			"at Threat 5 a charge is faster than the Zurd's own hunting speed (%.0f m/s, own %.0f)" % [fastest, zurd.movement_component.hunting_speed])
	check(fastest <= zurd.get_hunting_speed() + 1.0, "up to its Threat-boosted hunting speed (%.0f m/s)" % zurd.get_hunting_speed())


func test_latches_and_charges_share_one_cap() -> void:
	await _setup()
	_set_threat(5)
	director.threat.ship_attacker_caps[5] = 1
	var latcher := _hostile_zurd(Vector3(100.0, 0.0, -80.0), 1.0)
	var charger := _hostile_zurd(Vector3(-100.0, 0.0, -80.0), 0.0)
	var most := 0
	var kinds := {}
	for frame in 600:
		await wait_physics(1)
		most = maxi(most, director.get_ship_attacker_count())
		if latcher.is_attacking_ship() or latcher.is_latched():
			kinds["latch"] = true
		if charger.is_charging():
			kinds["charge"] = true
	check_equal(most, 1, "one ship attacker at most, latching or charging")
	check(not kinds.is_empty(), "set-up: one of them attacked")


func test_an_attack_is_a_latch_or_a_charge_by_latch_chance() -> void:
	await _setup()
	_set_threat(5)
	var latcher := _hostile_zurd(Vector3(100.0, 0.0, -80.0), 1.0)
	check(await wait_until(func() -> bool: return latcher.is_attacking_ship() or latcher.is_latched(), 5.0), "latch_chance 1: it goes to latch on")
	check(not latcher.is_charging(), "and doesn't charge")
	latcher.queue_free()
	var charger := _hostile_zurd(Vector3(-100.0, 0.0, -80.0), 0.0)
	check(await wait_until(func() -> bool: return charger.is_charging(), 5.0), "latch_chance 0: it charges")
	check(not charger.is_attacking_ship() and not charger.is_latched(), "and doesn't latch")

func test_a_swat_stops_a_charge() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(100.0, 0.0, -80.0), 0.0)
	if not check(await wait_until(func() -> bool: return zurd.is_charging(), 5.0), "set-up: charging"):
		return
	zurd.take_swat(Vector3.RIGHT * 20.0)
	check(not zurd.is_charging() and zurd.is_stunned(), "a swat stuns it and stops the charge")


func test_a_ship_attack_gives_up_when_the_ship_gets_away() -> void:
	await _setup()
	_set_threat(5)
	var charger := _hostile_zurd(Vector3(90.0, 0.0, -90.0), 0.0)
	if not check(await wait_until(func() -> bool: return charger.is_charging(), 5.0), "set-up: charging"):
		return
	ship.global_position += Vector3(0.0, 0.0, -1000.0)
	await wait_physics(2)
	check(not charger.is_charging(), "a charger that loses sight of the ship gives up")
	check_equal(director.get_ship_attacker_count(), 0, "and frees its place among the attackers")
	await wait_seconds(1.0)
	check(not charger.is_charging(), "then waits before trying again")


func test_a_ship_attack_gives_up_after_a_while() -> void:
	await _setup()
	_set_threat(5)
	var latcher := _hostile_zurd(Vector3(90.0, 0.0, -90.0), 1.0)
	latcher.ship_attack_give_up_time = 0.3
	if not check(await wait_until(func() -> bool: return latcher.is_attacking_ship(), 5.0), "set-up: going for the ship"):
		return
	var gave_up := await wait_until(func() -> bool: return not latcher.is_attacking_ship(), 1.0)
	check(gave_up and not latcher.is_latched(), "one that hasn't reached the ship in ship_attack_give_up_time gives up")


## A Grazer at [param offset] from the ship, Hostile while the wanted level is up, that attacks the ship
## at its first try once the level allows. A [param latch_chance] of 0 or more fixes the kind of ship
## attack it makes once latching is unlocked (1: latch, 0: charge).
func _hostile_zurd(offset: Vector3, latch_chance := -1.0) -> Zurd:
	var zurd := director.spawn_zurd(ship.global_position + offset)
	zurd.ship_attack_chance = 1.0
	zurd.set_hostile(director.get_threat_level() > 0)
	if latch_chance >= 0.0:
		zurd.latch_chance = latch_chance
	return zurd


## Launches a random object from the ship and returns it.
func _launch() -> RigidBody3D:
	var launched: Array = []
	listen(EventBus.object_launched, func(obj: RigidBody3D) -> void: launched.append(obj))
	(ship.get_node(^"LaunchMuzzle") as LaunchObjectComponent).launch_object(null)
	return launched[-1] if not launched.is_empty() else null


## Puts the Threat at [param level], held there: no decay and no Pursuit waves.
func _set_threat(level: int) -> void:
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	for i in threat.wave_sizes.size():
		threat.wave_sizes[i] = 0
	threat.reset()
	threat.add(threat.level_scores[level])


func _setup() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	director.start_threat()
	await wait_physics(1)


## True when [param at] (a point on screen, 0 to 1 across) is on the view's border.
func _on_border(at: Vector2) -> bool:
	return absf(at.x) < 0.03 or absf(at.x - 1.0) < 0.03 or absf(at.y) < 0.03 or absf(at.y - 1.0) < 0.03


func test_at_the_latch_level_only_one_zurd_latches_on() -> void:
	# Plan 2026-12-14-difficulty-floor.
	await _setup()
	_set_threat(director.threat.latch_level)
	ship.stamina.recover_rate = 1000.0
	# Not a drain test: no arsenal drain, which trips a headless-renderer error on long latches.
	ship.get_node(^"Stations/ArsenalDrain").process_mode = Node.PROCESS_MODE_DISABLED
	var zurds: Array[Zurd] = [_hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0), _hostile_zurd(Vector3(-40.0, 0.0, -40.0), 1.0)]
	var most := 0
	var latched := false
	for frame in 480:
		await wait_physics(1)
		most = maxi(most, director.get_latcher_count())
		latched = latched or zurds.any(func(z: Zurd) -> bool: return z.is_latched())
	check(latched, "set-up: one latched on")
	check_equal(most, 1, "but never more than one at once")


func test_from_the_latch_level_a_shadow_may_pick_the_ship_over_food() -> void:
	# Plan 2026-12-14-more-latches: a role's ship_over_food_chance lets it skip food it sees.
	await _setup()
	_set_threat(director.threat.latch_level)
	ship.stamina.recover_rate = 1000.0
	ship.get_node(^"Stations/ArsenalDrain").process_mode = Node.PROCESS_MODE_DISABLED
	var food: Array = [spawn_object(OVER_FOOD, ship.global_position + Vector3(60.0, 0.0, -100.0))]
	var role := director.shadow_role.duplicate() as ZurdRole
	role.ship_over_food_chance = 1.0
	var zurd := director.spawn_zurd(ship.global_position + Vector3(60.0, 0.0, -60.0), role)
	zurd.ship_attack_chance = 1.0
	zurd.set_hostile(true)
	var went := await wait_until(func() -> bool: return is_instance_valid(food[0]) and ObjectTracker.is_trackable(food[0]) and (zurd.is_attacking_ship() or zurd.is_latched() or zurd.is_charging()), 6.0)
	check(went, "with food in sight, it goes for the ship while the food is still there")


func test_below_the_latch_level_and_for_a_grazer_food_comes_first() -> void:
	# Plan 2026-12-14-more-latches.
	await _setup()
	_set_threat(director.threat.latch_level - 1)
	var role := director.shadow_role.duplicate() as ZurdRole
	role.ship_over_food_chance = 1.0
	var shadow := director.spawn_zurd(ship.global_position + Vector3(60.0, 0.0, -60.0), role)
	shadow.ship_attack_chance = 1.0
	shadow.set_hostile(true)
	var food: Array = [spawn_object(OVER_FOOD, shadow.global_position + Vector3(0.0, 0.0, -40.0))]
	var attacked := await wait_until(func() -> bool: return is_instance_valid(food[0]) and ObjectTracker.is_trackable(food[0]) and (shadow.is_attacking_ship() or shadow.is_charging()), 4.0)
	check(not attacked, "below the latch level a Shadow with food in sight doesn't attack the ship while the food lasts")
	check_equal(director.grazer_role.ship_over_food_chance, 0.0, "and a Grazer never skips food")
