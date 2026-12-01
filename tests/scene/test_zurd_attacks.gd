extends "res://tests/test_case.gd"

## The tougher Zurds of the EK build (plan 2026-11-28-final-thieves-duelists, combining the Thieves and
## Duelists blends of plan 2026-11-28-tougher-zurds-variants), all rising with the Threat Level: faster
## hunting and bites, launch stealing, ship attacks (latching on or charging, one shared cap), harder to
## drive off, dodging and grudges. The world has no terrain; the ship hovers at a height of 100 m.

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


func test_at_threat_0_launches_are_not_stolen() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -40.0))
	await wait_physics(2)
	_launch()
	check(not zurd.is_stealing(), "no steal at Threat 0")


func test_a_calm_zurd_never_steals() -> void:
	await _setup()
	_set_threat(5)
	var zurd := director.spawn_zurd(ship.global_position + Vector3(60.0, 0.0, -40.0))
	await wait_physics(2)
	_launch()
	check(not zurd.is_hostile and not zurd.is_stealing(), "only Hostile Zurds steal")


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
	var offset := ship.to_local(zurd.global_position)
	ship.global_position += Vector3(20.0, 0.0, 0.0)
	await wait_physics(2)
	check(ship.to_local(zurd.global_position).distance_to(offset) < 1.0, "it rides along with the ship")
	await wait_seconds(1.0)
	check(ship.stamina.value > 0.0, "it fills the launch stamina meter")


func test_a_latched_zurd_lets_go_after_its_time_and_waits() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	zurd.latch_time = 0.5
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	check(await wait_until(func() -> bool: return not zurd.is_latched(), 2.0), "it lets go after latch_time")
	await wait_seconds(1.0)
	check(not zurd.is_latched() and not zurd.is_attacking_ship(), "and doesn't come straight back")


func test_a_swat_knocks_a_latched_zurd_off() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0), 1.0)
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	# Set now: the Threat-follow on its first frame recomputes the swats that drive it off.
	zurd.drive_off_swats = 3
	zurd.take_swat(Vector3.RIGHT * 20.0)
	check(not zurd.is_latched() and zurd.is_stunned(), "a swat knocks it off, stunned")


func test_at_threat_0_zurds_leave_the_ship_alone() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0))
	await wait_seconds(3.0)
	check(not zurd.is_attacking_ship() and not zurd.is_latched() and not zurd.is_charging(), "no ship attack at Threat 0")


func test_zurds_get_harder_to_drive_off_as_the_threat_rises() -> void:
	await _setup()
	var bold := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	var timid := director.spawn_zurd(ship.global_position + Vector3(-300.0, 0.0, 0.0))
	bold.temperament.boldness = 1.0
	timid.temperament.boldness = 0.0
	await wait_physics(1)
	check_equal(bold.get_stun_time(), bold.stun_time, "at Threat 0 a swat stuns as long as ever")
	check_equal(bold.get_away_time(), bold.away_time, "and a driven-off Zurd stays away as long")
	var before := bold.temperament.get_drive_off_swats(bold.timid_below, bold.bold_swats)
	_set_threat(5)
	await wait_physics(2)
	check(bold.drive_off_swats > before, "at Threat 5 a bold Zurd takes more swats (%d, was %d)" % [bold.drive_off_swats, before])
	check_equal(timid.drive_off_swats, 1, "a timid one still flees at one")
	check(bold.get_stun_time() < bold.stun_time, "stuns are shorter")
	check(bold.get_away_time() < bold.away_time, "and driven-off Zurds come back sooner")
	check_equal(bold.sight_component.sight_radius, bold.role.sight_radius, "its sight doesn't widen (the Raiders blend was dropped)")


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
	director.max_ship_attackers = 1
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
	zurd.drive_off_swats = 3
	zurd.take_swat(Vector3.RIGHT * 20.0)
	check(not zurd.is_charging() and zurd.is_stunned(), "a swat stuns it and stops the charge")


func test_at_threat_0_zurds_dont_charge() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0))
	await wait_seconds(3.0)
	check(not zurd.is_charging(), "no charge at Threat 0")


