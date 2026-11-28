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
