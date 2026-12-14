extends "res://tests/test_case.gd"

## Latched Zurds drain the arsenal (plan 2026-12-13-latch-drains-arsenal): each latched Zurd eats the
## pedestal's object every drain_time it stays on; the object jiggles and pulses red meanwhile, floats off
## when eaten, and with nothing left the run ends on the game over screen.

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip
var launcher: LaunchObjectComponent
var station: LaunchStation
var drain: ArsenalDrain
var game_over: GameOverScreen
var requested: Array[String] = []


func before_each() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	ship.stamina.recover_rate = 1000.0
	launcher = ship.get_node(^"LaunchMuzzle")
	station = ship.get_node(^"Stations/StationLaunch")
	drain = ship.get_node(^"Stations/ArsenalDrain")
	game_over = world.get_node(^"GameOverScreen") as GameOverScreen
	requested.clear()
	game_over.change_scene = func(path: String) -> void: requested.append(path)
	director.start_threat()
	await wait_physics(1)


func after_each() -> void:
	get_tree().paused = false


func test_a_latched_zurd_eats_the_shown_object_every_drain_time() -> void:
	drain.drain_time = 0.6
	var eaten := watch(EventBus.object_drained)
	var zurd := await _latched_zurd(Vector3(40.0, 0.0, -40.0))
	if zurd == null:
		return
	var size := zurd.size
	var first_shown := station.get_selected_scene()
	if not check(await wait_until(func() -> bool: return eaten.size() >= 1, 3.0), "it eats an object"):
		return
	check(eaten[0][0] == first_shown, "the one shown on the pedestal")
	check(eaten[0][1] == zurd, "and says which Zurd ate it")
	check(not launcher.is_unlocked(first_shown), "it's out of the arsenal")
	check(launcher.get_starter_scenes().has(first_shown), "even though it was a starter")
	check_equal(launcher.get_object_count(), 9, "nine left")
	check(station.get_selected_scene() != first_shown, "the pedestal moves on to another")
	var never_again := true
	for i in 20:
		station.step(1)
		never_again = never_again and station.get_selected_scene() != first_shown
	check(never_again, "stepping never shows it again")
	check(await wait_until(func() -> bool: return eaten.size() >= 2, 3.0), "it eats another while it stays on")
	check(zurd.is_latched(), "it stays latched")
	check_equal(zurd.size, size, "and doesn't grow")


func test_shaking_it_off_in_time_saves_the_object() -> void:
	drain.drain_time = 2.0
	var eaten := watch(EventBus.object_drained)
	var zurd := await _latched_zurd(Vector3(40.0, 0.0, -40.0))
	if zurd == null:
		return
	await wait_seconds(0.8)
	var preview := station.preview
	check(preview.get_threat() > 0.2, "the object is under threat (%.2f)" % preview.get_threat())
	var copy := preview.get_shown_copy()
	var meshes := copy.find_children("*", "MeshInstance3D", true, false)
	check(meshes.all(func(m: MeshInstance3D) -> bool: return m.material_overlay == preview.get_threat_overlay()),
			"it pulses red")
	var rest: Vector3 = copy.get_meta(&"_rest_scale")
	var moved := false
	for i in 20:
		await wait_frames(1)
		moved = moved or not copy.scale.is_equal_approx(rest)
	check(moved, "and jiggles")
	zurd.expel(ship.global_position)
	await wait_seconds(2.0)
	check(eaten.is_empty(), "shaken off in time, nothing is eaten")
	await wait_frames(2)
	check_equal(preview.get_threat(), 0.0, "the threat is over")
	check(meshes.all(func(m: MeshInstance3D) -> bool: return m.material_overlay == null), "no more red")
	check(copy.scale.is_equal_approx(rest), "and it's back at rest")


func test_each_latched_zurd_eats_on_its_own_count() -> void:
	drain.drain_time = 1.0
	var eaten := watch(EventBus.object_drained)
	var first := await _latched_zurd(Vector3(30.0, 0.0, -30.0))
	var second := await _latched_zurd(Vector3(-30.0, 0.0, -30.0))
	if first == null or second == null:
		return
	var both := await wait_until(func() -> bool:
		var eaters := eaten.map(func(call: Array) -> Node3D: return call[1])
		return eaters.has(first) and eaters.has(second), 4.0)
	check(both, "both Zurds eat an object")


