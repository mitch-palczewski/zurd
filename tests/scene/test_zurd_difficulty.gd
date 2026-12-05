extends "res://tests/test_case.gd"

## The difficulty reaching the Zurds (plan 2026-12-01-difficulty-setting): a world takes the level its
## round starts at and keeps it (a world without a round runs at Normal), Normal changes nothing, Peaceful Zurds keep grazing but never turn Hostile,
## and Easy and Hard turn the cast, anger, speeds, swats and the Threat down or up. The world has no
## terrain; the ship hovers at 100 m.

const AREA := Vector3(150.0, 100.0, 0.0)
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

var world: Node3D
var director: ZurdDirector


func after_each() -> void:
	Difficulty.set_level(Difficulty.PROGRESSION)


func test_a_world_keeps_the_level_it_started_at() -> void:
	Difficulty.set_level(Difficulty.EASY)
	await _setup(true)
	check(director.difficulty == Difficulty.settings_for(Difficulty.EASY), "a world starts at the chosen level")
	Difficulty.set_level(Difficulty.HARD)
	check(director.difficulty == Difficulty.settings_for(Difficulty.EASY), "and keeps it when the level is changed")
	var zurd := director.spawn_zurd(AREA)
	check(zurd.difficulty == director.difficulty, "every Zurd it spawns gets the world's level")


func test_normal_changes_nothing() -> void:
	await _setup()
	check(director.difficulty == Difficulty.settings_for(Difficulty.NORMAL), "set-up: the world is at Normal")
	var zurd := director.spawn_zurd(AREA)
	check_equal(zurd.anger.temper, zurd.temperament.temper, "anger builds at the Zurd's own temper")
	check_equal(zurd.get_hunting_speed(), zurd.movement_component.hunting_speed, "it hunts at its own speed (Threat 0)")
	check_equal(zurd.get_hostile_eat_speed(), 1.0, "and bites at the mouth's own pace")
	check_equal(zurd.drive_off_swats, zurd.temperament.get_drive_off_swats(zurd.timid_below, zurd.bold_swats), "its swats follow its boldness alone")
	check_equal(director.get_cast_grazer_count(), director.grazer_count, "the cast has the director's Grazer count")
	director.start_threat()
	check(director.threat.gain == 1.0 and director.threat.max_level == ZurdThreat.MAX_LEVEL and director.threat.extra_pursuit == 0,
			"the Threat Level is as built")


func test_peaceful_zurds_graze_but_never_turn_hostile() -> void:
	await _setup()
	director.set_difficulty(Difficulty.settings_for(Difficulty.PEACEFUL))
	director.start_threat()
	var zurd := director.spawn_zurd(AREA)
	zurd.movement_component.wander_speed = 0.0
	zurd.anger.decay_rate = 0.0
	zurd.anger.value = 1.0
	await wait_physics(3)
	check(not zurd.is_hostile, "a Peaceful Zurd at full anger stays Passive")
	zurd.provoke()
	check(not zurd.is_hostile, "even provoked")
	EventBus.zurd_stunned.emit(zurd)
	EventBus.zurd_driven_off.emit(zurd)
	check(director.get_threat_level() == 0 and director.get_pursuit_cap() == 0, "the Threat stays at 0, so no Pursuit Zurds come")
	zurd.graze_delay = 0.0
	var food := spawn_object(OTHER, AREA + Vector3(30.0, 0.0, 0.0), 0.3)
	var grazing := await wait_until(func() -> bool: return zurd.get_target() == food, 3.0)
	check(grazing, "it still grazes loose objects")


func test_easy_and_hard_turn_the_zurds_down_and_up() -> void:
	await _setup()
	director.start_threat()
	var gained := {}
	var speed := {}
	var swats := {}
	var grazers := {}
	var offset := 0.0
	for level: StringName in [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD]:
		director.set_difficulty(Difficulty.settings_for(level))
		var zurd := director.spawn_zurd(AREA + Vector3(0.0, 0.0, offset))
		offset += 100.0
		zurd.anger.value = 0.0
		zurd.anger.on_attacked()
		gained[level] = zurd.anger.value / zurd.temperament.temper
		speed[level] = zurd.get_hunting_speed() / zurd.movement_component.hunting_speed
		zurd.temperament.boldness = 1.0
		zurd._update_drive_off_swats()
		swats[level] = zurd.drive_off_swats
		grazers[level] = director.get_cast_grazer_count()
	for measure: Dictionary in [gained, speed, swats, grazers]:
		check(measure[Difficulty.EASY] < measure[Difficulty.NORMAL] and measure[Difficulty.NORMAL] < measure[Difficulty.HARD],
				"Easy < Normal < Hard: %s" % str(measure.values()))

	director.set_difficulty(Difficulty.settings_for(Difficulty.EASY))
	director.threat.add(1000.0)
	check_equal(director.get_threat_level(), Difficulty.settings_for(Difficulty.EASY).max_threat_level, "Easy's Threat stops at its top level")
	director.threat.reset()
	director.set_difficulty(Difficulty.settings_for(Difficulty.HARD))
	director.threat.add(director.threat.level_scores[1])
	check(director.get_pursuit_cap() > director.threat.pursuit_caps[director.get_threat_level()], "Hard sends more Pursuit Zurds at a level")


## Loads the world; with [param with_round] its RoundKeeper hands the director the chosen level.
func _setup(with_round := false) -> void:
	world = await load_world(false, false, with_round)
	director = get_zurd_director(world)
	get_ship(world).global_position = Vector3(0.0, 100.0, 0.0)
	await wait_physics(1)
