extends "res://tests/test_case.gd"

## The round settings (plans 2026-12-01-difficulty-setting, 2026-12-05-progression-mode): the Difficulty
## autoload starts in Progression with a 10 minute round and Normal is neutral, a choice holds until
## it's changed and is saved per computer, unknown choices are refused, each knob runs from Easy up to
## Hard, and the Threat Level takes a level's numbers. The two target switches (plan
## 2026-12-06-cloud-targets) start off and are saved too.

## The config file in use before a test switched to its own, or "".
var _run_config := ""


func after_each() -> void:
	if not _run_config.is_empty():
		Difficulty.set_config_path(_run_config)
		_run_config = ""
	Difficulty.set_level(Difficulty.PROGRESSION)
	Difficulty.set_cloud_size(0)
	Difficulty.set_round_minutes(Difficulty.DEFAULT_ROUND_MINUTES)
	Difficulty.set_shape_targets(false)
	Difficulty.set_cloud_targets(false)


func test_progression_by_default_and_normal_neutral() -> void:
	_use_own_config("difficulty_defaults.json")
	check_equal(Difficulty.get_level(), Difficulty.PROGRESSION, "the Zurds start in Progression")
	check(Difficulty.is_progression(), "is_progression says so")
	check(Difficulty.get_settings() == Difficulty.settings_for(Difficulty.PEACEFUL), "whose numbers start at Peaceful")
	check_equal(Difficulty.get_cloud_size(), 0, "the cloud size starts in Progression (0)")
	check_equal(Difficulty.get_round_minutes(), 10, "a round lasts 10 minutes")
	check(not Difficulty.get_shape_targets() and not Difficulty.get_cloud_targets(), "both kinds of sculpture target start off")
	var normal := Difficulty.settings_for(Difficulty.NORMAL)
	var neutral := DifficultyLevel.new()
	for property in neutral.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and property["name"] != "level_name":
			check_equal(normal.get(property["name"]), neutral.get(property["name"]), "Normal's %s is neutral" % property["name"])


func test_part_way_between_two_levels() -> void:
	var peaceful := Difficulty.settings_for(Difficulty.PEACEFUL)
	var easy := Difficulty.settings_for(Difficulty.EASY)
	var names: Array[String] = []
	for property in DifficultyLevel.new().get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(property["name"])
	var start := DifficultyLevel.blend(peaceful, easy, 0.0)
	var end := DifficultyLevel.blend(peaceful, easy, 1.0)
	for property_name in names:
		check_equal(start.get(property_name), peaceful.get(property_name), "at 0 a blend has the first level's %s" % property_name)
		check_equal(end.get(property_name), easy.get(property_name), "at 1 the second's %s" % property_name)
	var half := DifficultyLevel.blend(peaceful, easy, 0.5)
	check_near(half.anger_gain, 0.3, 0.0001, "halfway, multipliers are halfway (anger gain)")
	check_near(half.grazer_count_scale, 0.875, 0.0001, "(the Grazer count)")
	check_equal(half.max_threat_level, 1, "whole numbers step only once covered: halfway from Threat 0 to 3 is 1")
	check_equal(DifficultyLevel.blend(peaceful, easy, 2.0 / 3.0).max_threat_level, 2, "two thirds of the way, 2")
	var normal := Difficulty.settings_for(Difficulty.NORMAL)
	var hard := Difficulty.settings_for(Difficulty.HARD)
	var nearly := DifficultyLevel.blend(normal, hard, 0.9)
	check(nearly.extra_pursuit_zurds == normal.extra_pursuit_zurds and nearly.bold_swats_bonus == normal.bold_swats_bonus, "a step of one arrives with the level itself, not part-way")
	check(DifficultyLevel.blend(easy, normal, 0.5).bold_swats_bonus == easy.bold_swats_bonus, "going up from a minus too")
	check(half.zurds_turn_hostile and DifficultyLevel.blend(peaceful, easy, 0.01).zurds_turn_hostile, "Zurds may turn Hostile as soon as it's past Peaceful")
	check_equal(half.level_name, "Peaceful+", "named after the first level, with a plus")


