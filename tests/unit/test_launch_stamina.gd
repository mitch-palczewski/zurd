extends "res://tests/test_case.gd"

## The launch stamina's rules (plan 2026-11-23-launch-stamina): a meter that starts at 0, fills with each
## launch, falls steadily, and exhausts the ship for a set time when it reaches the maximum.

var stamina: LaunchStamina


func before_each() -> void:
	stamina = LaunchStamina.new()


func after_each() -> void:
	stamina.free()


func test_it_starts_at_zero() -> void:
	check_equal(stamina.value, 0.0, "the meter starts empty")
	check_equal(stamina.display_value, 0.0, "and shows empty")


func test_a_launch_adds_its_cost() -> void:
	check(stamina.spend(), "an empty meter can launch")
	check_equal(stamina.value, stamina.launch_cost, "it adds the launch's cost")
	check(not stamina.is_exhausted, "and isn't exhausted")


func test_filling_the_meter_exhausts_the_ship() -> void:
	var launches := 0
	while stamina.spend():
		launches += 1
	check_equal(launches, ceili(stamina.max_stamina / stamina.launch_cost), "this many launches fill it")
	check_equal(stamina.value, stamina.max_stamina, "it stops at the maximum")
	check(stamina.is_exhausted, "then it's exhausted")
	check(not stamina.spend(), "a further launch is blocked")
	check_equal(stamina.value, stamina.max_stamina, "and adds nothing")


func test_a_launch_just_under_the_maximum_still_fires() -> void:
	stamina.value = stamina.max_stamina - 1.0
	check(stamina.spend(), "it fires")
	check_equal(stamina.value, stamina.max_stamina, "and stops at the maximum")
	check(stamina.is_exhausted, "which exhausts the ship")


func test_it_falls_at_its_rate_down_to_zero() -> void:
	for i in 4:
		stamina.spend()
	var after_launch := stamina.value
	stamina.update(0.5)
	check_near(stamina.value, after_launch - stamina.recover_rate * 0.5, 0.001, "it falls at its rate straight after a launch")
	stamina.update(1000.0)
	check_equal(stamina.value, 0.0, "and stops at zero")


func test_it_falls_at_once_even_while_exhausted() -> void:
	while stamina.spend():
		pass
	stamina.update(0.1)
	check_near(stamina.value, stamina.max_stamina - stamina.exhausted_recover_rate * 0.1, 0.001, "it falls straight away, at the exhausted rate")
	check(stamina.is_exhausted, "and is still exhausted")


func test_after_an_exhaustion_it_recovers_slowly_until_empty() -> void:
	check(stamina.exhausted_recover_rate < stamina.recover_rate, "set-up: the exhausted rate is the slower one")
	while stamina.spend():
		pass
	stamina.update(stamina.exhaust_time + 0.1)
	check(not stamina.is_exhausted, "the lockout ends on time")
	check_near(stamina.value, stamina.max_stamina - stamina.exhausted_recover_rate * (stamina.exhaust_time + 0.1), 0.001, "but the meter still falls slowly")
	var before := stamina.value
	stamina.update(1.0)
	check_near(before - stamina.value, stamina.exhausted_recover_rate, 0.001, "slowly until it is empty")
	stamina.update(1000.0)
	check_equal(stamina.value, 0.0, "once empty")
	stamina.spend()
	var after_launch := stamina.value
	stamina.update(0.5)
	check_near(stamina.value, after_launch - stamina.recover_rate * 0.5, 0.001, "it falls at the normal rate again")


func test_a_dash_needs_its_cost_in_room_and_can_exhaust_the_ship() -> void:
	check(stamina.spend_dash(), "an empty meter can dash")
	check_equal(stamina.value, stamina.dash_cost, "adding dash_cost")
	stamina.value = stamina.max_stamina - stamina.dash_cost + 1.0
	check(not stamina.can_dash() and not stamina.spend_dash(), "with less than dash_cost of room it can't dash")
	check_equal(stamina.value, stamina.max_stamina - stamina.dash_cost + 1.0, "and nothing is added")
	stamina.value = stamina.max_stamina - stamina.dash_cost
	check(stamina.spend_dash(), "with exactly dash_cost of room it can")
	check(stamina.is_exhausted, "and that dash exhausts the ship")
	stamina.value = 0.0
	check(not stamina.spend_dash(), "an exhausted ship can't dash")


func test_exhaustion_lasts_for_its_time() -> void:
	while stamina.spend():
		pass
	stamina.update(stamina.exhaust_time * 0.9)
	check(stamina.value < stamina.max_stamina, "set-up: the meter has fallen")
	check(stamina.is_exhausted, "still exhausted before the time is up")
	check(not stamina.spend(), "so it can't launch")
	stamina.update(stamina.exhaust_time * 0.1 + 0.01)
	check(not stamina.is_exhausted, "when the time is up it's over")
	check(stamina.spend(), "and it can launch again")


func test_launching_below_the_maximum_has_no_lockout() -> void:
	for i in ceili(stamina.max_stamina / stamina.launch_cost) - 1:
		check(stamina.spend(), "each launch fires")
	check(not stamina.is_exhausted, "one launch short of full is not exhausted")


func test_the_shown_bar_ticks_up_to_the_real_value() -> void:
	stamina.spend()
	check_equal(stamina.display_value, 0.0, "a launch doesn't jump the shown bar")
	var step := stamina.launch_cost / stamina.display_rise_rate * 0.5
	# The meter holds still, so only the shown bar moves.
	stamina.recover_rate = 0.0
	stamina.spend()
	stamina.update(step)
	check(stamina.display_value > 0.0 and stamina.display_value < stamina.value, "it ticks up")
	stamina.update(step * 4.0)
	check_equal(stamina.display_value, stamina.value, "and stops at the real value")


func test_the_shown_bar_follows_the_meter_down() -> void:
	for i in 4:
		stamina.spend()
	stamina.update(1.0)
	stamina.update(1.0)
	check_equal(stamina.display_value, stamina.value, "it falls with the meter")


func test_a_blocked_press_changes_nothing() -> void:
	while stamina.spend():
		pass
	stamina.update(0.5)
	var before := stamina.value
	check(not stamina.spend(), "a launch while exhausted is blocked")
	check_equal(stamina.value, before, "and adds nothing to the falling meter")


func test_swats_add_their_cost_and_can_exhaust_the_ship() -> void:
	check(stamina.spend_swat(), "a swat fires")
	check_equal(stamina.value, stamina.swat_cost, "and adds its cost")
	var swats := 1
	while not stamina.is_exhausted:
		check(stamina.spend_swat(), "each swat fires")
		swats += 1
	check_equal(swats, ceili(stamina.max_stamina / stamina.swat_cost), "this many swats fill the meter")
	check(not stamina.spend(), "then launching is locked out")


func test_while_exhausted_swats_fire_once_per_interval_for_free() -> void:
	while stamina.spend():
		pass
	check(stamina.spend_swat(), "the first swat in a lockout fires")
	check(not stamina.spend_swat(), "the next one right away doesn't")
	check_equal(stamina.value, stamina.max_stamina, "neither adds anything")
	stamina.update(stamina.exhausted_swat_interval + 0.01)
	check(stamina.spend_swat(), "after the interval one fires again")


func test_a_swat_that_exhausts_the_ship_starts_the_interval() -> void:
	stamina.value = stamina.max_stamina - 1.0
	check(stamina.spend_swat(), "the filling swat fires")
	check(stamina.is_exhausted, "and exhausts the ship")
	check(not stamina.spend_swat(), "so the next one waits")
