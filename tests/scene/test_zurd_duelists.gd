extends "res://tests/test_case.gd"

## Blend 3, "Duelists" (plan 2026-11-28-tougher-zurds-variants): Zurds that test the players'
## swatting more as the Threat Level rises. The world has no terrain; the ship hovers at a height of
## 100 m.

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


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