func test_numbers_at_an_intensity() -> void:
	var order := [Difficulty.PEACEFUL, Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD]
	for i in order.size():
		check(Difficulty.settings_at(i) == Difficulty.settings_for(order[i]), "intensity %d is %s itself" % [i, order[i]])
	check(Difficulty.settings_at(-1.0) == Difficulty.settings_for(Difficulty.PEACEFUL), "below 0 is Peaceful")
	check(Difficulty.settings_at(7.0) == Difficulty.settings_for(Difficulty.HARD), "past 3 is Hard")
	var between := Difficulty.settings_at(1.5)
	check_near(between.anger_gain, 0.8, 0.0001, "1.5 is halfway from Easy to Normal")
	check_equal(between.level_name, "Easy+", "and named so")


func test_a_choice_holds_until_it_is_changed() -> void:
	var changes := watch(Difficulty.level_changed)
	Difficulty.set_level(Difficulty.HARD)
	check_equal(Difficulty.get_level(), Difficulty.HARD, "picking Hard sets it")
	check(Difficulty.get_settings() == Difficulty.settings_for(Difficulty.HARD), "with Hard's numbers")
	check(changes.size() == 1 and changes[0][0] == Difficulty.HARD, "level_changed reports it")
	Difficulty.set_level(Difficulty.HARD)
	check_equal(changes.size(), 1, "picking it again changes nothing")


func test_unknown_choices_are_refused() -> void:
	allow_error("isn't a difficulty level")
	allow_error("isn't a cloud size choice")
	allow_error("isn't a round length choice")
	Difficulty.set_level(&"nightmare")
	check_equal(Difficulty.get_level(), Difficulty.PROGRESSION, "an unknown level is refused")
	check(was_logged("isn't a difficulty level"), "with a warning")
	Difficulty.set_cloud_size(7)
	check_equal(Difficulty.get_cloud_size(), 0, "so is a cloud size that isn't offered")
	Difficulty.set_round_minutes(3)
	check_equal(Difficulty.get_round_minutes(), 10, "and a round length that isn't offered")


func test_choices_are_saved_per_computer() -> void:
	var path := _use_own_config("difficulty_saved.json")
	Difficulty.set_level(Difficulty.HARD)
	Difficulty.set_cloud_size(25)
	Difficulty.set_round_minutes(15)
	Difficulty.set_shape_targets(true)
	Difficulty.set_cloud_targets(true)
	Difficulty.set_config_path(temp_path("difficulty_other.json"))
	check_equal(Difficulty.get_level(), Difficulty.PROGRESSION, "set-up: another file starts at the defaults")
	Difficulty.set_config_path(path)
	check(Difficulty.get_level() == Difficulty.HARD and Difficulty.get_cloud_size() == 25 and Difficulty.get_round_minutes() == 15,
			"the choices are read back from the file they were saved to")
	check(Difficulty.get_shape_targets() and Difficulty.get_cloud_targets(), "the target switches too")
	Difficulty.set_shape_targets(false)
	Difficulty.set_config_path(path)
	check(not Difficulty.get_shape_targets() and Difficulty.get_cloud_targets(), "each switch is saved by itself")


func test_a_bad_file_falls_back_to_the_defaults() -> void:
	allow_error("isn't a choice")
	allow_error("isn't true or false")
	var path := temp_path("difficulty_bad.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"zurds": "nightmare", "cloud_size": 7, "round_minutes": 15, "shape_targets": "yes", "cloud_targets": true}))
	file.close()
	_use_own_config("difficulty_bad.json")
	check_equal(Difficulty.get_level(), Difficulty.PROGRESSION, "an unknown level falls back to Progression")
	check_equal(Difficulty.get_cloud_size(), 0, "an unknown size to Progression")
	check_equal(Difficulty.get_round_minutes(), 15, "while the valid round length still loads")
	check(not Difficulty.get_shape_targets(), "a target switch that isn't true or false is off")
	check(Difficulty.get_cloud_targets(), "and a valid one still loads")
	check(was_logged("isn't a choice"), "with warnings")


## Points the autoload at a file of its own in the run's temporary folder (kept as it is if it's
## there), remembering the run's file for after_each. Returns the path.
func _use_own_config(file_name: String) -> String:
	if _run_config.is_empty():
		_run_config = Difficulty.config_path
	var path := temp_path(file_name)
	Difficulty.set_config_path(path)
	return path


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
