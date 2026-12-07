class_name ProgressOverlay
extends CanvasLayer

## The progress overlay (plan 2026-12-06-progress-screen): Select (or Tab), action `progress_screen`,
## pauses the game and shows every cloud made since the game started ([code]CloudLog[/code]) as
## puffy white models in one row, laid out symmetrically, [member visible_count] at a time. Left and
## right (the turn actions: the stick, the d-pad, A / D) move the selection, which stops at the ends;
## only the selected cloud turns. A data card on the right shows its size and the objects that made
## it. The game behind is frozen as a still and desaturated; the world's HUDs are hidden. Proof of
## concept: no UI design yet.

const OPEN_ACTION := &"progress_screen"
const LEFT_ACTION := &"ship_turn_left"
const RIGHT_ACTION := &"ship_turn_right"
const PuffsScript := preload("res://scenes/sculpture/cloud_puffs.gd")
const Edges := preload("res://scripts/utils/edge_lines.gd")
const DEFAULT_CLOUD_MATERIAL := preload("res://assets/materials/sculpture_cloud.tres")

## Puffs, ridges and their materials come from here, as in the sky (the world's CloudSky).
@export var cloud_sky: CloudSky
## The pause screen; the progress button does nothing while it's open (plan 2026-12-07-pause-screen).
@export var pause_screen: PauseScreen
## Clouds in view at once.
@export_range(1, 9) var visible_count: int = 5
## How fast the selected cloud turns (radians per second).
@export var turn_speed: float = 0.6
## The data card's width, as a share of the screen's.
@export_range(0.1, 0.5) var card_width: float = 0.26
## Gap around the card and between it and the row, in pixels.
@export var margin: float = 32.0
@export var backdrop_shader: Shader = preload("res://assets/shaders/desaturate.gdshader")

var _open: bool = false
var _was_paused: bool = false
var _selected: int = 0
var _first_visible: int = 0
## Each cloud's model, built the first time it's shown: { CloudRecord: Node3D }.
var _models: Dictionary = {}
var _hidden_layers: Array[CanvasLayer] = []
var _disabled_3d: bool = false
var _rng := RandomNumberGenerator.new()
var _sphere: SphereMesh

var _backdrop: TextureRect
var _row_area: Control
var _row: HBoxContainer
var _empty_label: Label
var _card: PanelContainer
var _card_label: Label
var _slots: Array[SubViewportContainer] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	visible = false
	_build()


func _exit_tree() -> void:
	if _open:
		close()
	for model: Node3D in _models.values():
		if is_instance_valid(model):
			model.free()
	_models.clear()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed(OPEN_ACTION):
		if _open:
			close()
		elif not (pause_screen and pause_screen.is_open()):
			open()
		return
	if not _open:
		return
	if Input.is_action_just_pressed(LEFT_ACTION):
		move_selection(-1)
	elif Input.is_action_just_pressed(RIGHT_ACTION):
		move_selection(1)
	var model := _get_model_node(get_selected_record())
	if model:
		model.rotate_y(turn_speed * delta)


func is_open() -> bool:
	return _open


## The selected cloud's place in [code]CloudLog.records[/code].
func get_selected() -> int:
	return _selected


func get_selected_record() -> CloudRecord:
	var records := CloudLog.records
	return records[_selected] if _selected >= 0 and _selected < records.size() else null


## The first cloud in view.
func get_first_visible() -> int:
	return _first_visible


## Pauses the game, hides the world's HUDs, freezes the view as a grey still and shows the clouds,
## the last one made selected.
func open() -> void:
	if _open:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_hide_huds()
	_selected = maxi(CloudLog.records.size() - 1, 0)
	await _freeze_backdrop()
	if not _open:
		return
	visible = true
	_layout()
	_refresh()


## Hides the overlay, shows the HUDs again and lets the game carry on.
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	for slot in _slots:
		_clear_slot(slot)
	if _disabled_3d:
		get_viewport().disable_3d = false
		_disabled_3d = false
	_backdrop.texture = null
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.visible = true
	_hidden_layers.clear()
	get_tree().paused = _was_paused


## Moves the selection by [param step] clouds, stopping at the first and last.
func move_selection(step: int) -> void:
	select(_selected + step)


func select(index: int) -> void:
	var count := CloudLog.records.size()
	if count == 0:
		return
	index = clampi(index, 0, count - 1)
	if index == _selected and _open:
		return
	_selected = index
	if _open:
		_refresh()


