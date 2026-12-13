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


func test_each_level_unlocks_a_fixed_ladder() -> void:
	# Plan 2026-12-12-zurd-wanted-level: 1 hunt, 2 steal, 3 charge and Pursuit Zurds, 4 latch, 5 full speed.
	var threat := ZurdThreat.new()
	var expected := [
		[false, false, false, false, false],
		[true, false, false, false, false],
		[true, true, false, false, false],
		[true, true, true, false, true],
		[true, true, true, true, true],
		[true, true, true, true, true],
	]
	for level in range(0, ZurdThreat.MAX_LEVEL + 1):
		threat.reset()
		threat.add(threat.level_scores[level])
		var got := [threat.is_hostile(), threat.can_steal(), threat.can_charge(), threat.can_latch(), threat.get_pursuit_cap() > 0]
		check(got == expected[level], "level %d: hostile, steal, charge, latch, pursuit = %s" % [level, str(got)])
		check_equal(threat.get_ship_attacker_cap() > 0, threat.can_charge(), "level %d: ship attackers only once charges are unlocked" % level)
	check(threat.ship_attacker_caps[4] > threat.ship_attacker_caps[3], "more may attack the ship at a higher level")


func test_launches_swats_and_dispatches_raise_the_level() -> void:
	var threat := ZurdThreat.new()
	check(threat.launch_score > 0.0 and threat.stun_score > 0.0, "launches seen and stuns raise the score")
	check(threat.dispatch_score > 0.0 and threat.dispatch_score < threat.stun_score, "a dispatch raises it slightly, less than a stun")
