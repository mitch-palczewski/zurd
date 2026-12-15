extends "res://tests/test_case.gd"

## The Toolbox autoload (plan 2026-12-15-powerup-bricks): the powerups picked up this run, A to Z.


func before_each() -> void:
	Toolbox.clear()


func after_each() -> void:
	Toolbox.clear()


func test_it_counts_and_stacks_and_lists_a_to_z() -> void:
	check(Toolbox.get_entries().is_empty(), "it starts empty")
	Toolbox.add(&"M")
	Toolbox.add(&"B")
	Toolbox.add(&"M")
	check_equal(Toolbox.get_count(&"M"), 2, "a second M stacks")
	check_equal(Toolbox.get_count(&"B"), 1, "one B")
	check_equal(Toolbox.get_count(&"Z"), 0, "none of the rest")
	check_equal(Toolbox.get_entries(), [&"B", &"M"] as Array[StringName], "listed A to Z, each once")
	Toolbox.add(&"?")
	check_equal(Toolbox.get_entries().size(), 2, "an unknown id is ignored")
	Toolbox.clear()
	check(Toolbox.get_entries().is_empty() and Toolbox.get_count(&"M") == 0, "clear empties it")


func test_there_are_26_powerups_and_the_roll_picks_among_them() -> void:
	check_equal(Toolbox.IDS.size(), 26, "A to Z")
	var seen := {}
	var all_known := true
	for i in 2000:
		var id := Toolbox.roll()
		all_known = all_known and Toolbox.IDS.has(id)
		seen[id] = true
	check(all_known, "every roll is one of them")
	check_equal(seen.size(), 26, "every letter comes up")
	check(Toolbox.get_description(&"Q").begins_with("Hello World"), "the description is the placeholder")
	check_equal(Toolbox.get_display_name(&"Q"), "Powerup Q", "and the name")