## The model of [param record], building it the first time (tests read it too).
func get_model(record: CloudRecord) -> Node3D:
	if record == null:
		return null
	if not _models.has(record):
		_models[record] = _build_model(record)
	return _models[record]


func _get_model_node(record: CloudRecord) -> Node3D:
	return _models.get(record) if record and _models.has(record) else null


## Which slot shows which cloud: the row scrolls so the selection stays in view, and holds fewer
## slots, centred, when there are fewer clouds.
func _refresh() -> void:
	var count := CloudLog.records.size()
	var shown := mini(count, visible_count)
	if _selected < _first_visible:
		_first_visible = _selected
	elif _selected >= _first_visible + shown:
		_first_visible = _selected - shown + 1
	_first_visible = clampi(_first_visible, 0, maxi(count - shown, 0))
	_empty_label.visible = count == 0
	_card.visible = count > 0
	for i in _slots.size():
		var slot := _slots[i]
		slot.visible = i < shown
		var record: CloudRecord = CloudLog.records[_first_visible + i] if i < shown else null
		_show_in_slot(slot, record, record != null and _first_visible + i == _selected)
	_update_card()


func _show_in_slot(slot: SubViewportContainer, record: CloudRecord, selected: bool) -> void:
	var viewport := slot.get_child(0) as SubViewport
	var holder := viewport.get_node(^"Holder") as Node3D
	var model := get_model(record)
	for child in holder.get_children():
		if child != model:
			holder.remove_child(child)
	if model and model.get_parent() != holder:
		if model.get_parent():
			model.get_parent().remove_child(model)
		holder.add_child(model)
	# Only the selected cloud turns, so only its view is drawn every frame; the rest are drawn once.
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if selected else SubViewport.UPDATE_ONCE


func _clear_slot(slot: SubViewportContainer) -> void:
	var holder := slot.get_child(0).get_node(^"Holder") as Node3D
	for child in holder.get_children():
		holder.remove_child(child)


func _update_card() -> void:
	var record := get_selected_record()
	if record == null:
		_card_label.text = ""
		return
	var lines: PackedStringArray = [
		"Cloud %d of %d" % [record.number, CloudLog.records.size()],
		"",
		"Size: %.1f × %.1f × %.1f m" % [record.size.x, record.size.y, record.size.z],
		"Objects: %d" % record.object_count,
		"",
	]
	var names: Array = record.inventory.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		var count_a: int = record.inventory[a]
		var count_b: int = record.inventory[b]
		return count_a > count_b if count_a != count_b else a < b)
	for object_name: String in names:
		lines.append("%s × %d" % [object_name, record.inventory[object_name]])
	_card_label.text = "\n".join(lines)


func _hide_huds() -> void:
	_hidden_layers.clear()
	var world := get_parent()
	if world == null:
		return
	for node in world.find_children("*", "CanvasLayer", true, false):
		var hud := node as CanvasLayer
		if hud != self and hud.visible:
			hud.visible = false
			_hidden_layers.append(hud)


## A still of the game (without its HUDs) behind the overlay, desaturated. Once the still is taken the
## world isn't drawn any more until the overlay closes. Without a still (a headless run), the live
## screen is desaturated instead.
func _freeze_backdrop() -> void:
	var material := _backdrop.material as ShaderMaterial
	material.set_shader_parameter(&"use_screen", true)
	# A TextureRect draws nothing without a texture: a blank one, while it shows the screen.
	_backdrop.texture = _get_blank_texture()
	if DisplayServer.get_name() == "headless":
		return
	# One more frame, drawn without the HUDs, to take the still from.
	await RenderingServer.frame_post_draw
	if not _open:
		return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	_backdrop.texture = ImageTexture.create_from_image(image)
	material.set_shader_parameter(&"use_screen", false)
	get_viewport().disable_3d = true
	_disabled_3d = true


# ==============================================================================
# Building
# ==============================================================================

