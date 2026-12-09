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
	check(record.meshes[0].get("material") is BaseMaterial3D, "with each object's own material, for its colours")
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
	check_equal(overlay.get_selected(), 0, "the top-left cloud is selected")
	var slots: Array[Vector2] = []
	for i in 7:
		slots.append(overlay.get_slot_for(i).position)
	check(slots[1].x > slots[0].x and is_equal_approx(slots[1].y, slots[0].y), "clouds run left to right")
	check(is_equal_approx(slots[4].x, slots[0].x) and slots[4].y > slots[0].y, "four across, then a new row below")
	overlay.select(6)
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
	check_equal(overlay.get_first_visible(), 0, "the grid opens at its top row")
	check(overlay.get_slot_for(13) == null, "the fourth row is out of view")
	overlay.move_row(1)
	overlay.move_row(1)
	check_equal(overlay.get_first_visible(), 0, "moving within the rows on screen doesn't shift them")
	overlay.move_row(1)
	check_equal(overlay.get_selected(), 12, "set-up: the selection reached the fourth row")
	check_equal(overlay.get_first_visible(), 4, "the grid shifts up one row to show it")
	check(overlay.get_slot_for(13) != null, "the last cloud is in view")


func test_it_always_opens_at_the_top_left_cloud() -> void:
	for i in 14:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	check_equal(overlay.get_selected(), 0, "the top-left cloud is selected")
	overlay.select(13)
	overlay.close()
	CloudLog.records.append(_fake_record(15))
	await overlay.open()
	check_equal(overlay.get_selected(), 0, "reopened, after moving away and another cloud, it is the top-left again")
	check_equal(overlay.get_first_visible(), 0, "with the grid back at its top row")


func test_no_clouds_yet_is_in_the_pause_screen_typeface() -> void:
	await overlay.open()
	var pause := world.get_node(^"PauseScreen") as PauseScreen
	var label := overlay.find_child("Empty", true, false) as Label
	check(label.visible and label.get_theme_font(&"font") == pause.font, "the empty message is in the pause screen's face")
	check(label.get_parent() == overlay.get_blur().get_parent() and label.anchor_left == 0.0 and label.anchor_right == 1.0
			and label.anchor_top == 0.0 and label.anchor_bottom == 1.0 and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
			and label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER, "in the middle of the screen")
	check(not label.has_theme_color_override(&"font_color"), "in plain white, with no card behind it")


func test_the_card_uses_the_pause_screen_typeface() -> void:
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	var pause := world.get_node(^"PauseScreen") as PauseScreen
	var label := overlay.get_card_label()
	check(label.has_theme_font_override(&"font") and label.get_theme_font(&"font") == pause.font, "the data card is in the pause screen's face")


func test_the_card_is_frosted_glass_hugging_its_text() -> void:
	# Plan 2026-12-08-jiggle-colour-card.
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(2)
	var card := overlay.get_card()
	check_equal(overlay.get_card_label().get_theme_color(&"font_color"), Color.BLACK, "its text is black")
	var frost := card.material as ShaderMaterial
	check(frost != null and frost.shader == overlay.card_shader, "it blurs what's behind it")
	var amount: float = frost.get_shader_parameter(&"frost") if frost else 1.0
	check(amount > 0.0 and amount < 0.5, "washed only lightly toward white")
	var style := card.get_theme_stylebox(&"panel") as StyleBoxFlat
	check(style != null and style.corner_radius_top_left > 0 and style.corner_radius_bottom_right > 0, "its corners are rounded")
	check_near(card.size.y, card.get_combined_minimum_size().y, 1.0, "its height hugs its text")


func test_the_selected_cloud_grows() -> void:
	for i in 3:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	await wait_frames(30)
	var selected := overlay.get_model(CloudLog.records[0])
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
	check(overlay.get_halo_slot() == overlay.get_slot_for(0), "the selected cloud glows")
	var glowing := 0
	for i in 3:
		if overlay.get_slot_for(i).material != null:
			glowing += 1
	check_equal(glowing, 1, "and no other")
	overlay.select(2)
	await wait_frames(1)
	check(overlay.get_halo_slot() == overlay.get_slot_for(2), "the glow follows the selection")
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


