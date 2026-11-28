extends "res://tests/test_case.gd"

## Blend 1, "Thieves" (plan 2026-11-28-tougher-zurds-variants): harder Zurd attacks that rise with
## the Threat Level. The world has no terrain; the ship hovers at a height of 100 m.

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
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0))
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
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0))
	zurd.latch_time = 0.5
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	check(await wait_until(func() -> bool: return not zurd.is_latched(), 2.0), "it lets go after latch_time")
	await wait_seconds(1.0)
	check(not zurd.is_latched() and not zurd.is_attacking_ship(), "and doesn't come straight back")


func test_a_swat_knocks_a_latched_zurd_off() -> void:
	await _setup()
	_set_threat(5)
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0))
	if not check(await wait_until(func() -> bool: return zurd.is_latched(), 10.0), "set-up: latched"):
		return
	# Set now: the Threat-follow on its first frame recomputes the swats that drive it off.
	zurd.drive_off_swats = 3
	zurd.take_swat(Vector3.RIGHT * 20.0)
	check(not zurd.is_latched() and zurd.is_stunned(), "a swat knocks it off, stunned")


func test_only_max_latched_zurds_latch_at_once() -> void:
	await _setup()
	_set_threat(5)
	director.max_latched = 1
	var first := _hostile_zurd(Vector3(40.0, 0.0, -40.0))
	var second := _hostile_zurd(Vector3(-40.0, 0.0, -40.0))
	await wait_until(func() -> bool: return first.is_latched() or second.is_latched(), 10.0)
	await wait_seconds(2.0)
	check_equal(director.get_latched_count(), 1, "one latched Zurd at most")


func test_at_threat_0_zurds_leave_the_ship_alone() -> void:
	await _setup()
	var zurd := _hostile_zurd(Vector3(40.0, 0.0, -40.0))
	await wait_seconds(3.0)
	check(not zurd.is_attacking_ship() and not zurd.is_latched(), "no ship attack at Threat 0")


## A Hostile Grazer at [param offset] from the ship, kept Hostile for the test.
func _hostile_zurd(offset: Vector3) -> Zurd:
	var zurd := director.spawn_zurd(ship.global_position + offset)
	zurd.hostile_cooldown = 1000.0
	zurd.anger.value = 1.0
	zurd.set_hostile(true)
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
	Blends.set_blend(ZurdBlends.Blend.THIEVES)
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	director.start_threat()
	await wait_physics(1)
