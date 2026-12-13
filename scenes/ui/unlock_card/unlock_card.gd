class_name UnlockCard
extends CanvasLayer

## The unlock card (plan 2026-12-12-object-unlocks; a placeholder look): when a cloud unlocks new
## launchable objects ([signal EventBus.objects_unlocked]), it waits for the cloud's payoff (the colour
## pulses) to play out in full, then freezes the game, and a frosted card in the middle of the screen
## shows each new object turning, its name below. X ([constant CLOSE_ACTION]) closes it,
## once it has been open [member min_open_time], and the world carries on. It waits while the pause
## screen or the progress overlay is open, and neither opens while it is.

const CLOSE_ACTION := &"launch_station_fire"
const CARD_FONT := preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")

## Seconds after the cloud's payoff (SculptureFx's colour pulses) has finished before the card opens
## and the game freezes.
@export var open_delay: float = 0.5
## Seconds the card ignores X after it opens, so a launch press held through the cloud doesn't close it.
@export var min_open_time: float = 0.5
## One object's view, as a share of the screen's height (it's square).
@export_range(0.05, 0.6) var view_height: float = 0.4
## Degrees per second the objects turn.
@export var turn_speed_degrees: float = 50.0
@export var text_color: Color = Color.BLACK
## How far toward white the view behind the card goes, as on the progress overlay's card.
@export_range(0.0, 1.0) var card_frost: float = 0.15
@export var card_shader: Shader = preload("res://assets/shaders/frosted_card.gdshader")

var _open: bool = false
## Scenes waiting to be shown, and seconds left before they are.
var _pending: Array[PackedScene] = []
var _delay_left: float = 0.0
var _open_time: float = 0.0
var _hidden_layers: Array[CanvasLayer] = []
## The turning holders, one per object shown.
var _holders: Array[Node3D] = []

var _root: Control
var _card: PanelContainer
var _title: Label
var _row: HBoxContainer
var _hint: Label
var _style: StyleBoxFlat
## The world's cloud effects, whose payoff the card waits for. Found on first use; null in a bare scene.
var _fx: SculptureFx


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 102
	visible = false
	_build()
	EventBus.objects_unlocked.connect(_on_objects_unlocked)


func _exit_tree() -> void:
	if _open:
		get_tree().paused = false


func _process(delta: float) -> void:
	if _open:
		_open_time += delta
		for holder in _holders:
			holder.rotation.y = wrapf(holder.rotation.y + deg_to_rad(turn_speed_degrees) * delta, -PI, PI)
		if _open_time >= min_open_time and Input.is_action_just_pressed(CLOSE_ACTION):
			close()
		return
	# Waits out the delay in game time: while something else pauses the game, the card waits for it. The
	# delay starts over while the cloud's payoff plays, so the card opens once it has played out.
	if _pending.is_empty() or get_tree().paused:
		return
	if _get_fx() and _fx.is_payoff_playing():
		_delay_left = open_delay
		return
	_delay_left -= delta
	if _delay_left <= 0.0:
		open(_pending.duplicate())
		_pending.clear()


func is_open() -> bool:
	return _open


## The scenes waiting to be shown (tests).
func get_pending() -> Array[PackedScene]:
	return _pending


## The objects' turning holders, one per object shown (tests).
func get_holders() -> Array[Node3D]:
	return _holders


## Freezes the game and shows [param scenes] on the card at once.
func open(scenes: Array[PackedScene]) -> void:
	if _open or scenes.is_empty():
		return
	_open = true
	_open_time = 0.0
	get_tree().paused = true
	_hide_huds()
	_fill(scenes)
	visible = true


## Hides the card and lets the game carry on. The game unpauses at the end of the frame, so the X that
## closed it doesn't also launch.
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	for child in _row.get_children():
		child.queue_free()
	_holders.clear()
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.visible = true
	_hidden_layers.clear()
	get_tree().set_deferred(&"paused", false)


func _on_objects_unlocked(scenes: Array) -> void:
	for scene: Variant in scenes:
		if scene is PackedScene:
			_pending.append(scene)
	_delay_left = open_delay


func _fill(scenes: Array[PackedScene]) -> void:
	var height := get_viewport().get_visible_rect().size.y
	var view := int(height * view_height)
	_title.text = "NEW OBJECT" if scenes.size() == 1 else "NEW OBJECTS"
	_title.add_theme_font_size_override(&"font_size", maxi(int(height * 0.075), 8))
	_hint.add_theme_font_size_override(&"font_size", maxi(int(height * 0.04), 8))
	_style.set_content_margin_all(height * 0.045)
	_style.set_corner_radius_all(int(height * 0.03))
	_row.add_theme_constant_override(&"separation", int(height * 0.04))
	for scene in scenes:
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		var container := _make_view(scene, view)
		column.add_child(container)
		var label := _make_label(get_object_name(scene), maxi(int(height * 0.045), 8))
		column.add_child(label)
		_row.add_child(column)
	# Re-centre once the containers have their sizes.
	_card.reset_size()
	_center_card.call_deferred()


## The name shown under an object: its file name without "_rigid", such as "Gargoyle_01".
static func get_object_name(scene: PackedScene) -> String:
	return scene.resource_path.get_file().get_basename().trim_suffix("_rigid")


func _center_card() -> void:
	_card.reset_size()
	_card.position = (get_viewport().get_visible_rect().size - _card.size) * 0.5


## A square transparent 3D view of [param scene] turning, lit like the progress overlay's clouds.
func _make_view(scene: PackedScene, size: int) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(size, size)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.size = Vector2i(size, size)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	environment.ambient_light_energy = 0.6
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var light := DirectionalLight3D.new()
	light.light_energy = 1.1
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-40.0, -35.0, 0.0)

	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.current = true
	viewport.add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 0.5, 2.6), Vector3.ZERO)

	var holder := Node3D.new()
	holder.name = "Holder"
	viewport.add_child(holder)
	var copy := MeshCopy.build(scene)
	var bounds := MeshCopy.get_bounds(copy)
	var longest := bounds.get_longest_axis_size()
	if longest > 0.0:
		# Fits a 1-unit box, centred on the turning axis.
		copy.scale = Vector3.ONE / longest
		copy.position = -bounds.get_center() / longest
	holder.add_child(copy)
	_holders.append(holder)
	return container


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", CARD_FONT)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", text_color)
	return label


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Frosted glass, as on the progress overlay's card: the style box draws the shape and the shader
	# fills it with the blurred, whitened view behind.
	_card = PanelContainer.new()
	_card.name = "Card"
	var style := StyleBoxFlat.new()
	_style = style
	style.bg_color = Color.WHITE
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.5
	style.corner_detail = 12
	style.set_corner_radius_all(18)
	style.set_content_margin_all(28.0)
	_card.add_theme_stylebox_override(&"panel", style)
	var frost := ShaderMaterial.new()
	frost.shader = card_shader
	frost.set_shader_parameter(&"frost", card_frost)
	_card.material = frost
	_root.add_child(_card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 18)
	_card.add_child(column)
	_title = _make_label("NEW OBJECT", 32)
	column.add_child(_title)
	_row = HBoxContainer.new()
	_row.name = "Objects"
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override(&"separation", 24)
	column.add_child(_row)
	_hint = _make_label("PRESS X", 18)
	column.add_child(_hint)


## Hides every other visible CanvasLayer in the world (the ship HUD, the testing HUD).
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


func _get_fx() -> SculptureFx:
	if _fx == null or not is_instance_valid(_fx):
		var world := get_parent()
		_fx = world.find_child("SculptureFx", true, false) as SculptureFx if world else null
	return _fx
