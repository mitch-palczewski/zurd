extends "res://tests/test_case.gd"

## The progress overlay and its cloud log (plan 2026-12-06-progress-screen): every cloud made since the
## game started is recorded (not the F9 cheat's), and Select / Tab pauses the game and shows them in a
## row with ends; only the selected cloud turns. Contacts are emitted as in test_cloud_threshold.gd.

const AREA := Vector3(0.0, 100.0, 300.0)
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
const CLEAR_GAP := 6.0

var world: Node3D
var manager: MassManager
var overlay: ProgressOverlay
## Every object_fused emission: [mass, piece].
var fused: Array


func before_each() -> void:
	CloudLog.clear()
	world = await load_world(false)
	manager = get_mass_manager(world)
	overlay = world.get_node(^"ProgressOverlay") as ProgressOverlay
	fused = watch(EventBus.object_fused)


func after_each() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.close()
	get_tree().paused = false
	CloudLog.clear()


func test_a_cloud_is_recorded_with_its_size_and_objects() -> void:
	manager.cloud_threshold_count = 3
	var mass := await _make_mass(AREA)
	await _add_third(mass)
	if not check(mass.is_cloud, "set-up: a cloud formed"):
		return
	check_equal(CloudLog.records.size(), 1, "the log records it")
	var record := CloudLog.records[0]
	check_equal(record.number, 1, "as the first cloud")
	check_equal(record.object_count, mass.get_part_count(), "with every object in it")
	check_equal(record.inventory, {"GEO_Stock_07": 1, "GEO_Stock_06": 1, "GEO_Stock_05": 1} as Dictionary[String, int],
			"and how many of each, by file name")
	var total := 0
	for count: int in record.inventory.values():
		total += count
	check_equal(total, record.object_count, "the inventory adds up to its objects")
	check(record.size.x > 0.0 and record.size.y > 0.0 and record.size.z > 0.0, "it has a size in metres %s" % record.size)
	check(not record.meshes.is_empty(), "and its meshes, to show it")
	world.queue_free()
	await wait_frames(2)
	check_equal(CloudLog.records.size(), 1, "the record outlives the world")


func test_a_grown_object_is_recorded_with_every_copy() -> void:
	# Plan 2026-12-07-grown-object-clouds: an object grown from copies of one asset counts each copy.
	manager.cloud_threshold_count = 4
	var mass := await _make_mass(AREA)
	var slab: MassPiece = null
	for piece in mass.pieces:
		if CloudRecord.get_object_name(piece.source_scene_path) == "GEO_Stock_07":
			slab = piece
	if not check(slab != null, "set-up: the sculpture holds the slab"):
		return
	slab.parts.absorb(ObjectParts.new(1.0), manager.combine_size_mode)
	slab.parts.absorb(ObjectParts.new(1.0), manager.combine_size_mode)
	mass.refresh()
	await wait_physics(2)
	if not check(mass.is_cloud, "set-up: a slab grown to 3 copies plus one other object make a cloud"):
		return
	var record := CloudLog.records[0]
	check_equal(record.inventory, {"GEO_Stock_07": 3, "GEO_Stock_06": 1} as Dictionary[String, int],
			"every copy of the grown slab is counted")
	check_equal(record.object_count, 4, "and in the total")


func test_a_cheat_cloud_is_not_recorded() -> void:
	manager.form_cloud_near(AREA, AREA)
	await wait_physics(2)
	check(manager.clouds_formed == 1, "set-up: F9 made a cloud")
	check(CloudLog.records.is_empty(), "the log skips it")


func test_opening_pauses_the_game_and_hides_the_huds() -> void:
	var ship_hud := world.find_child("ShipHud", true, false) as CanvasLayer
	check(ship_hud != null and ship_hud.visible, "set-up: the ship HUD shows")
	var body := spawn_object(SLAB, AREA, 1.0, Vector3(0.0, 0.0, 20.0))
	await wait_physics(2)
	await overlay.open()
	check(overlay.is_open() and overlay.visible, "the overlay opens")
	check(get_tree().paused, "the game pauses")
	check(not ship_hud.visible, "and the ship HUD is hidden")
	var at := body.global_position
	await wait_physics(5)
	check(body.global_position.is_equal_approx(at), "the world stands still")
	overlay.close()
	check(not get_tree().paused and not overlay.visible, "closing it lets the game carry on")
	check(ship_hud.visible, "and brings the HUD back")
	await wait_physics(5)
	check(not body.global_position.is_equal_approx(at), "the world moves again")


func test_the_open_button_opens_and_closes_it() -> void:
	await tap(ProgressOverlay.OPEN_ACTION)
	await wait_frames(2)
	check(overlay.is_open() and get_tree().paused, "the button opens it")
	await tap(ProgressOverlay.OPEN_ACTION)
	await wait_frames(2)
	check(not overlay.is_open() and not get_tree().paused, "and again closes it")


func test_the_row_has_ends_and_only_the_selected_cloud_turns() -> void:
	for i in 7:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	check_equal(overlay.get_selected(), 6, "the last cloud made is selected")
	check_equal(overlay.get_first_visible(), 2, "and the row shows the last five")
	overlay.move_selection(1)
	check_equal(overlay.get_selected(), 6, "the row stops at its last cloud")
	await tap(ProgressOverlay.LEFT_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 5, "left moves the selection")
	for i in 10:
		overlay.move_selection(-1)
	check_equal(overlay.get_selected(), 0, "it stops at the first cloud")
	check_equal(overlay.get_first_visible(), 0, "and the row scrolls to keep it in view")
	await tap(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 1, "right moves it back")
	var selected := overlay.get_model(CloudLog.records[1])
	var other := overlay.get_model(CloudLog.records[2])
	var turned := selected.rotation.y
	var still := other.rotation.y
	await wait_frames(5)
	check(not is_equal_approx(selected.rotation.y, turned), "the selected cloud turns")
	check(is_equal_approx(other.rotation.y, still), "the others stand still")
	check(other.is_inside_tree() and selected.is_inside_tree(), "both are in the row")


func test_with_no_clouds_it_still_opens() -> void:
	await overlay.open()
	check(overlay.is_open() and overlay.get_selected_record() == null, "it opens with nothing selected")
	overlay.move_selection(1)
	check_equal(overlay.get_selected(), 0, "and moving does nothing")


func _fake_record(number: int) -> CloudRecord:
	var record := CloudRecord.new()
	record.number = number
	record.object_count = 1
	record.inventory = {"Box": 1}
	record.size = Vector3.ONE
	var box := BoxMesh.new()
	record.meshes.append({"mesh": box, "transform": Transform3D.IDENTITY})
	return record


## A mass of two different objects at [param at], apart enough not to touch.
func _make_mass(at: Vector3) -> SculptureMass:
	var a := spawn_object(SLAB, at)
	var b := spawn_beside(OTHER, a, Vector3.DOWN, CLEAR_GAP)
	for i in manager.hits_to_fuse:
		a.body_entered.emit(b)
	await wait_physics(2)
	return fused[-1][0] as SculptureMass


## Fuses a third, different object into [param mass].
func _add_third(mass: SculptureMass) -> void:
	var third := spawn_beside(THIRD, mass, Vector3.UP, CLEAR_GAP)
	for i in manager.hits_to_fuse:
		third.body_entered.emit(mass)
	await wait_physics(2)