func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_backdrop = TextureRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = backdrop_shader
	_backdrop.material = material
	root.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_row_area = Control.new()
	_row_area.name = "RowArea"
	_row_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_row_area)

	_row = HBoxContainer.new()
	_row.name = "Row"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override(&"separation", 0)
	_row_area.add_child(_row)
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in visible_count:
		_slots.append(_make_slot(i))

	_empty_label = Label.new()
	_empty_label.name = "Empty"
	_empty_label.text = "No clouds yet"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_size_override(&"font_size", 28)
	_row_area.add_child(_empty_label)
	_empty_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_card = PanelContainer.new()
	_card.name = "Card"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.07, 0.92)
	style.set_content_margin_all(24.0)
	_card.add_theme_stylebox_override(&"panel", style)
	root.add_child(_card)
	_card_label = Label.new()
	_card_label.name = "Text"
	_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_card_label.add_theme_font_size_override(&"font_size", 22)
	_card.add_child(_card_label)


func _make_slot(index: int) -> SubViewportContainer:
	var slot := SubViewportContainer.new()
	slot.name = "Slot%d" % index
	slot.stretch = true
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_entered.connect(func() -> void: select(_first_visible + index))
	_row.add_child(slot)

	var viewport := SubViewport.new()
	viewport.name = "View"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	slot.add_child(viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	environment.ambient_light_energy = 0.6
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.light_energy = 1.1
	light.shadow_enabled = false
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-40.0, -35.0, 0.0)

	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 30.0
	camera.current = true
	viewport.add_child(camera)
	camera.position = Vector3(0.0, 0.35, 2.4)
	camera.look_at_from_position(camera.position, Vector3.ZERO)

	var holder := Node3D.new()
	holder.name = "Holder"
	viewport.add_child(holder)
	return slot


## Sizes the row (left of the card, centred, square slots) and the card (right, full height).
func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var card_left := screen.x * (1.0 - card_width)
	_card.position = Vector2(card_left, margin)
	_card.size = Vector2(screen.x * card_width - margin, screen.y - margin * 2.0)
	_row_area.position = Vector2(margin, margin)
	_row_area.size = Vector2(card_left - margin * 2.0, screen.y - margin * 2.0)
	var side := minf(_row_area.size.x / visible_count, _row_area.size.y * 0.6)
	for slot in _slots:
		slot.custom_minimum_size = Vector2(side, side)


## A cloud's model: its objects in the cloud look with their puffs and ridges as in the sky, centred,
## scaled so its longest side is 1 (every cloud fills its slot; the card gives the real size).
func _build_model(record: CloudRecord) -> Node3D:
	var model := Node3D.new()
	model.name = "Cloud%d" % record.number
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	model.add_child(pivot)
	var bounds := record.get_bounds()
	var longest := bounds.get_longest_axis_size()
	var fit := 1.0 / longest if longest > 0.0 else 1.0
	pivot.scale = Vector3.ONE * fit
	pivot.position = -bounds.get_center() * fit

	var base := record.cloud_material if record.cloud_material else DEFAULT_CLOUD_MATERIAL
	var material := base.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"cloud_middle_y", 0.0)
	material.set_shader_parameter(&"cloud_radius", 0.5)
	material.set_shader_parameter(&"burst", 0.0)

	for entry in record.meshes:
		var mesh: Mesh = entry["mesh"]
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		mesh_instance.transform = entry["transform"]
		mesh_instance.material_override = material
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mesh_instance)
		if cloud_sky == null:
			continue
		if cloud_sky.puff_material and cloud_sky.puffs_per_object > 0:
			var puffs := PuffsScript.new()
			puffs.name = "CloudPuffs"
			mesh_instance.add_child(puffs)
			puffs.build(_get_puff_table(mesh), cloud_sky.puffs_per_object, cloud_sky.puff_size, _get_sphere(), cloud_sky.puff_material, _rng)
		if cloud_sky.ridge_material:
			var ridges := MeshInstance3D.new()
			ridges.name = "CloudRidges"
			ridges.mesh = cloud_sky.get_ridge_mesh(mesh)
			ridges.material_override = cloud_sky.ridge_material
			ridges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ridges.extra_cull_margin = 1.0
			mesh_instance.add_child(ridges)
	return model


## A model's puff surface table, the one the sky worked out when it can (kept on the mesh), else
## worked out now and kept.
func _get_puff_table(mesh: Mesh) -> Dictionary:
	if not mesh.has_meta(CloudSky.PUFF_TABLE_META):
		mesh.set_meta(CloudSky.PUFF_TABLE_META, PuffsScript.make_surface_table(Edges.get_surfaces(mesh)))
	return mesh.get_meta(CloudSky.PUFF_TABLE_META)


func _get_blank_texture() -> ImageTexture:
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _get_sphere() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 10
		_sphere.rings = 5
	return _sphere
