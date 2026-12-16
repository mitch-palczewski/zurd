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
	Toolbox.clear()
	world = await load_world(false)
	manager = get_mass_manager(world)
	overlay = world.get_node(^"ProgressOverlay") as ProgressOverlay
	fused = watch(EventBus.object_fused)


func after_each() -> void:
	if overlay and is_instance_valid(overlay):
		overlay.close()
	get_tree().paused = false
	CloudLog.clear()
	Toolbox.clear()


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
	overlay.enter_grid()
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
	overlay.enter_grid()
	var blur := overlay.get_blur()
	var pause := world.get_node(^"PauseScreen") as PauseScreen
	check(blur != null and blur.visible, "a blur covers the game")
	var shader := (blur.material as ShaderMaterial).shader
	check(shader == pause.blur_shader, "with the pause screen's own blur")
	check(not ResourceLoader.exists("res://assets/shaders/desaturate.gdshader"), "and nothing desaturates any more")


func test_the_grid_runs_left_to_right_and_the_selection_faces_front() -> void:
	for i in 7:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	check_equal(overlay.get_selected(), -1, "nothing is selected while the tab bar has the focus")
	overlay.enter_grid()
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
	await wait_frames(_frames(overlay.face_time * 3.0))
	check(overlay.is_facing_front(selected), "the selected cloud eases round to face the front")
	var other_turn := other.rotation.y
	await wait_frames(5)
	check(overlay.is_facing_front(selected), "and holds still there")
	check(not is_equal_approx(other.rotation.y, other_turn), "the others turn slowly")
	overlay.select(2)
	var held := selected.rotation.y
	await wait_frames(5)
	check(not is_equal_approx(selected.rotation.y, held), "moved off, it turns again")


func test_past_its_rows_the_grid_shifts_a_row() -> void:
	for i in 14:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	overlay.enter_grid()
	check_equal(overlay.get_first_visible(), 0, "the grid opens at its top row")
	check(overlay.get_slot_for(13) == null, "the fourth row is out of view")
	overlay.move_row(1)
	overlay.move_row(1)
	check_equal(overlay.get_first_visible(), 0, "moving within the rows on screen doesn't shift them")
	overlay.move_row(1)
	check_equal(overlay.get_selected(), 12, "set-up: the selection reached the fourth row")
	check_equal(overlay.get_first_visible(), 4, "the grid shifts up one row to show it")
	check(overlay.get_slot_for(13) != null, "the last cloud is in view")


func test_it_always_opens_on_the_tab_bar_with_nothing_selected() -> void:
	# Plan 2026-12-15-powerup-bricks (it opened at the top-left cloud until then).
	for i in 14:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	check(overlay.is_on_tabs() and overlay.get_tab() == ProgressOverlay.Tab.CLOUDS, "it opens on the tab bar, on Cloud Inspection")
	check_equal(overlay.get_selected(), -1, "with nothing selected")
	check(overlay.get_halo_slot() == null and not overlay.get_card().visible, "nothing glows and the card is hidden")
	await tap(ProgressOverlay.DOWN_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 0, "down enters the grid at the top-left cloud")
	check(not overlay.is_on_tabs() and overlay.get_card().visible, "the card shows it")
	overlay.select(13)
	overlay.close()
	CloudLog.records.append(_fake_record(15))
	await overlay.open()
	check(overlay.is_on_tabs() and overlay.get_selected() == -1, "reopened, after moving away and another cloud, it is on the tab bar again")
	check_equal(overlay.get_first_visible(), 0, "with the grid back at its top row")


