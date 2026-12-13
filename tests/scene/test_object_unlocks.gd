extends "res://tests/test_case.gd"

## Object unlocks (plan 2026-12-12-object-unlocks): a run starts with the catalog's ten starters, and
## every cloud unlocks 1–3 more, shown on the unlock card while the game is frozen.

const AREA := Vector3(0.0, 100.0, 300.0)

var world: Node3D
var ship: PlayerShip
var launcher: LaunchObjectComponent
var station: LaunchStation
var card: UnlockCard


func before_each() -> void:
	world = await load_world(false)
	ship = get_ship(world)
	launcher = ship.get_node(^"LaunchMuzzle")
	station = ship.get_node(^"Stations/StationLaunch")
	card = world.get_node(^"UnlockCard") as UnlockCard


func after_each() -> void:
	if card and is_instance_valid(card):
		card.close()
	get_tree().paused = false


func test_a_run_starts_with_the_starters_only() -> void:
	var unlocked := launcher.get_unlocked_entries()
	check_equal(unlocked.size(), 10, "ten objects to start with")
	check(unlocked.all(func(entry: ObjectCatalogEntry) -> bool: return entry.starter), "all of them starters")
	check_equal(launcher.get_object_count(), 10, "the station steps through those ten")
	var only_starters := true
	for i in 40:
		var scene := launcher.get_object_scene(launcher.pick_random_index())
		only_starters = only_starters and launcher.catalog.find_entry(scene).starter
	check(only_starters, "and random picks are only ever starters")
	var stepped_ok := true
	for i in 15:
		station.step(1)
		stepped_ok = stepped_ok and launcher.is_unlocked(station.get_selected_scene())
	check(stepped_ok, "stepping only shows unlocked objects")


func test_a_cloud_unlocks_one_to_three_new_objects() -> void:
	var events := watch(EventBus.objects_unlocked)
	launcher.unlock_weights = PackedFloat32Array([1.0, 0.0, 0.0])
	launcher._on_cloud_formed(null)
	check_equal(launcher.get_object_count(), 11, "weights [1, 0, 0] unlock one")
	check_equal(events.size(), 1, "and announce it")
	var first: Array = events[0][0]
	check(first.size() == 1 and launcher.is_unlocked(first[0]), "the one unlocked")
	check(not launcher.catalog.find_entry(first[0]).starter, "a locked one, not a starter")
	launcher.unlock_weights = PackedFloat32Array([0.0, 0.0, 1.0])
	launcher._on_cloud_formed(null)
	check_equal(launcher.get_object_count(), 14, "[0, 0, 1] unlock three")
	var second: Array = events[1][0]
	check(not second.has(first[0]), "never one already unlocked")
	launcher.unlock_weights = PackedFloat32Array([75.0, 20.0, 5.0])
	var counts := {1: 0, 2: 0, 3: 0}
	for i in 400:
		counts[launcher.roll_unlock_count()] += 1
	check(counts[1] > counts[2] and counts[2] > counts[3] and counts[3] > 0, "one is most common, three rare (%s)" % counts)


func test_with_everything_unlocked_a_cloud_unlocks_nothing() -> void:
	launcher.unlock_all()
	check_equal(launcher.get_locked_entries().size(), 0, "set-up: all unlocked")
	var events := watch(EventBus.objects_unlocked)
	launcher._on_cloud_formed(null)
	check(events.is_empty(), "no unlock to announce")
	await wait_seconds(card.open_delay + 0.2)
	check(not card.is_open(), "and no card")


func test_the_pedestal_jumps_to_the_new_object_unless_locked() -> void:
	launcher.unlock_weights = PackedFloat32Array([1.0, 0.0, 0.0])
	launcher._on_cloud_formed(null)
	var newest := launcher.get_unlocked_entries().filter(func(entry: ObjectCatalogEntry) -> bool: return not entry.starter)
	check_equal(station.get_selected_scene(), newest[0].scene, "the pedestal shows the new object")
	check(station.preview == null or station.preview.get_shown_scene() == newest[0].scene, "on the pedestal itself")
	station.toggle_lock()
	var kept := station.get_selected_scene()
	launcher._on_cloud_formed(null)
	check_equal(station.get_selected_scene(), kept, "locked, it keeps its object")
	check_equal(launcher.get_object_scene(station.selected_index), kept, "at its new place in the list")
	station.toggle_lock()


func test_a_cloud_freezes_the_game_and_shows_the_card_until_x() -> void:
	var manager := get_mass_manager(world)
	launcher.unlock_weights = PackedFloat32Array([0.0, 1.0, 0.0])
	var events := watch(EventBus.objects_unlocked)
	var cloud := manager.form_random_cloud(AREA)
	check(cloud != null, "set-up: a cloud forms")
	check_equal(events.size(), 1, "it unlocks objects")
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	var early := false
	while fx.is_payoff_playing():
		early = early or card.is_open()
		await wait_frames(1)
	check(not early, "the card waits while the cloud's colour pulses play out")
	var opened := await wait_until(func() -> bool: return card.is_open(), 3.0)
	check(opened, "then it opens")
	check(get_tree().paused, "the game freezes")
	check_equal(card.get_holders().size(), 2, "one turning object per new one")
	var holder := card.get_holders()[0]
	var turn := holder.rotation.y
	var meshes := holder.find_children("*", "MeshInstance3D", true, false)
	check(not meshes.is_empty(), "each a copy of the object's meshes")
	await get_tree().create_timer(0.2, true, false, true).timeout
	check(not is_equal_approx(holder.rotation.y, turn), "turning while frozen")
	await tap(UnlockCard.CLOSE_ACTION)
	await wait_frames(2)
	check(card.is_open(), "X does nothing before min_open_time")
	await get_tree().create_timer(card.min_open_time, true, false, true).timeout
	var launched := watch(EventBus.object_launched)
	await tap(UnlockCard.CLOSE_ACTION)
	await wait_frames(3)
	check(not card.is_open() and not get_tree().paused, "then X closes it and the game carries on")
	check(launched.is_empty(), "without also launching")
