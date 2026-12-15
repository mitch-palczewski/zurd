extends "res://tests/test_case.gd"

## The Toolbox autoload (plan 2026-12-15-powerup-bricks): the ship abilities picked up this run, A to Z.


func before_each() -> void:
	Toolbox.clear()


func after_each() -> void:
	Toolbox.clear()


func test_tokens_are_kept_in_pickup_order_each_copy_its_own() -> void:
	# Plan 2026-12-15-ship-abilities-cap.
	check_equal(Toolbox.get_total(), 0, "it starts empty")
	Toolbox.add(&"M")
	Toolbox.add(&"B")
	Toolbox.add(&"M")
	check_equal(Toolbox.get_tokens(), [&"M", &"B", &"M"] as Array[StringName], "in the order picked up, a duplicate on its own")
	check_equal(Toolbox.get_count(&"M"), 2, "two Ms")
	check_equal(Toolbox.get_count(&"Z"), 0, "none of the rest")
	check_equal(Toolbox.get_total(), 3, "every copy counts")
	check_equal(Toolbox.add(&"?"), 0, "an unknown id is ignored")
	Toolbox.clear()
	check(Toolbox.get_total() == 0 and Toolbox.get_count(&"M") == 0, "clear empties it")


func test_at_most_six_are_held() -> void:
	check_equal(Toolbox.MAX_TOKENS, 6, "six at most")
	check_equal(Toolbox.add(&"A", 4), 4, "four fit")
	check_equal(Toolbox.add(&"B", 4), 2, "only two more do")
	check_equal(Toolbox.get_total(), 6, "six held")
	check_equal(Toolbox.add(&"C"), 0, "no seventh")


func test_using_a_token_frees_its_place_and_closes_the_gap() -> void:
	Toolbox.add(&"A")
	Toolbox.add(&"B")
	Toolbox.add(&"C")
	var used: Array[StringName] = []
	var on_used := func(id: StringName) -> void: used.append(id)
	Toolbox.used.connect(on_used)
	check_equal(Toolbox.use_at(1), &"B", "using the second gives B")
	check_equal(Toolbox.get_tokens(), [&"A", &"C"] as Array[StringName], "and C closes the gap")
	check_equal(used, [&"B"] as Array[StringName], "used fires with it")
	check_equal(Toolbox.use_at(5), &"", "nothing at an empty place")
	Toolbox.used.disconnect(on_used)


func test_there_are_26_ship_abilities_and_the_roll_picks_among_them() -> void:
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
	check_equal(Toolbox.get_display_name(&"Q"), "Ship Ability Q", "and the name")