func test_inspecting_brings_the_cloud_to_the_middle_and_back() -> void:
	# Plan 2026-12-08-cloud-inspect.
	for i in 3:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	overlay.select(1)
	await wait_frames(2)
	var model := overlay.get_model(CloudLog.records[1])
	var slot := overlay.get_slot_for(1)
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(1)
	check(overlay.is_inspecting(), "X inspects the selected cloud")
	check(model.get_parent() and overlay.get_inspect_view().is_ancestor_of(model), "it leaves its slot for the inspect view")
	check(overlay.get_halo_slot() == null, "the halo goes while it's inspected")
	await wait_frames(_frames(overlay.inspect_time) + 2)
	var view := overlay.get_inspect_view()
	var screen := overlay.get_viewport().get_visible_rect().size
	check_near(overlay.get_inspect_amount(), 1.0, 0.001, "it drifts all the way")
	check(view.get_global_rect().size.y > slot.size.y * 1.5, "and grows well beyond its slot")
	check(view.get_global_rect().get_center().distance_to(overlay.get_inspect_center()) < 2.0, "into the middle of the space beside the card")
	check_near(overlay.get_inspect_center().x, screen.x * (1.0 - overlay.card_width) * 0.5, 0.5, "halfway between the left edge and the card")
	check(overlay.get_inspect_blur().visible, "the grid blurs behind it")
	var dim := overlay.get_dim_alpha()
	check(dim > 0.0 and dim < overlay.dim_strength * 0.95, "the screen has started to darken, gradually")
	await wait_frames(_frames(overlay.dim_time))
	check_near(overlay.get_dim_alpha(), overlay.dim_strength, 0.01, "and is fully dimmed after the dim time")
	overlay.move_selection(1)
	check_equal(overlay.get_selected(), 1, "the selection can't move while inspecting")
	var yaw := overlay.get_inspect_yaw()
	await wait_frames(10)
	check(is_equal_approx(overlay.get_inspect_yaw(), yaw), "it doesn't turn by itself")

	await tap(ProgressOverlay.BACK_ACTION)
	await wait_frames(1)
	check(not overlay.is_inspecting(), "A sends it back")
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(slot.is_ancestor_of(model), "it is back in its slot")
	check(not overlay.get_inspect_view().visible and not overlay.get_inspect_blur().visible, "the view and the blur are gone")
	check_equal(overlay.get_selected(), 1, "still selected")
	check(overlay.get_halo_slot() == slot, "the halo is back")
	check(overlay.get_dim_alpha() > 0.0, "the darkening is still fading out, slowly")
	await wait_frames(_frames(overlay.dim_time))
	check_equal(overlay.get_dim_alpha(), 0.0, "and then gone")
	var turned := model.rotation.y
	await wait_frames(5)
	check(not is_equal_approx(model.rotation.y, turned), "it turns on its own again")


