extends "res://tests/test_case.gd"

## The launch stamina's rules (plan 2026-11-23-launch-stamina): spending, the recharge after a pause,
## and being exhausted until the bar recovers.

var stamina: LaunchStamina


func before_each() -> void:
	stamina = LaunchStamina.new()
	stamina.value = stamina.max_stamina


func after_each() -> void:
	stamina.free()


func test_a_launch_spends_its_cost() -> void:
	check(stamina.spend(), "a full bar can pay")
	check_equal(stamina.value, stamina.max_stamina - stamina.launch_cost, "it takes the launch's cost")
	check(not stamina.is_exhausted, "and isn't exhausted")


func test_a_full_bar_pays_for_its_launches_then_stops() -> void:
	var paid := 0
	while stamina.spend():
		paid += 1
	check_equal(paid, floori(stamina.max_stamina / stamina.launch_cost), "a full bar pays for this many launches")
	check(stamina.is_exhausted, "then it's exhausted")
	var left := stamina.value
	check(not stamina.spend(), "a further launch can't be paid")
	check_equal(stamina.value, left, "and takes nothing")


func test_recharge_waits_then_refills_to_the_maximum() -> void:
	stamina.recharge_delay = 1.0
	for i in 4:
		stamina.spend()
	var after_launch := stamina.value
	stamina.update(stamina.recharge_delay * 0.9)
	check_equal(stamina.value, after_launch, "it doesn't refill during the pause")
	stamina.update(stamina.recharge_delay * 0.1 + 0.5)
	check_near(stamina.value, after_launch + stamina.recharge_rate * 0.5, 0.001, "then refills at its rate")
	stamina.update(1000.0)
	check_equal(stamina.value, stamina.max_stamina, "and stops at the maximum")


func test_a_long_step_counts_only_the_time_past_the_pause() -> void:
	stamina.recharge_delay = 1.0
	stamina.spend()
	var after_launch := stamina.value
	stamina.update(stamina.recharge_delay + 0.25)
	check_near(stamina.value, after_launch + stamina.recharge_rate * 0.25, 0.001, "the pause is taken out of the step")


func test_by_default_it_refills_at_once_with_no_lockout() -> void:
	while stamina.spend():
		pass
	var empty := stamina.value
	stamina.update(0.1)
	check_near(stamina.value, empty + stamina.recharge_rate * 0.1, 0.001, "it refills straight after a launch")
	stamina.update(stamina.launch_cost / stamina.recharge_rate)
	check(not stamina.is_exhausted, "running out doesn't lock launching")
	check(stamina.spend(), "it launches as soon as it can pay")


func test_exhaustion_lasts_until_the_recovery_level() -> void:
	stamina.recharge_delay = 1.0
	stamina.recover_at = 30.0
	while stamina.spend():
		pass
	stamina.update(stamina.recharge_delay)
	stamina.update((stamina.recover_at - stamina.launch_cost) / stamina.recharge_rate)
	check(stamina.value >= stamina.launch_cost, "set-up: it has enough for one launch")
	check(stamina.is_exhausted, "still exhausted below the recovery level")
	check(not stamina.spend(), "so it can't launch")
	stamina.update(stamina.launch_cost / stamina.recharge_rate + 0.01)
	check(not stamina.is_exhausted, "at the recovery level it's over")
	check(stamina.spend(), "and it can launch again")


func test_the_shown_bar_ticks_down_to_the_real_value() -> void:
	stamina.display_value = stamina.max_stamina
	stamina.spend()
	check_equal(stamina.display_value, stamina.max_stamina, "a launch doesn't jump the shown bar")
	var step := stamina.launch_cost / stamina.display_drain_rate * 0.5
	stamina.update(step)
	check(stamina.display_value < stamina.max_stamina and stamina.display_value > stamina.value, "it ticks down")
	stamina.update(step * 1.5)
	check_equal(stamina.display_value, stamina.value, "and stops at the real value")


func test_the_shown_bar_follows_a_refill() -> void:
	stamina.spend()
	stamina.update(stamina.recharge_delay + 1.0)
	check_equal(stamina.display_value, stamina.value, "it rises with the refill")


func test_a_blocked_press_does_not_delay_the_recharge() -> void:
	stamina.recharge_delay = 1.0
	while stamina.spend():
		pass
	stamina.update(stamina.recharge_delay * 0.9)
	stamina.spend()
	stamina.update(stamina.recharge_delay * 0.1 + 1.0)
	check(stamina.value > 0.0, "the pause runs on from the last real launch")
