extends "res://tests/test_case.gd"

## A round (plan 2026-12-05-progression-mode): in Progression the world starts with clouds of 5 and
## Peaceful Zurds; each cloud steps the size and the Zurds up at once (plan
## 2026-12-06-fluid-zurd-progression: Easy after the first cloud, Hard after the fourth), the
## Zurds already flying taking each step; fixed choices hold all round; the clock runs the round length
## and ends the round, pausing the game behind the fashion show. The world has no terrain; the
## ship hovers at 100 m.

const RoundKeeperScript := preload("res://scenes/world/round_keeper.gd")

var world: Node3D
var keeper: RoundKeeperScript
var director: ZurdDirector
var manager: MassManager
var ship: PlayerShip


func after_each() -> void:
	if keeper and is_instance_valid(keeper):
		keeper.release_pause()
	get_tree().paused = false
	Difficulty.set_level(Difficulty.PROGRESSION)
	Difficulty.set_cloud_size(0)
	Difficulty.set_round_minutes(Difficulty.DEFAULT_ROUND_MINUTES)


func test_progression_starts_small_and_peaceful() -> void:
	await _setup()
	check(keeper.enabled and keeper.zurds_progress and keeper.sizes_progress, "set-up: a round in Progression")
	check_equal(manager.cloud_threshold_count, 5, "the first cloud takes 5 objects")
	check(director.difficulty == Difficulty.settings_for(Difficulty.PEACEFUL), "the Zurds start Peaceful")
	check_near(keeper.time_left, Difficulty.DEFAULT_ROUND_MINUTES * 60.0, 1.0, "the clock starts at the round length")
	check(keeper.get_node_or_null(^"RoundHud") != null, "the round has its HUD (the fashion show at the end)")
	var text := keeper.get_round_text()
	check(text.contains("clouds 0") and text.contains("next 5") and text.contains("Peaceful"), "its text shows the clouds, the next size and the Zurds (%s)" % text)
	check(keeper.get_clock_text() == "%d:00" % Difficulty.DEFAULT_ROUND_MINUTES or keeper.get_clock_text() == "%d:59" % (Difficulty.DEFAULT_ROUND_MINUTES - 1), "and the clock (%s)" % keeper.get_clock_text())


func test_a_cloud_steps_the_size_and_the_zurds_up_at_once() -> void:
	await _setup()
	# Far beyond the blast's reach, so it stays to take the new level.
	var zurd := director.spawn_zurd(ship.global_position + Vector3(director.blast_radius + 300.0, 0.0, 0.0))
	check(zurd.difficulty == Difficulty.settings_for(Difficulty.PEACEFUL), "set-up: a Peaceful Zurd")
	manager.form_cloud_near(ship.global_position, ship.global_position + Vector3(0.0, 0.0, -40.0))
	await wait_frames(2)
	check_equal(keeper.clouds_made, 1, "the cloud counts")
	check_equal(manager.cloud_threshold_count, 10, "the next cloud takes 10 at once")
	var easy := Difficulty.settings_for(Difficulty.EASY)
	check(director.difficulty == easy, "and the Zurds are Easy at once")
	check(zurd.difficulty == easy, "the Zurd already flying too")
	check_near(zurd.anger.temper, zurd.temperament.temper * easy.anger_gain, 0.0001, "its temper takes Easy's anger gain")
	check_equal(keeper.get_intensity_text(), "1.00 (Easy)", "the testing HUD's text")


func test_each_cloud_is_a_step_part_way_between_levels() -> void:
	await _setup()
	var zurd := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -500.0))
	check_equal(keeper.get_intensity_text(), "0.00 (Peaceful)", "set-up: Peaceful before any cloud")
	keeper._on_cloud_formed(null)
	keeper._on_cloud_formed(null)
	check_near(keeper.intensity, 1.75, 0.0001, "a second cloud is three quarters of the way from Easy to Normal")
	var part_way := director.difficulty
	check_near(part_way.anger_gain, 0.9, 0.0001, "with the numbers three quarters of the way")
	check(zurd.difficulty == part_way, "taken at once by the Zurd flying")
	check_equal(keeper.get_intensity_text(), "1.75 (Easy → Normal)", "the testing HUD's text")
	keeper._on_cloud_formed(null)
	check_equal(keeper.get_intensity_text(), "2.50 (Normal → Hard)", "a third is halfway from Normal to Hard")
	keeper._on_cloud_formed(null)
	check(director.difficulty == Difficulty.settings_for(Difficulty.HARD), "and a fourth is exactly Hard")


