extends "res://tests/test_case.gd"

## The Progression table (plan 2026-12-05-progression-mode): the cloud sizes 5, 10, 15, 25, 40, 60,
## 80, 100, then 20 more each; the Zurds Peaceful for the first cloud, Easy for the next three, Normal
## for the three after, then Hard for good; never easier as clouds are made.

const ProgressionTable := preload("res://scripts/difficulty/progression.gd")
const ORDER: Array[StringName] = [&"peaceful", &"easy", &"normal", &"hard"]


func test_cloud_sizes_step_up_then_add_twenty() -> void:
	var sizes: Array[int] = []
	for made in 11:
		sizes.append(ProgressionTable.get_cloud_size(made))
	check_equal(sizes, [5, 10, 15, 25, 40, 60, 80, 100, 120, 140, 160] as Array[int], "5, 10, 15, 25, 40, 60, 80, 100, then 20 more each")


func test_zurd_levels_step_up_with_the_clouds() -> void:
	var levels: Array[StringName] = []
	for made in 9:
		levels.append(ProgressionTable.get_level(made))
	var expected: Array[StringName] = [&"peaceful", &"easy", &"easy", &"easy", &"normal", &"normal", &"normal", &"hard", &"hard"]
	check_equal(levels, expected, "Peaceful for the first cloud, Easy for the next three, Normal for three, then Hard")
	check_equal(ProgressionTable.get_level(40), &"hard", "Hard is the top")
	for level in ORDER:
		check(Difficulty.LEVELS.has(level), "%s is a Difficulty level" % level)


func test_never_easier_with_more_clouds() -> void:
	var problems: Array[String] = []
	for made in range(1, 30):
		if ProgressionTable.get_cloud_size(made) <= ProgressionTable.get_cloud_size(made - 1):
			problems.append("the size after %d clouds isn't bigger" % made)
		if ORDER.find(ProgressionTable.get_level(made)) < ORDER.find(ProgressionTable.get_level(made - 1)):
			problems.append("the level after %d clouds is easier" % made)
	check(problems.is_empty(), "every cloud makes the next one bigger and the Zurds no easier (%s)" % [problems])
