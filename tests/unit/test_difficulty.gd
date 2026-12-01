extends "res://tests/test_case.gd"

## The difficulty setting (plan 2026-12-01-difficulty-setting): the Difficulty autoload starts at Normal
## and Normal is neutral, a choice holds until it's changed, an unknown level is refused, each knob runs
## from Easy up to Hard, and the Threat Level takes a level's numbers.


func after_each() -> void:
	Difficulty.set_level(Difficulty.NORMAL)


func test_normal_by_default_and_neutral() -> void:
	check_equal(Difficulty.get_level(), Difficulty.NORMAL, "the game starts at Normal")
	var normal := Difficulty.settings_for(Difficulty.NORMAL)
	var neutral := DifficultyLevel.new()
	for property in neutral.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["name"] != "level_name":
			check_equal(normal.get(property["name"]), neutral.get(property["name"]), "Normal's %s is neutral" % property["name"])


func test_a_choice_holds_until_it_is_changed() -> void:
	var changes := watch(Difficulty.level_changed)
	Difficulty.set_level(Difficulty.HARD)
	check_equal(Difficulty.get_level(), Difficulty.HARD, "picking Hard sets it")
	check(Difficulty.get_settings() == Difficulty.settings_for(Difficulty.HARD), "with Hard's numbers")
	check(changes.size() == 1 and changes[0][0] == Difficulty.HARD, "level_changed reports it")
	Difficulty.set_level(Difficulty.HARD)
	check_equal(changes.size(), 1, "picking it again changes nothing")


func test_an_unknown_level_is_refused() -> void:
	allow_error("isn't a difficulty level")
	Difficulty.set_level(&"nightmare")
	check_equal(Difficulty.get_level(), Difficulty.NORMAL, "an unknown level is refused")
	check(was_logged("isn't a difficulty level"), "with a warning")


func test_the_levels_run_from_peaceful_to_hard() -> void:
	var peaceful := Difficulty.settings_for(Difficulty.PEACEFUL)
	var easy := Difficulty.settings_for(Difficulty.EASY)
	var normal := Difficulty.settings_for(Difficulty.NORMAL)
	var hard := Difficulty.settings_for(Difficulty.HARD)
	check(not peaceful.zurds_turn_hostile and peaceful.threat_gain == 0.0 and peaceful.max_threat_level == 0,
			"Peaceful: no Hostile Zurds and no Threat")
	check(easy.zurds_turn_hostile and normal.zurds_turn_hostile and hard.zurds_turn_hostile, "from Easy up, Zurds turn Hostile")
	for knob: StringName in [&"anger_gain", &"threat_gain", &"max_threat_level", &"extra_pursuit_zurds", &"grazer_count_scale", &"hostile_speed_scale", &"bold_swats_bonus"]:
		check(easy.get(knob) <= normal.get(knob) and normal.get(knob) <= hard.get(knob), "%s rises from Easy to Normal to Hard" % knob)
	check(easy.anger_gain < normal.anger_gain and hard.anger_gain > normal.anger_gain, "Easy is calmer than Normal, Hard angrier")
	check_equal(hard.max_threat_level, ZurdThreat.MAX_LEVEL, "Hard keeps Threat 5 as the top")


func test_the_threat_level_takes_a_levels_numbers() -> void:
	var easy := Difficulty.settings_for(Difficulty.EASY)
	var threat := ZurdThreat.new()
	threat.apply_difficulty(easy)
	threat.add(10.0)
	check_near(threat.score, 10.0 * easy.threat_gain, 0.001, "a provocation adds its score times threat_gain")
	threat.add(1000.0)
	check_equal(threat.level, easy.max_threat_level, "the level stops at max_threat_level")

	var hard := Difficulty.settings_for(Difficulty.HARD)
	var hard_threat := ZurdThreat.new()
	hard_threat.apply_difficulty(hard)
	check_equal(hard_threat.get_pursuit_cap(), hard_threat.pursuit_caps[0], "no extra Pursuit Zurds at Threat 0")
	hard_threat.add(hard_threat.level_scores[1] / hard.threat_gain)
	check_equal(hard_threat.level, 1, "set-up: Threat 1")
	check_equal(hard_threat.get_pursuit_cap(), hard_threat.pursuit_caps[1] + hard.extra_pursuit_zurds, "Hard allows extra Pursuit Zurds above Threat 0")

	var peaceful_threat := ZurdThreat.new()
	peaceful_threat.apply_difficulty(Difficulty.settings_for(Difficulty.PEACEFUL))
	peaceful_threat.add(1000.0)
	check(peaceful_threat.score == 0.0 and peaceful_threat.level == 0 and peaceful_threat.get_pursuit_cap() == 0,
			"at Peaceful the Threat never rises")