func test_an_eaten_object_floats_off_and_eats_stack() -> void:
	var preview := station.preview
	await wait_seconds(0.4)
	var shown := station.get_selected_scene()
	var copy := preview.get_shown_copy()
	var height := copy.global_position.y
	station.drain_shown(null)
	check_equal(preview.get_consuming_count(), 1, "the eaten copy floats off")
	check(preview.get_shown_copy() != copy, "the pedestal turns to the next object")
	check(station.get_selected_scene() != shown, "a new one")
	var overlay_ok := copy.find_children("*", "MeshInstance3D", true, false).all(
			func(m: MeshInstance3D) -> bool: return m.material_overlay != null)
	check(overlay_ok, "still flashing red")
	await wait_seconds(0.5)
	check(is_instance_valid(copy) and copy.global_position.y > height, "rising")
	station.drain_shown(null)
	check_equal(preview.get_consuming_count(), 2, "a second eat floats off alongside")
	await wait_seconds(preview.consume_time + 0.2)
	check(not is_instance_valid(copy), "each is gone after consume_time")
	check_equal(preview.get_consuming_count(), 0, "both")


func test_a_locked_object_is_eaten_and_unlocks() -> void:
	station.toggle_lock()
	var locked := station.get_selected_scene()
	station.drain_shown(null)
	check(not launcher.is_unlocked(locked), "the locked object is eaten too")
	check(not station.is_locked and not station.preview.is_lock_shown(), "and the lock comes off")


func test_a_cloud_can_unlock_an_eaten_object_again() -> void:
	var shown := station.get_selected_scene()
	station.drain_shown(null)
	check_equal(launcher.get_removed_count(), 1, "set-up: one eaten")
	launcher.unlock_random(100)
	check(launcher.is_unlocked(shown), "a cloud can bring it back")
	check_equal(launcher.get_removed_count(), 0, "it's no longer counted as eaten")


func test_eating_the_last_object_ends_the_run() -> void:
	var emptied := watch(EventBus.arsenal_emptied)
	for i in 9:
		station.drain_shown(null)
	check(emptied.is_empty(), "nine eaten: the run goes on")
	station.drain_shown(null)
	check_equal(emptied.size(), 1, "the tenth empties the arsenal")
	check(station.get_selected_scene() == null, "nothing left to show")
	check(game_over.is_pending() and not game_over.is_open(), "the game over screen waits for the float")
	check(await wait_until(func() -> bool: return game_over.is_open(), game_over.open_delay + 1.0), "then opens")
	check(get_tree().paused, "the game stops")
	check_near(game_over.get_cover().color.a, 0.5, 0.001, "under a red cover at 50%")
	check(game_over.get_question().contains("Try again?"), "asking to try again")
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(not (world.get_node(^"PauseScreen") as PauseScreen).is_open(), "the pause menu doesn't open over it")
	check(game_over.is_yes_picked(), "it starts on Yes")
	await tap(GameOverScreen.CHOOSE_ACTION)
	await wait_frames(2)
	check_equal(requested, [world.scene_file_path], "Yes starts this world over")
	check(not get_tree().paused, "unpaused")


func test_no_goes_back_to_the_main_menu() -> void:
	game_over.open()
	await tap(&"ship_turn_right")
	await wait_frames(1)
	check(not game_over.is_yes_picked(), "right picks No")
	await tap(GameOverScreen.CHOOSE_ACTION)
	await wait_frames(2)
	check_equal(requested, [GameOverScreen.MAIN_MENU_PATH], "No goes to the main menu")


## A Hostile Zurd at [param offset] from the ship that latches on, at wanted level 5. Null if it didn't.
func _latched_zurd(offset: Vector3) -> Zurd:
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	for i in threat.wave_sizes.size():
		threat.wave_sizes[i] = 0
	if director.get_threat_level() < 5:
		threat.reset()
		threat.add(threat.level_scores[5])
	var zurd := director.spawn_zurd(ship.global_position + offset)
	zurd.ship_attack_chance = 1.0
	zurd.latch_chance = 1.0
	zurd.set_hostile(true)
	var latched := await wait_until(func() -> bool: return zurd.is_latched(), 10.0)
	check(latched, "set-up: a Zurd latches on")
	return zurd if latched else null


func test_the_first_latch_level_drains_slower() -> void:
	# Plan 2026-12-14-difficulty-floor.
	var zurd := await _latched_zurd(Vector3(40.0, 0.0, -40.0))
	if zurd == null:
		return
	check_equal(drain.get_drain_time(zurd), drain.drain_time, "at the top level it eats every drain_time")
	director.threat.reset()
	director.threat.add(director.threat.level_scores[4])
	check(drain.slow_drain_time > drain.drain_time, "below it, slower")
	check_equal(drain.get_drain_time(zurd), drain.slow_drain_time, "at level 4 it eats every slow_drain_time")
	director.threat.reset()
	director.threat.add(director.threat.level_scores[director.threat.latch_level])
	check_equal(drain.get_drain_time(zurd), drain.slow_drain_time, "and at the latch level too")