func test_at_full_threat_a_bold_zurd_dodges_a_volley() -> void:
	await _setup()
	_set_threat(5)
	var zurd := await _zurd_ahead(1.0)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	var dodged := await wait_until(func() -> bool: return zurd.is_dodging(), 1.0)
	check(dodged, "it darts aside")
	await wait_seconds(1.0)
	check_equal(zurd.swats, 0, "and the volley misses it")


func test_a_quick_second_volley_catches_a_dodger() -> void:
	await _setup()
	_set_threat(5)
	var zurd := await _zurd_ahead(1.0)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	await wait_until(func() -> bool: return zurd.is_dodging(), 1.0)
	await wait_until(func() -> bool: return not zurd.is_dodging(), 1.0)
	# Aim the second volley at where it went.
	var camera := get_viewport().get_camera_3d()
	var at := camera.unproject_position(zurd.global_position) / get_viewport().get_visible_rect().size
	EventBus.swat_requested.emit(at)
	var hit := await wait_until(func() -> bool: return zurd.swats > 0, 1.5)
	check(hit, "it can't dodge again so soon")


func test_timid_zurds_and_threat_0_dont_dodge() -> void:
	await _setup()
	var calm := await _zurd_ahead(1.0)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	check(await wait_until(func() -> bool: return calm.swats > 0, 1.5), "at Threat 0 the volley hits")
	calm.queue_free()
	_set_threat(5)
	var timid := await _zurd_ahead(0.0)
	EventBus.swat_requested.emit(Vector2(0.5, 0.5))
	var hit := await wait_until(func() -> bool: return timid.is_driven_off() or timid.swats > 0, 1.5)
	check(hit, "a timid Zurd is hit even at Threat 5")


func test_at_full_threat_a_driven_off_grazer_comes_back_hostile_with_a_packmate() -> void:
	await _setup()
	_set_threat(5)
	var members := await _grudge_pack()
	var returned := await wait_until(func() -> bool: return not members[0].is_driven_off(), 10.0)
	if not check(returned, "set-up: it comes back"):
		return
	check(members[0].is_hostile, "it comes back Hostile")
	var rallied := int(members[1].is_hostile) + int(members[2].is_hostile)
	check_equal(rallied, 1, "and brings just one packmate")


func test_at_threat_0_a_driven_off_zurd_comes_back_calm() -> void:
	await _setup()
	var members := await _grudge_pack()
	var returned := await wait_until(func() -> bool: return not members[0].is_driven_off(), 30.0)
	if not check(returned, "set-up: it comes back"):
		return
	check(not members[0].is_hostile and not members[1].is_hostile, "calm, alone")


## A calm pack of three Grazers 150 m from the ship, its first just driven off; driven-off Zurds
## retreat only 40 m and stay away briefly.
func _grudge_pack() -> Array[Zurd]:
	var center := ship.global_position + Vector3(150.0, 0.0, 0.0)
	var index := director.add_pack(center)
	var members: Array[Zurd] = []
	for i in 3:
		var zurd := director.spawn_zurd(center + Vector3(i * 15.0, 0.0, 10.0 + i * 30.0), director.grazer_role)
		director.join_pack(zurd, index)
		zurd.retreat_distance = 40.0
		zurd.away_time = 1.0
		zurd.full_threat_away_time = 1.0
		members.append(zurd)
	await wait_physics(2)
	for zurd in members:
		zurd.anger.value = 0.0
	members[0].drive_off_swats = 1
	members[0].take_swat(Vector3.RIGHT * 20.0)
	return members


## A calm Zurd held still 50 m straight ahead of the ship, with [param boldness].
func _zurd_ahead(boldness: float) -> Zurd:
	var zurd := director.spawn_zurd(ship.global_position - ship.global_basis.z * 50.0)
	zurd.movement_component.wander_speed = 0.0
	zurd.temperament.boldness = boldness
	await wait_physics(2)
	zurd.drive_off_swats = 4
	return zurd


## A Hostile Grazer at [param offset] from the ship, kept Hostile for the test. A [param latch_chance
## ] of 0 or more fixes the kind of ship attack it makes (1: latch, 0: charge).
func _hostile_zurd(offset: Vector3, latch_chance := -1.0) -> Zurd:
	var zurd := director.spawn_zurd(ship.global_position + offset)
	zurd.hostile_cooldown = 1000.0
	zurd.anger.value = 1.0
	zurd.set_hostile(true)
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