func test_the_stick_turns_and_tilts_and_y_b_zoom() -> void:
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(1)
	overlay.inspect()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	var yaw := overlay.get_inspect_yaw()
	hold(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(20)
	release(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(20)
	var right := overlay.get_inspect_yaw()
	check(right > yaw, "holding right turns it one way")
	hold(ProgressOverlay.LEFT_ACTION)
	await wait_frames(40)
	release(ProgressOverlay.LEFT_ACTION)
	await wait_frames(20)
	check(overlay.get_inspect_yaw() < right, "holding left the other")
	hold(ProgressOverlay.DOWN_ACTION)
	await wait_frames(20)
	release(ProgressOverlay.DOWN_ACTION)
	await wait_frames(20)
	check(overlay.get_inspect_tilt() > 0.0, "down tilts it")
	hold(ProgressOverlay.UP_ACTION)
	await wait_frames(300)
	release(ProgressOverlay.UP_ACTION)
	await wait_frames(20)
	check(overlay.get_inspect_tilt() < -TAU, "up tilts it the other way, on past a full turn without stopping")
	hold(ProgressOverlay.ZOOM_IN_ACTION)
	await wait_frames(20)
	release(ProgressOverlay.ZOOM_IN_ACTION)
	check(overlay.get_inspect_zoom() > 1.0, "Y zooms in")
	hold(ProgressOverlay.ZOOM_OUT_ACTION)
	await wait_frames(300)
	release(ProgressOverlay.ZOOM_OUT_ACTION)
	check_near(overlay.get_inspect_zoom(), overlay.zoom_min, 0.001, "B zooms out, down to the limit")


func test_the_triggers_slide_the_view_and_it_orbits_what_it_looks_at() -> void:
	# Plan 2026-12-09-inspect-strafe: as in flight, strafing right moves the view right.
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(1)
	var model := overlay.get_model(CloudLog.records[0])
	overlay.inspect()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check_near(model.position, Vector3.ZERO, 0.0001, "set-up: inspected, the cloud's middle is in the middle of the view")
	hold(ProgressOverlay.STRAFE_RIGHT_ACTION)
	await wait_frames(15)
	release(ProgressOverlay.STRAFE_RIGHT_ACTION)
	await wait_frames(15)
	check(model.position.x < -0.001, "strafing right slides the cloud left on screen")
	hold(ProgressOverlay.STRAFE_LEFT_ACTION)
	await wait_frames(30)
	release(ProgressOverlay.STRAFE_LEFT_ACTION)
	await wait_frames(15)
	check(model.position.x > 0.001, "strafing left slides it right")
	hold(ProgressOverlay.STRAFE_LEFT_ACTION)
	await wait_frames(600)
	var far := overlay.get_inspect_focus()
	await wait_frames(30)
	release(ProgressOverlay.STRAFE_LEFT_ACTION)
	check_near(overlay.get_inspect_focus(), far, 0.0001, "held long, it stops at the cloud's edge")
	hold(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(30)
	release(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(20)
	check_near(model.transform * overlay.get_inspect_focus(), Vector3.ZERO, 0.0001,
			"turning keeps the point it looks at in the middle of the view")
	overlay.stop_inspecting()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check_near(model.position, Vector3.ZERO, 0.0001, "back in its slot, it's centred again")


func test_the_rest_size_does_not_depend_on_the_zoom_limit() -> void:
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(1)
	overlay.zoom_max = 1.5
	overlay.inspect()
	await wait_frames(2)
	var rest := overlay.get_inspect_rest_size()
	overlay.stop_inspecting()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	overlay.zoom_max = 6.0
	overlay.inspect()
	await wait_frames(2)
	check_near(overlay.get_inspect_rest_size(), rest, rest * 0.001, "a deeper zoom limit doesn't shrink the cloud at rest")
	hold(ProgressOverlay.ZOOM_IN_ACTION)
	await wait_frames(600)
	release(ProgressOverlay.ZOOM_IN_ACTION)
	check_near(overlay.get_inspect_zoom(), 6.0, 0.001, "and Y zooms all the way to it, past the snug fit")


func test_select_while_inspecting_closes_everything() -> void:
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(1)
	overlay.inspect()
	await wait_frames(5)
	await tap(ProgressOverlay.OPEN_ACTION)
	await wait_frames(2)
	check(not overlay.is_open() and not get_tree().paused, "Select closes the whole menu")
	await overlay.open()
	await wait_frames(1)
	check(not overlay.is_inspecting() and not overlay.get_inspect_view().visible, "reopened, it shows the grid")
	check_equal(overlay.get_dim_alpha(), 0.0, "undimmed")
	check(overlay.get_slot_for(0).is_ancestor_of(overlay.get_model(CloudLog.records[0])), "with the cloud in its slot")
	check_equal(overlay.get_model_colour(overlay.get_model(CloudLog.records[0])), 0.0, "white again")


func test_an_inspected_cloud_fades_into_its_own_colours_and_back() -> void:
	# Plan 2026-12-08-jiggle-colour-card.
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(1)
	var model := overlay.get_model(CloudLog.records[0])
	check_equal(overlay.get_model_colour(model), 0.0, "in its slot it's a white cloud")
	var mesh := model.get_node(^"Pivot").get_child(0) as MeshInstance3D
	check_equal(mesh.get_instance_shader_parameter(&"base_tint"), Color(0.9, 0.2, 0.1), "its objects know their own colours")
	overlay.inspect()
	await wait_frames(_frames(overlay.inspect_time * 0.5))
	var halfway := overlay.get_model_colour(model)
	check(halfway > 0.0 and halfway < 1.0, "the colour fades in as it drifts (%.2f)" % halfway)
	await wait_frames(_frames(overlay.inspect_time * 0.5) + 2)
	check_near(overlay.get_model_colour(model), 1.0, 0.001, "fully in colour in the middle")
	var extras := model.find_children("Cloud*", "", true, false)
	var shown := 0
	for extra: Node3D in extras:
		if extra.visible:
			shown += 1
	check(not extras.is_empty() and shown == 0, "its puffs and ridges are hidden")
	overlay.stop_inspecting()
	await wait_frames(_frames(overlay.inspect_time * 0.5))
	var back := overlay.get_model_colour(model)
	check(back > 0.0 and back < 1.0, "it fades back to white on the way home (%.2f)" % back)
	await wait_frames(_frames(overlay.inspect_time * 0.5) + 2)
	check_equal(overlay.get_model_colour(model), 0.0, "white again in its slot")
	for extra: Node3D in extras:
		check(extra.visible, "with its puffs and ridges")


func test_with_no_clouds_inspect_does_nothing() -> void:
	await overlay.open()
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(1)
	check(not overlay.is_inspecting(), "nothing to inspect")


func _frames(seconds: float) -> int:
	return ceili(seconds * 60.0)


func _fake_record(number: int) -> CloudRecord:
	var record := CloudRecord.new()
	record.number = number
	record.object_count = 1
	record.inventory = {"Box": 1}
	record.size = Vector3.ONE
	var box := BoxMesh.new()
	var own := StandardMaterial3D.new()
	own.albedo_color = Color(0.9, 0.2, 0.1)
	record.meshes.append({"mesh": box, "transform": Transform3D.IDENTITY, "material": own})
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
