extends "res://tests/test_case.gd"

## The progress overlay and its cloud log (plan 2026-12-06-progress-screen): every cloud made since the
## game started is recorded, and Select / Tab pauses the game and shows them in a grid 4 across
## (plan 2026-12-08-progress-grid): the selected cloud turns, grows and has a pulsing halo.
## Contacts are emitted as in test_cloud_threshold.gd.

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


func test_the_backdrop_is_out_of_focus_like_the_pause_screen() -> void:
	await overlay.open()
	var blur := overlay.get_blur()
	var pause := world.get_node(^"PauseScreen") as PauseScreen
	check(blur != null and blur.visible, "a blur covers the game")
	var shader := (blur.material as ShaderMaterial).shader
	check(shader == pause.blur_shader, "with the pause screen's own blur")
	check(not ResourceLoader.exists("res://assets/shaders/desaturate.gdshader"), "and nothing desaturates any more")


func test_the_grid_runs_left_to_right_and_only_the_selection_moves() -> void:
	for i in 7:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	check_equal(overlay.get_selected(), 6, "the last cloud made is selected")
	var slots: Array[Vector2] = []
	for i in 7:
		slots.append(overlay.get_slot_for(i).position)
	check(slots[1].x > slots[0].x and is_equal_approx(slots[1].y, slots[0].y), "clouds run left to right")
	check(is_equal_approx(slots[4].x, slots[0].x) and slots[4].y > slots[0].y, "four across, then a new row below")
	overlay.move_selection(1)
	check_equal(overlay.get_selected(), 6, "it stops at the last cloud")
	await tap(ProgressOverlay.UP_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 2, "up moves a row")
	overlay.move_row(-1)
	check_equal(overlay.get_selected(), 2, "and stops at the top row")
	await tap(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 3, "right moves one")
	overlay.move_selection(1)
	check_equal(overlay.get_selected(), 4, "and runs on into the next row")
	await tap(ProgressOverlay.LEFT_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 3, "left runs back")
	overlay.move_row(1)
	check_equal(overlay.get_selected(), 6, "down past the last cloud lands on it")
	overlay.move_row(1)
	check_equal(overlay.get_selected(), 6, "and stops at the bottom row")
	var still := true
	for i in 7:
		still = still and overlay.get_slot_for(i).position.is_equal_approx(slots[i])
	check(still, "every cloud kept its slot while the selection moved")
	overlay.select(1)
	var selected := overlay.get_model(CloudLog.records[1])
	var other := overlay.get_model(CloudLog.records[2])
	var turned := selected.rotation.y
	var other_turn := other.rotation.y
	await wait_frames(5)
	check(not is_equal_approx(selected.rotation.y, turned), "the selected cloud turns")
	check(is_equal_approx(other.rotation.y, other_turn), "the others stand still")


func test_past_its_rows_the_grid_shifts_a_row() -> void:
	for i in 14:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	check_equal(overlay.get_first_visible(), 4, "with 4 rows of clouds, the last three show")
	check(overlay.get_slot_for(13) != null, "the last cloud is in view")
	overlay.move_row(-1)
	overlay.move_row(-1)
	check_equal(overlay.get_first_visible(), 4, "moving within the rows on screen doesn't shift them")
	overlay.move_row(-1)
	check_equal(overlay.get_selected(), 1, "set-up: the selection reached the first row")
	check_equal(overlay.get_first_visible(), 0, "the grid shifts down one row to show it")
	check(overlay.get_slot_for(13) == null, "the last row is out of view")


func test_the_selected_cloud_grows() -> void:
	for i in 3:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	await wait_frames(30)
	var selected := overlay.get_model(CloudLog.records[2])
	var other := overlay.get_model(CloudLog.records[1])
	check(selected.scale.x > other.scale.x * 1.05, "the selected cloud is bigger than the others")
	var normal := other.scale.x
	overlay.select(1)
	await wait_frames(30)
	check(other.scale.x > selected.scale.x * 1.05, "the new selection grows")
	check_near(selected.scale.x, normal, 0.001, "and the old one is back to the others' size")


func test_the_halo_hugs_the_selection_and_swells_with_the_pause_pulse() -> void:
	# Plan 2026-12-08-form-fitting-halo: a glow on the selected cloud's own slot, following its outline.
	for i in 3:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	await wait_frames(1)
	check(overlay.get_halo_slot() == overlay.get_slot_for(2), "the selected cloud glows")
	var glowing := 0
	for i in 3:
		if overlay.get_slot_for(i).material != null:
			glowing += 1
	check_equal(glowing, 1, "and no other")
	overlay.select(0)
	await wait_frames(1)
	check(overlay.get_halo_slot() == overlay.get_slot_for(0), "the glow follows the selection")
	var pause := world.get_node(^"PauseScreen") as PauseScreen
	var frames := int(pause.pulse_period * 0.5 * Engine.physics_ticks_per_second)
	var wide := overlay.get_halo_width()
	var colour := overlay.get_halo_color()
	check(wide > 0.0, "it reaches out from the cloud")
	await wait_frames(frames)
	check(overlay.get_halo_width() < wide * 0.9, "half a pause pulse later it has drawn in")
	await wait_frames(frames)
	check_near(overlay.get_halo_width(), wide, wide * 0.02, "and a whole pulse later it has swollen back")
	check(not overlay.get_halo_color().is_equal_approx(colour), "its colour has moved on")
	check_equal(overlay.get_halo_color().a, colour.a, "its opacity never changes")
	overlay.close()
	check(overlay.get_halo_slot() == null, "closing puts it out")


func test_with_no_clouds_it_still_opens() -> void:
	await overlay.open()
	check(overlay.is_open() and overlay.get_selected_record() == null, "it opens with nothing selected")
	check(overlay.get_halo_slot() == null, "and nothing glows")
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