func test_up_from_the_top_row_or_a_goes_back_to_the_tab_bar() -> void:
	for i in 6:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(1)
	check(not overlay.is_on_tabs() and overlay.get_selected() == 0 and not overlay.is_inspecting(),
			"X on the tab bar enters the grid too, without inspecting")
	overlay.select(5)
	await tap(ProgressOverlay.UP_ACTION)
	await wait_frames(1)
	check_equal(overlay.get_selected(), 1, "up from the second row moves a row")
	await tap(ProgressOverlay.UP_ACTION)
	await wait_frames(1)
	check(overlay.is_on_tabs() and overlay.get_selected() == -1, "up from the top row goes back to the tab bar")
	await tap(ProgressOverlay.DOWN_ACTION)
	await wait_frames(1)
	await tap(ProgressOverlay.BACK_ACTION)
	await wait_frames(1)
	check(overlay.is_on_tabs() and overlay.get_selected() == -1, "A goes back to the tab bar too")
	await tap(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(1)
	check(overlay.get_tab() == ProgressOverlay.Tab.TOOLS, "on the tab bar, right switches to the Tool Box")
	await tap(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(1)
	check(overlay.get_tab() == ProgressOverlay.Tab.TOOLS, "and stops at the last tab")
	await tap(ProgressOverlay.LEFT_ACTION)
	await wait_frames(1)
	check(overlay.get_tab() == ProgressOverlay.Tab.CLOUDS, "left goes back to Cloud Inspection")


func test_no_clouds_yet_is_in_the_pause_screen_typeface() -> void:
	await overlay.open()
	overlay.enter_grid()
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
	overlay.enter_grid()
	var pause := world.get_node(^"PauseScreen") as PauseScreen
	var label := overlay.get_card_label()
	check(label.has_theme_font_override(&"font") and label.get_theme_font(&"font") == pause.font, "the data card is in the pause screen's face")


func test_the_card_is_frosted_glass_hugging_its_text() -> void:
	# Plan 2026-12-08-jiggle-colour-card.
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	overlay.enter_grid()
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
	overlay.enter_grid()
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
	overlay.enter_grid()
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
	overlay.enter_grid()
	check(overlay.is_open() and overlay.get_selected_record() == null, "it opens with nothing selected")
	check(overlay.get_halo_slot() == null, "and nothing glows")
	overlay.move_selection(1)
	check(overlay.get_selected() == -1 and overlay.is_on_tabs(), "and moving or entering the grid does nothing")


func test_inspecting_brings_the_cloud_to_the_middle_and_back() -> void:
	# Plan 2026-12-08-cloud-inspect.
	for i in 3:
		CloudLog.records.append(_fake_record(i + 1))
	await overlay.open()
	overlay.enter_grid()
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
	check(overlay.is_facing_front(model), "home, still selected, it faces the front again")


func test_the_stick_turns_and_tilts_and_y_b_zoom() -> void:
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	overlay.enter_grid()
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
	overlay.enter_grid()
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
	overlay.enter_grid()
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
	overlay.enter_grid()
	await wait_frames(1)
	overlay.inspect()
	await wait_frames(5)
	await tap(ProgressOverlay.OPEN_ACTION)
	await wait_frames(2)
	check(not overlay.is_open() and not get_tree().paused, "Select closes the whole menu")
	await overlay.open()
	overlay.enter_grid()
	await wait_frames(1)
	check(not overlay.is_inspecting() and not overlay.get_inspect_view().visible, "reopened, it shows the grid")
	check_equal(overlay.get_dim_alpha(), 0.0, "undimmed")
	check(overlay.get_slot_for(0).is_ancestor_of(overlay.get_model(CloudLog.records[0])), "with the cloud in its slot")
	check_equal(overlay.get_model_colour(overlay.get_model(CloudLog.records[0])), 0.0, "white again")


func test_an_inspected_cloud_fades_into_its_own_colours_and_back() -> void:
	# Plan 2026-12-08-jiggle-colour-card.
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	overlay.enter_grid()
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


func test_lb_rb_switch_an_inspected_cloud_between_true_colours_and_ethereal() -> void:
	# Plan 2026-12-15-ethereal-form.
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	overlay.enter_grid()
	await wait_frames(1)
	var model := overlay.get_model(CloudLog.records[0])
	var changes := [0]
	var count_change := func(_scene: PackedScene) -> void: changes[0] += 1
	EventBus.launch_selection_changed.connect(count_change)
	await tap(ProgressOverlay.FORM_ACTIONS[1])
	await wait_frames(2)
	check(not overlay.is_ethereal(), "in the grid, LB / RB do nothing")
	overlay.inspect()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check_near(overlay.get_model_colour(model), 1.0, 0.001, "inspecting starts in its true colours")
	await tap(ProgressOverlay.FORM_ACTIONS[1])
	await wait_frames(_frames(overlay.form_time * 0.5))
	var halfway := overlay.get_model_colour(model)
	check(overlay.is_ethereal() and halfway > 0.0 and halfway < 1.0, "RB fades it toward its ethereal form (%.2f)" % halfway)
	await wait_frames(_frames(overlay.form_time * 0.5) + 2)
	check_equal(overlay.get_model_colour(model), 0.0, "ethereal: the white cloud")
	var extras := model.find_children("Cloud*", "", true, false)
	var shown := 0
	for extra: Node3D in extras:
		if extra.visible:
			shown += 1
	check(not extras.is_empty() and shown == extras.size(), "with its puffs and ridges")
	await tap(ProgressOverlay.FORM_ACTIONS[0])
	await wait_frames(_frames(overlay.form_time) + 2)
	check_near(overlay.get_model_colour(model), 1.0, 0.001, "LB brings its true colours back")
	await tap(ProgressOverlay.FORM_ACTIONS[0])
	overlay.stop_inspecting()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check_equal(overlay.get_model_colour(model), 0.0, "home, white in its slot")
	overlay.inspect()
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(not overlay.is_ethereal(), "the next inspection starts in true colours again")
	check_near(overlay.get_model_colour(model), 1.0, 0.001, "fully in colour")
	EventBus.launch_selection_changed.disconnect(count_change)
	check_equal(changes[0], 0, "the launch pedestal never changed")


func test_with_no_clouds_inspect_does_nothing() -> void:
	await overlay.open()
	overlay.enter_grid()
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(1)
	check(not overlay.is_inspecting(), "nothing to inspect")


func test_the_tool_box_shows_six_sockets_filled_in_pickup_order() -> void:
	# Plans 2026-12-15-powerup-bricks, 2026-12-15-ship-abilities-cap.
	CloudLog.records.append(_fake_record(1))
	Toolbox.add(&"quad_shot")
	Toolbox.add(&"heavy_clouds", 2)
	Toolbox.add(&"hurried_zurd")
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	await wait_frames(1)
	var items := overlay.get_items()
	var ids: Array[StringName] = []
	for key: Variant in items:
		ids.append(ProgressOverlay.tool_of(key))
	check_equal(ids, [&"quad_shot", &"heavy_clouds", &"heavy_clouds", &"hurried_zurd"] as Array[StringName], "in pickup order, a duplicate in a socket of its own")
	var sockets := overlay.get_sockets()
	check_equal(sockets.size(), Toolbox.MAX_TOKENS, "six sockets")
	var shown := sockets.filter(func(socket: BeveledPanel) -> bool: return socket.is_visible_in_tree())
	check_equal(shown.size(), 6, "all six show, filled or not")
	check(overlay.is_socket_filled(3) and not overlay.is_socket_filled(4) and not overlay.is_socket_filled(5),
			"four whole frames, two faint")
	check(sockets[1].position.y == sockets[0].position.y and sockets[3].position.y > sockets[0].position.y
			and sockets[3].position.x == sockets[0].position.x, "two rows of three")
	check(is_equal_approx(sockets[1].position.x - sockets[0].position.x, sockets[2].position.x - sockets[1].position.x),
			"evenly spaced")
	var screen_mid := overlay.get_viewport().get_visible_rect().size.x * 0.5
	var row_mid := (sockets[0].get_global_rect().position.x + sockets[2].get_global_rect().end.x) * 0.5
	check(absf(row_mid - screen_mid) < 1.0, "centred across the whole screen, with no card beside them")
	check(overlay.get_slot_for(3) != null and overlay.get_slot_for(4) == null, "a token in each filled socket only")
	check(not (overlay.find_child("Empty", true, false) as Label).visible, "no words over the sockets")
	check(not overlay.get_card().visible, "the card is hidden while the tab bar has the focus")
	overlay.enter_grid()
	overlay.move_selection(1)
	await wait_frames(2)
	check_equal(overlay.get_selected_tool(), &"heavy_clouds", "the stick steps through them")
	var name_label := overlay.get_tool_name()
	check(not overlay.get_card().visible, "Zurd Augments has no card")
	check(name_label.visible and name_label.text == "Heavy Clouds", "the hovered token's name shows below the sockets, no count")
	check(name_label.get_global_rect().position.y > overlay.get_sockets()[3].get_global_rect().position.y, "below the second row")
	overlay.move_row(1)
	await wait_frames(1)
	check_equal(overlay.get_selected_tool(), &"hurried_zurd", "down a row")
	overlay.move_selection(1)
	check_equal(overlay.get_selected_tool(), &"hurried_zurd", "an empty socket can't be selected")
	overlay.select(1)
	var token := overlay.get_item_model(items[1])
	var twin := overlay.get_item_model(items[2])
	check(token != twin, "each C has its own model")
	await wait_frames(_frames(overlay.face_time * 3.0))
	check(overlay.is_facing_front(token), "the hovered token faces the front, still")
	var turn := twin.rotation.y
	await wait_frames(5)
	check(not is_equal_approx(twin.rotation.y, turn), "the others turn slowly")
	check(overlay.get_halo_slot() == overlay.get_slot_for(1), "it glows like a selected cloud")
	overlay.set_tab(ProgressOverlay.Tab.CLOUDS)
	await wait_frames(1)
	check_equal(overlay.get_items().size(), 1, "back on Cloud Inspection, the clouds show again")
	check(not sockets[0].is_visible_in_tree(), "without the sockets")


func test_inspecting_a_token_asks_by_itself_and_yes_uses_it_back_in_the_game() -> void:
	# Plans 2026-12-15-ship-abilities-cap, 2026-12-15-zurd-augments.
	Toolbox.add(&"hurried_zurd")
	Toolbox.add(&"fly_paper")
	Toolbox.add(&"heavy_clouds")
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	overlay.enter_grid()
	overlay.select(1)
	await wait_frames(2)
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(2)
	check(overlay.is_inspecting() and not overlay.is_asking_use(), "X inspects B; nothing asked while it drifts")
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(overlay.is_asking_use() and overlay.get_use_prompt().visible, "once settled, it asks by itself")
	check(overlay.is_use_yes_picked(), "starting on Yes")
	var question := overlay.get_use_prompt().find_children("*", "Label", true, false)
	check(question.any(func(label: Label) -> bool: return label.text == "Use Augment?"), "Use Augment?")
	var yaw := overlay.get_inspect_yaw()
	await wait_frames(10)
	check(not is_equal_approx(overlay.get_inspect_yaw(), yaw), "the token turns by itself")
	await tap(ProgressOverlay.RIGHT_ACTION)
	check(not overlay.is_use_yes_picked(), "the stick picks No")
	await tap(ProgressOverlay.LEFT_ACTION)
	check(overlay.is_use_yes_picked(), "and Yes")
	await tap(ProgressOverlay.RIGHT_ACTION)
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(not overlay.is_inspecting() and not overlay.is_asking_use(), "No sends it back to its socket")
	check_equal(Toolbox.get_total(), 3, "nothing used")
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	await tap(ProgressOverlay.BACK_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(not overlay.is_inspecting() and Toolbox.get_total() == 3, "so does A")
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	var ship := get_ship(world)
	var stamina := ship.get_node(^"LaunchStamina") as LaunchStamina
	var objects := world.find_child("Objects", true, false)
	var object_count := objects.get_child_count()
	var fov := ship.get_viewport().get_camera_3d().fov
	await tap(ProgressOverlay.INSPECT_ACTION)
	check_equal(Toolbox.get_tokens(), [&"hurried_zurd", &"heavy_clouds"] as Array[StringName], "X straight away answers Yes: B is used, and C moves up a socket")
	check(not overlay.is_open(), "the overlay closes at once (plan 2026-12-16-punchier-augment-use)")
	await wait_frames(2)
	check(not get_tree().paused, "the game runs again")
	check_equal(ZurdAugments.get_active(), &"fly_paper", "and the augment starts")
	check(objects.get_child_count() == object_count and is_zero_approx(stamina.value), "the press that answered doesn't launch")
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	await wait_frames(10)
	check(ship.get_viewport().get_camera_3d().fov > fov + 2.0, "the view punches out")
	await wait_frames(20)
	check(fx.get_payoff_saturation() > fx.payoff_saturation + 0.5 and is_zero_approx(fx.get_hue_shift()),
			"for a second the world holds super-saturated, beyond a cloud's pulse, its colours unturned")
	var low := INF
	var turned := false
	var high_after_low := false
	for i in _frames(fx.burst_hold_time + fx.burst_pulse_time) - 30:
		await wait_frames(1)
		var now := fx.get_payoff_saturation()
		if fx.get_hue_shift() > 0.1 and fx.get_hue_shift() < 0.9:
			turned = true
		if now < 1.2:
			low = minf(low, now)
		elif low < INF and now > 2.0:
			high_after_low = true
	check(low < INF and high_after_low, "then it pulses, as for a new cloud")
	check(turned, "while its colours cycle round the hue wheel")
	await wait_frames(20)
	check(is_equal_approx(fx.get_payoff_saturation(), 1.0) and is_zero_approx(fx.get_hue_shift()) and not fx.is_payoff_playing(),
			"after three seconds the world looks normal again")
	ZurdAugments.get_runner().end()


func test_while_an_augment_runs_the_tokens_are_grey_and_cant_be_inspected() -> void:
	# Plan 2026-12-15-first-zurd-augments.
	Toolbox.add(&"hurried_zurd")
	Toolbox.add(&"fly_paper")
	var runner := ZurdAugments.get_runner()
	runner.queue(&"deflation")
	runner.start()
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	overlay.enter_grid()
	await wait_frames(2)
	check(overlay.is_augment_busy(), "an augment runs")
	check(overlay.get_slot_for(0).material != null and overlay.get_slot_for(0).material.shader == overlay.busy_token_shader,
			"the tokens are drawn grey")
	overlay.move_selection(1)
	await wait_frames(1)
	check_equal(overlay.get_selected_tool(), &"fly_paper", "the selection still moves over them")
	check(overlay.get_tool_name().visible and overlay.get_tool_name().text == "Fly Paper", "and their names show")
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(2)
	check(not overlay.is_inspecting(), "X doesn't inspect one")
	runner.end()
	await wait_frames(2)
	check(overlay.get_slot_for(0).material == null or overlay.get_slot_for(0).material.shader != overlay.busy_token_shader,
			"once it ends they're in colour again")
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(overlay.is_inspecting(), "and can be inspected")
	overlay.answer_use(true)
	await wait_frames(2)
	check_equal(Toolbox.get_total(), 1, "one used")
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	overlay.enter_grid()
	await wait_frames(2)
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(2)
	check(not overlay.is_inspecting(), "and no other while its augment runs")
	overlay.close()
	runner.end()


func test_using_the_last_token_closes_the_overlay_and_it_reopens_on_the_tab_bar() -> void:
	Toolbox.add(&"hurried_zurd")
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	overlay.enter_grid()
	await wait_frames(2)
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	overlay.answer_use(true)
	await wait_frames(2)
	check_equal(Toolbox.get_total(), 0, "the last one used")
	check(not overlay.is_open(), "the overlay closes")
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	await wait_frames(1)
	check(overlay.is_on_tabs() and not overlay.is_socket_filled(0), "and reopens on the tab bar, every socket empty")
	overlay.close()
	ZurdAugments.get_runner().end()


func test_with_no_ship_abilities_the_tool_box_shows_six_empty_sockets() -> void:
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	var label := overlay.find_child("Empty", true, false) as Label
	check(not label.visible, "no words: the sockets show it's empty")
	check(overlay.get_sockets().all(func(socket: BeveledPanel) -> bool: return socket.is_visible_in_tree()) and not overlay.is_socket_filled(0),
			"six faint frames")
	overlay.enter_grid()
	check(overlay.is_on_tabs(), "and there's no grid to enter")


func test_inspecting_a_ship_ability_shows_its_description_beside_it() -> void:
	Toolbox.add(&"fly_paper", 2)
	await overlay.open()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	overlay.enter_grid()
	await wait_frames(2)
	var model := overlay.get_item_model(overlay.get_items()[0])
	await tap(ProgressOverlay.INSPECT_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(overlay.is_inspecting() and overlay.get_inspect_view().is_ancestor_of(model), "X inspects it")
	var screen := overlay.get_viewport().get_visible_rect().size
	var view := overlay.get_inspect_view()
	check(view.get_global_rect().get_center().distance_to(overlay.get_inspect_center()) < 2.0
			and overlay.get_inspect_center().x < screen.x * 0.5, "it settles left of the middle")
	check(view.get_global_rect().size.y > overlay.get_slot_for(0).size.y * 1.5, "larger than in its slot")
	var text := overlay.get_tool_text()
	check(text.visible and text.text == Toolbox.get_description(&"fly_paper"), "its description shows")
	check(text.get_global_rect().position.x > overlay.get_inspect_center().x, "to its right")
	check(not overlay.get_card().visible, "in place of the card")
	hold(ProgressOverlay.ZOOM_IN_ACTION)
	await wait_frames(20)
	release(ProgressOverlay.ZOOM_IN_ACTION)
	check_equal(overlay.get_inspect_zoom(), 1.0, "Y doesn't zoom a ship ability")
	var yaw := overlay.get_inspect_yaw()
	hold(ProgressOverlay.RIGHT_ACTION)
	await wait_frames(20)
	release(ProgressOverlay.RIGHT_ACTION)
	check(not is_equal_approx(overlay.get_inspect_yaw(), yaw), "it turns (by itself; the stick picks the answer)")
	await tap(ProgressOverlay.BACK_ACTION)
	await wait_frames(_frames(overlay.inspect_time) + 2)
	check(overlay.get_slot_for(0).is_ancestor_of(model), "A puts it back")
	check(not text.visible and overlay.get_tool_name().visible and not overlay.get_card().visible,
			"the description goes and its name is back below the sockets")
	check(not overlay.is_on_tabs(), "still in the grid")


func test_the_shown_tab_stands_out_and_grows_while_the_tab_bar_has_the_focus() -> void:
	CloudLog.records.append(_fake_record(1))
	await overlay.open()
	await wait_frames(60)
	var clouds := overlay.get_tab_font_size(ProgressOverlay.Tab.CLOUDS)
	var tools := overlay.get_tab_font_size(ProgressOverlay.Tab.TOOLS)
	check(clouds > tools * 1.5, "on the tab bar, the highlighted tab is much bigger than the other (%.1f, %.1f)" % [clouds, tools])
	var labels := overlay.get_tab_labels()
	check(labels[0].text.begins_with(">") and not labels[1].text.begins_with(">"), "and marked >")
	check(labels[1].modulate.a < 0.5, "the other is dim")
	overlay.enter_grid()
	await wait_frames(60)
	var in_grid := overlay.get_tab_font_size(ProgressOverlay.Tab.CLOUDS)
	check(in_grid < clouds and in_grid > tools, "in the grid, the shown tab shrinks back a little but stays bigger (%.1f)" % in_grid)
	check(not labels[0].text.begins_with(">"), "without the mark")
	overlay.leave_grid()
	overlay.set_tab(ProgressOverlay.Tab.TOOLS)
	await wait_frames(60)
	check(overlay.get_tab_font_size(ProgressOverlay.Tab.TOOLS) > overlay.get_tab_font_size(ProgressOverlay.Tab.CLOUDS) * 1.5,
			"switching tabs, the Tool Box grows and Cloud Inspection shrinks")


func test_the_tabs_sit_on_a_darker_beveled_header() -> void:
	await overlay.open()
	await wait_frames(2)
	var header := overlay.get_tab_header()
	var bar := overlay.get_tab_bar()
	check(header != null and header.is_visible_in_tree(), "the header shows")
	check(header.get_index() < bar.get_index() and header.get_parent() == bar.get_parent(), "behind the tab bar")
	check(header.fill_color.v < 0.2 and header.fill_color.a > 0.3, "dark, and partly see-through")
	var tab_rect := bar.get_rect()
	var head_rect := header.get_rect()
	# The headless window is tiny, so the names overflow it; check the tabs start inside the header.
	check(head_rect.position.x <= tab_rect.position.x and head_rect.position.y <= tab_rect.position.y,
			"framing the tabs")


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
