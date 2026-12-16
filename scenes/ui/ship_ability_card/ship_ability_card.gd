class_name ShipAbilityCard
extends CanvasLayer

## The augment card (plan 2026-12-15-powerup-bricks; a placeholder look): when the ship collects a
## Ship Ability Brick ([signal EventBus.ship_ability_brick_collected]) a Zurd Augment is rolled at once,
## evenly from the seven ([method Toolbox.roll]), and the card freezes the game. Like an item box in a kart
## racer, the augments' icons cycle with their names (plan 2026-12-15-first-zurd-augments), at random, never
## the same twice in a row, fast at first and slowing over [member spin_time]; it lands on the rolled one,
## which goes into the [code]Toolbox[/code], shows its description, and blinks [member blink_count] times.
## Only then does X close it. It waits while
## anything else pauses the game (the pause menu, the progress overlay, the unlock card, the game over
## screen), and they don't open while it is open. Two bricks make two cards, one after the other.

## Fires each time the spinning augment changes, and once more as it lands (tests).
signal letter_shown(letter: StringName)

## How fast the shown icon turns, in radians a second.
const ICON_TURN_SPEED := 1.2

const CLOSE_ACTION := &"launch_station_fire"
const CARD_FONT := preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")

## Seconds between letters at the start of the spin and at its end; the gap grows between them, easing
## out, over [member spin_time] seconds (2 s until 2026-12-15, then made longer).
@export var spin_start_interval: float = 0.05
@export var spin_end_interval: float = 0.45
@export var spin_time: float = 4.0
## Blinks once it has landed, over [member blink_time] seconds.
@export var blink_count: int = 3
@export var blink_time: float = 1.2
@export var text_color: Color = Color.BLACK
## How far toward white the view behind the card goes, as on the unlock card.
@export_range(0.0, 1.0) var card_frost: float = 0.15
## Whether the world pulses super-saturated behind the card while it spins and blinks, as for a new
## cloud (the world's SculptureFx).
@export var pulse_world: bool = true
@export var card_shader: Shader = preload("res://assets/shaders/frosted_card.gdshader")

var _open: bool = false
## Ship abilities rolled and waiting for their card.
var _pending: Array[StringName] = []
var _result: StringName = &""
var _letter: StringName = &""
var _landed: bool = false
var _time: float = 0.0
var _next_flip: float = 0.0
var _hidden_layers: Array[CanvasLayer] = []
var _rng := RandomNumberGenerator.new()

var _root: Control
var _card: PanelContainer
var _style: StyleBoxFlat
var _title: Label
## The spinning augment's name, under its icon.
var _letter_label: Label
## The spinning augment's icon, turning in its own view.
var _icon_view: SubViewportContainer
var _icon_holder: Node3D
var _name_label: Label
var _description: Label
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 103
	visible = false
	_rng.randomize()
	_build()
	EventBus.ship_ability_brick_collected.connect(_on_brick_collected)


func _exit_tree() -> void:
	if _open:
		get_tree().paused = false


func _process(delta: float) -> void:
	if not _open:
		# Waits while anything else has the game paused.
		if not _pending.is_empty() and not get_tree().paused:
			open(_pending.pop_front())
		return
	_time += delta
	_icon_holder.rotate_y(ICON_TURN_SPEED * delta)
	if not _landed:
		if _time >= spin_time:
			_land()
		elif _time >= _next_flip:
			_show_letter(_pick_spin_letter())
			_next_flip = _time + get_spin_interval(_time)
	else:
		var blinking := _time - spin_time
		if blinking < blink_time and blink_count > 0:
			# Each blink is off, then on.
			var phase := blinking / (blink_time / blink_count)
			var shown := 0.0 if phase - floorf(phase) < 0.5 else 1.0
			_letter_label.modulate.a = shown
			_icon_view.modulate.a = shown
		else:
			_letter_label.modulate.a = 1.0
			_icon_view.modulate.a = 1.0
			_hint.modulate.a = 1.0
			if Input.is_action_just_pressed(CLOSE_ACTION):
				close()


## The card's title (tests).
func get_title() -> String:
	return _title.text


func is_open() -> bool:
	return _open


## True once the blinks are over and X can close it.
func can_close() -> bool:
	return _open and _landed and _time >= spin_time + blink_time


## The rolled ship ability on the card now, and the letter it shows (tests).
func get_result() -> StringName:
	return _result


func get_letter() -> StringName:
	return _letter


func is_landed() -> bool:
	return _landed


func get_pending() -> Array[StringName]:
	return _pending


## The gap between letters [param time] seconds into the spin.
func get_spin_interval(time: float) -> float:
	var t := clampf(time / maxf(spin_time, 0.001), 0.0, 1.0)
	return lerpf(spin_start_interval, spin_end_interval, t * t)


