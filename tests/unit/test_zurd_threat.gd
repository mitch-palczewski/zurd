extends "res://tests/test_case.gd"

## The Threat Level's rules (plan 2026-11-22-pursuit-zurds): the score sets the level, it drains only
## after a quiet spell, and the level holds a moment before it drops.


func test_the_score_sets_the_level_at_once() -> void:
	var threat := ZurdThreat.new()
	check_equal(threat.level, 0, "it starts at level 0")
	for level in range(1, ZurdThreat.MAX_LEVEL + 1):
		check_equal(threat.get_level_for(threat.level_scores[level] - 0.01), level - 1, "just under a level's score is the level before")
		check_equal(threat.get_level_for(threat.level_scores[level]), level, "its score reaches the level")
	threat.add(threat.level_scores[2])
	check_equal(threat.level, 2, "a provocation raises the level at once")
	threat.add(threat.max_score * 2.0)
	check_equal(threat.score, threat.max_score, "the score stops at its maximum")
	check_equal(threat.level, ZurdThreat.MAX_LEVEL, "at the top level")


func test_a_cut_keeps_part_of_the_score() -> void:
	var threat := ZurdThreat.new()
	threat.add(threat.level_scores[3] + 10.0)
	check_equal(threat.level, 3, "set-up: level 3")
	threat.cut(0.5)
	check_near(threat.score, (threat.level_scores[3] + 10.0) * 0.5, 0.0001, "a cut keeps its share of the score")
	check_equal(threat.level, threat.get_level_for(threat.score), "and the level drops to match at once")
	threat.cut(0.0)
	check(threat.score == 0.0 and threat.level == 0, "keeping nothing clears it")


func test_the_score_drains_only_after_a_quiet_spell() -> void:
	var threat := ZurdThreat.new()
	threat.add(50.0)
	threat.update(threat.quiet_time * 0.9)
	check_equal(threat.score, 50.0, "it holds during the quiet time")
	threat.add(1.0)
	threat.update(threat.quiet_time * 0.9)
	check_equal(threat.score, 51.0, "a new provocation restarts the quiet time")
	threat.update(threat.quiet_time * 0.2)
	check(threat.score < 51.0, "after the quiet time it falls")


func test_the_level_holds_before_it_drops() -> void:
	var threat := ZurdThreat.new()
	threat.add(threat.level_scores[3])
	threat.quiet_time = 0.0
	threat.decay_rate = threat.level_scores[3]
	threat.update(1.0)
	check_equal(threat.score, 0.0, "set-up: the score has drained")
	check_equal(threat.level, 3, "the level holds for a moment")
	threat.update(threat.drop_hold)
	check_equal(threat.level, 0, "then follows the score down")


func test_higher_levels_send_more() -> void:
	var threat := ZurdThreat.new()
	var rising := true
	for level in range(1, ZurdThreat.MAX_LEVEL + 1):
		# Never fewer at a higher level; some steps hold (plan 2026-11-25-fewer-hostiles-and-fuse-flash).
		rising = rising and threat.pursuit_caps[level] >= threat.pursuit_caps[level - 1]
		rising = rising and threat.wave_sizes[level] >= threat.wave_sizes[level - 1]
		rising = rising and threat.wave_sizes[level] <= threat.pursuit_caps[level]
		if level > 1:
			rising = rising and threat.wave_intervals[level] < threat.wave_intervals[level - 1]
	check(rising, "each level allows as many Pursuit Zurds or more, in waves as big or bigger and more often")
	check(threat.pursuit_caps[ZurdThreat.MAX_LEVEL] > threat.pursuit_caps[1], "the top level allows more than the first")
	check_equal(threat.get_pursuit_cap(), 0, "level 0 sends none")