func test_the_steps_follow_the_table_to_hard() -> void:
	await _setup()
	var levels: Array[StringName] = []
	var sizes: Array[int] = []
	for made in 8:
		keeper._on_cloud_formed(null)
		levels.append(keeper.level)
		sizes.append(manager.cloud_threshold_count)
	check_equal(sizes, [10, 15, 25, 40, 60, 80, 100, 120] as Array[int], "each cloud steps the size")
	var expected: Array[StringName] = [&"easy", &"easy", &"normal", &"hard", &"hard", &"hard", &"hard", &"hard"]
	check_equal(levels, expected, "and the Zurds by the table")
	await wait_frames(2)
	check(director.difficulty == Difficulty.settings_for(Difficulty.HARD), "the last step: Hard")


func test_fixed_choices_hold_all_round() -> void:
	Difficulty.set_level(Difficulty.HARD)
	Difficulty.set_cloud_size(25)
	await _setup()
	check_equal(manager.cloud_threshold_count, 25, "a fixed cloud size")
	check(director.difficulty == Difficulty.settings_for(Difficulty.HARD), "a fixed Zurd level")
	for made in 5:
		keeper._on_cloud_formed(null)
	await wait_frames(2)
	check_equal(manager.cloud_threshold_count, 25, "the size holds through clouds")
	check(director.difficulty == Difficulty.settings_for(Difficulty.HARD), "so do the Zurds")
	Difficulty.set_level(Difficulty.EASY)
	check(director.difficulty == Difficulty.settings_for(Difficulty.HARD), "and a running world keeps its level when the choice changes")


func test_the_clock_ends_the_round() -> void:
	Difficulty.set_round_minutes(5)
	await _setup()
	check_near(keeper.round_length, 300.0, 0.001, "the round length choice sets the clock")
	var ended := watch(EventBus.round_ended)
	keeper._on_cloud_formed(null)
	keeper.time_left = keeper.warning_time - 1.0
	check(keeper.is_ending(), "the last minute warns")
	keeper.time_left = 0.3
	var over := await wait_until(func() -> bool: return keeper.is_over, 3.0)
	check(over, "at 0 the round is over")
	check(get_tree().paused, "the game pauses")
	check(ended.size() == 1 and ended[0][0] == 1, "round_ended says how many clouds were made")
	var fashion_show := keeper.get_node(^"RoundHud").get(&"fashion_show") as CanvasLayer
	check(fashion_show != null and fashion_show.is_inside_tree(), "behind the fashion show")
	var time_left := keeper.time_left
	await wait_frames(3)
	check_equal(keeper.time_left, time_left, "and the clock stops")
	keeper.release_pause()
	check(not get_tree().paused, "the show's way out unpauses")


func test_turned_off_it_leaves_the_world_alone() -> void:
	world = await load_world(false)
	keeper = world.find_child("RoundKeeper", true, false) as RoundKeeperScript
	manager = get_mass_manager(world)
	director = get_zurd_director(world)
	check(keeper != null and not keeper.enabled, "set-up: the keeper is off (tests' default)")
	check_equal(manager.cloud_threshold_count, 40, "the MassManager keeps its own cloud size")
	check(director.difficulty == Difficulty.settings_for(Difficulty.NORMAL), "the Zurds are Normal")
	check(keeper.get_node_or_null(^"RoundHud") == null, "and there's no round HUD")


func _setup() -> void:
	world = await load_world(false, false, true)
	keeper = world.find_child("RoundKeeper", true, false) as RoundKeeperScript
	director = get_zurd_director(world)
	manager = get_mass_manager(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	await wait_physics(1)