## Freezes the game and spins the card for [param id], already rolled.
func open(id: StringName) -> void:
	if _open:
		return
	_open = true
	_result = id
	_landed = false
	_time = 0.0
	_letter = &""
	get_tree().paused = true
	_hide_huds()
	_layout()
	_name_label.text = ""
	_description.text = ""
	_name_label.visible = false
	_description.visible = false
	_hint.modulate.a = 0.0
	_letter_label.modulate.a = 1.0
	_icon_view.modulate.a = 1.0
	_show_letter(_pick_spin_letter())
	_next_flip = get_spin_interval(0.0)
	var fx := _get_fx()
	if pulse_world and fx:
		fx.pulse_world_while_paused(spin_time + blink_time)
	visible = true


## Hides the card and lets the game carry on. The game unpauses at the end of the frame, so the X that
## closed it doesn't also launch.
func close() -> void:
	if not _open:
		return
	if not _landed:
		_land()
	_open = false
	visible = false
	(_icon_view.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.visible = true
	_hidden_layers.clear()
	get_tree().set_deferred(&"paused", false)


func _on_brick_collected(_brick: Node3D) -> void:
	_pending.append(Toolbox.roll())


## Lands on the rolled ship ability: it goes into the Toolbox, its name and description show, and the blinks
## start.
func _land() -> void:
	_landed = true
	_show_letter(_result)
	Toolbox.add(_result)
	# The name already shows under the icon; the description joins it.
	_name_label.text = ""
	_description.text = Toolbox.get_description(_result)
	_description.visible = true
	_card.reset_size()
	_center_card.call_deferred()


## A letter for the spin: any but the one showing and the result, so the landing is always a change too.
func _pick_spin_letter() -> StringName:
	var choices: Array[StringName] = []
	for id in Toolbox.IDS:
		if id != _letter and id != _result:
			choices.append(id)
	return choices[_rng.randi_range(0, choices.size() - 1)]


## Shows [param letter] (an augment): its icon, turning, and its name.
func _show_letter(letter: StringName) -> void:
	_letter = letter
	_letter_label.text = Toolbox.get_display_name(letter)
	for child in _icon_holder.get_children():
		_icon_holder.remove_child(child)
		child.queue_free()
	var icon := AugmentIcon.build(letter, 0.5)
	if icon:
		_icon_holder.add_child(icon)
	(_icon_view.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	letter_shown.emit(letter)


func _layout() -> void:
	var height := get_viewport().get_visible_rect().size.y
	var width := get_viewport().get_visible_rect().size.x
	_title.add_theme_font_size_override(&"font_size", maxi(int(height * 0.06), 8))
	_letter_label.add_theme_font_size_override(&"font_size", maxi(int(height * 0.05), 8))
	var icon_side := maxf(height * 0.28, 8.0)
	_icon_view.custom_minimum_size = Vector2(icon_side, icon_side)
	(_icon_view.get_child(0) as SubViewport).size = Vector2i(int(icon_side), int(icon_side))
	_name_label.add_theme_font_size_override(&"font_size", maxi(int(height * 0.04), 8))
	_description.add_theme_font_size_override(&"font_size", maxi(int(height * 0.026), 8))
	_hint.add_theme_font_size_override(&"font_size", maxi(int(height * 0.035), 8))
	_description.custom_minimum_size.x = width * 0.36
	_style.set_content_margin_all(height * 0.045)
	_style.set_corner_radius_all(int(height * 0.03))
	_card.reset_size()
	_center_card.call_deferred()


func _center_card() -> void:
	_card.reset_size()
	_card.position = (get_viewport().get_visible_rect().size - _card.size) * 0.5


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

	_card = PanelContainer.new()
	_card.name = "Card"
	_style = StyleBoxFlat.new()
	_style.bg_color = Color.WHITE
	_style.anti_aliasing = true
	_style.anti_aliasing_size = 1.5
	_style.corner_detail = 12
	_card.add_theme_stylebox_override(&"panel", _style)
	var frost := ShaderMaterial.new()
	frost.shader = card_shader
	frost.set_shader_parameter(&"frost", card_frost)
	_card.material = frost
	_root.add_child(_card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_card.add_child(column)
	_title = _make_label("ZURD AUGMENT!", 32)
	column.add_child(_title)
	_icon_view = _make_icon_view()
	column.add_child(_icon_view)
	_letter_label = _make_label("?", 40)
	_letter_label.name = "Letter"
	column.add_child(_letter_label)
	_name_label = _make_label("", 28)
	_name_label.name = "Name"
	column.add_child(_name_label)
	_description = _make_label("", 20)
	_description.name = "Description"
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_description)
	_hint = _make_label("PRESS X", 18)
	column.add_child(_hint)


## The icon's own little 3D view: a camera, a light and a holder for the turning icon, on a see-through
## background so the frosted card shows behind it.
func _make_icon_view() -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.name = "IconView"
	container.stretch = true
	container.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var viewport := SubViewport.new()
	viewport.name = "View"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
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
	camera.position = Vector3(0.0, 0.0, 2.4)
	_icon_holder = Node3D.new()
	_icon_holder.name = "Holder"
	viewport.add_child(_icon_holder)
	return container


## The icon shown now (tests): the holder's child, or null.
func get_icon() -> Node3D:
	return _icon_holder.get_child(0) as Node3D if _icon_holder.get_child_count() > 0 else null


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
	var world := get_parent()
	return world.find_child("SculptureFx", true, false) as SculptureFx if world else null
