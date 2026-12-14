extends "res://tests/test_case.gd"

## The dash loses the Zurds that follow the ship (plan 2026-12-13-dash-loses-zurds): for
## [member ZurdDirector.dash_lose_time] after the latest dash, Shadows and Pursuit Zurds wander where they
## were, ship attacks give up and nothing spawns near the ship; then they search their way back at
## [member ZurdDirector.lost_return_speed]. The world has no terrain. The ship hovers at 100 m.

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func before_each() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	ship.stamina.recover_rate = 1000.0
	director.start_threat()
	await wait_physics(1)


func test_a_dash_loses_a_shadow_until_the_time_is_up_then_it_searches_back_slowly() -> void:
	director.dash_lose_time = 3.0
	var shadow := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 300.0), director.shadow_role)
	await wait_physics(2)
	check(not director.is_ship_lost(), "set-up: the ship isn't lost before a dash")
	await _dash()
	check(director.is_ship_lost(), "a dash loses the ship")
	check(shadow.is_ship_lost(), "and the Shadow loses it")
	var lost_at := shadow.global_position
	await wait_seconds(shadow.view_lost_time + 0.5)
	check(director.is_ship_lost(), "set-up: still lost")
	check(not shadow.is_swooping(), "out of view past view_lost_time, it doesn't swoop back")
	check(shadow.global_position.distance_to(lost_at) <= shadow.role.home_radius * 2.0 + 5.0,
			"it wanders where it was (%.0f m from there)" % shadow.global_position.distance_to(lost_at))
	var found := await wait_until(func() -> bool: return not director.is_ship_lost(), director.dash_lose_time)
	check(found, "the ship is found again once the time is up")
	await wait_physics(2)
	check(shadow.is_searching(), "and the Shadow searches its way back")
	var fastest := 0.0
	for frame in 60:
		await wait_physics(1)
		if not shadow.is_searching():
			break
		fastest = maxf(fastest, shadow.velocity.length())
	check(fastest > 0.0 and fastest < shadow.swoop_speed * 0.75,
			"slower than its swoop (%.0f m/s, swoop %.0f)" % [fastest, shadow.swoop_speed])


func test_a_second_dash_restarts_the_time() -> void:
	await _dash()
	await wait_seconds(1.0)
	var left := director.get_ship_lost_left()
	check(left < director.dash_lose_time - 0.5, "set-up: the time runs down after the dash (%.1f s left)" % left)
	await _dash()
	check(director.get_ship_lost_left() > director.dash_lose_time - 0.1, "a second dash starts it again from its end")


func test_no_pursuit_wave_comes_while_the_ship_is_lost() -> void:
	director.dash_lose_time = 2.0
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	threat.add(threat.level_scores[3])
	await _dash()
	director._wave_left = 0.0
	director._dispatch_wait_left = 0.0
	await wait_seconds(1.0)
	check(director.is_ship_lost(), "set-up: still lost")
	check(director.get_pursuit_zurds().is_empty(), "a wave due while the ship is lost doesn't come")
	var came := await wait_until(func() -> bool: return not director.get_pursuit_zurds().is_empty(), director.dash_lose_time + 3.0)
	check(came, "it comes once the ship is found")


func test_a_zurd_flying_at_the_ship_gives_up_on_a_dash() -> void:
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	for i in threat.wave_sizes.size():
		threat.wave_sizes[i] = 0
	threat.add(threat.level_scores[5])
	# Behind the ship, so the dash ahead doesn't ram it.
	var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, 100.0))
	zurd.ship_attack_chance = 1.0
	zurd.latch_chance = 1.0
	zurd.set_hostile(true)
	if not check(await wait_until(func() -> bool: return zurd.is_attacking_ship(), 5.0), "set-up: it flies at the ship to latch on"):
		return
	check(ship.flight_controller.dash(), "the ship dashes")
	await wait_physics(2)
	check(not zurd.is_attacking_ship() and not zurd.is_latched(), "it gives up")
	check(not director.may_attack_ship(), "and no Zurd may attack the lost ship")


## Dashes and waits for the dash to end.
func _dash() -> void:
	check(ship.flight_controller.dash(), "the ship dashes")
	await wait_until(func() -> bool: return not ship.flight_controller.is_dashing(), 5.0)
	await wait_physics(1)
