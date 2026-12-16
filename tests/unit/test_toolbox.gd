extends "res://tests/test_case.gd"

## The Toolbox autoload (plan 2026-12-15-powerup-bricks): the ship abilities picked up this run, A to Z.


func before_each() -> void:
	Toolbox.clear()


func after_each() -> void:
	Toolbox.clear()


func test_tokens_are_kept_in_pickup_order_each_copy_its_own() -> void:
	# Plan 2026-12-15-ship-abilities-cap.
	check_equal(Toolbox.get_total(), 0, "it starts empty")
	Toolbox.add(&"deflation")
	Toolbox.add(&"fly_paper")
	Toolbox.add(&"deflation")
	check_equal(Toolbox.get_tokens(), [&"deflation", &"fly_paper", &"deflation"] as Array[StringName], "in the order picked up, a duplicate on its own")
	check_equal(Toolbox.get_count(&"deflation"), 2, "two Ms")
	check_equal(Toolbox.get_count(&"grounded_zurd"), 0, "none of the rest")
	check_equal(Toolbox.get_total(), 3, "every copy counts")
	check_equal(Toolbox.add(&"?"), 0, "an unknown id is ignored")
	Toolbox.clear()
	check(Toolbox.get_total() == 0 and Toolbox.get_count(&"deflation") == 0, "clear empties it")


func test_at_most_six_are_held() -> void:
	check_equal(Toolbox.MAX_TOKENS, 6, "six at most")
	check_equal(Toolbox.add(&"hurried_zurd", 4), 4, "four fit")
	check_equal(Toolbox.add(&"fly_paper", 4), 2, "only two more do")
	check_equal(Toolbox.get_total(), 6, "six held")
	check_equal(Toolbox.add(&"heavy_clouds"), 0, "no seventh")


func test_using_a_token_frees_its_place_and_closes_the_gap() -> void:
	Toolbox.add(&"hurried_zurd")
	Toolbox.add(&"fly_paper")
	Toolbox.add(&"heavy_clouds")
	var used: Array[StringName] = []
	var on_used := func(id: StringName) -> void: used.append(id)
	Toolbox.used.connect(on_used)
	check_equal(Toolbox.use_at(1), &"fly_paper", "using the second gives B")
	check_equal(Toolbox.get_tokens(), [&"hurried_zurd", &"heavy_clouds"] as Array[StringName], "and C closes the gap")
	check_equal(used, [&"fly_paper"] as Array[StringName], "used fires with it")
	check_equal(Toolbox.use_at(5), &"", "nothing at an empty place")
	Toolbox.used.disconnect(on_used)


func test_there_are_seven_augments_and_the_roll_picks_among_them() -> void:
	check_equal(Toolbox.IDS.size(), 7, "the first seven Zurd Augments")
	var seen := {}
	var all_known := true
	for i in 2000:
		var id := Toolbox.roll()
		all_known = all_known and Toolbox.IDS.has(id)
		seen[id] = true
	check(all_known, "every roll is one of them")
	check_equal(seen.size(), 7, "every augment comes up")
	for id in Toolbox.IDS:
		check(not Toolbox.get_display_name(id).is_empty() and not Toolbox.get_description(id).is_empty(),
				"%s has a name and a description" % id)
		var duration := Toolbox.get_duration(id)
		check(duration >= 10.0 and duration <= 20.0, "%s lasts 10 to 20 s: %.1f" % [id, duration])
	check_equal(Toolbox.get_display_name(Toolbox.QUAD_SHOT), "Quad Shot", "names are the augments' own")
	check_equal(Toolbox.add(&"not_an_augment"), 0, "an unknown id isn't added")
