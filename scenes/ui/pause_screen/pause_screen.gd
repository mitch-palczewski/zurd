class_name PauseScreen
extends CanvasLayer

## The pause screen (plan 2026-12-07-pause-screen): Start (or Escape), action `pause`, pauses the
## game, hides the world's HUDs, blurs the view out of focus and shows PAUSED in the middle in a CRT
## on-screen-display face, slowly pulsing. Pressing it again carries on. It does nothing while the
## progress overlay is open, and the overlay does nothing while it is. A placeholder: no menu yet.

const PAUSE_ACTION := &"pause"

## The progress overlay; the pause button does nothing while it's open.
@export var progress_overlay: ProgressOverlay
## The text's height, as a share of the screen's.
@export_range(0.01, 0.5) var text_height: float = 0.08
## The text's dimmest opacity while it pulses.
@export_range(0.0, 1.0) var pulse_min_alpha: float = 0.35
## Seconds for one pulse, bright to dim and back.
@export var pulse_period: float = 2.5
@export var font: Font = preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")
@export var blur_shader: Shader = preload("res://assets/shaders/blur.gdshader")

var _open: bool = false
var _was_paused: bool = false
## Seconds since it opened, counted while paused, for the pulse.
var _open_time: float = 0.0
var _hidden_layers: Array[CanvasLayer] = []

var _blur: ColorRect
var _label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 101
	visible = false
	_build()
	get_viewport().size_changed.connect(_fit_text)


func _exit_tree() -> void:
	if _open:
		close()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed(PAUSE_ACTION):
		if _open:
			close()
		elif not (progress_overlay and progress_overlay.is_open()):
			open()
		return
	if _open:
		_open_time += delta
		_label.modulate.a = get_pulse_alpha()


func is_open() -> bool:
	return _open


## The text's opacity now: 1 when it opens, easing down to [member pulse_min_alpha] and back each
## [member pulse_period]. It runs while the game is paused.
func get_pulse_alpha() -> float:
	return lerpf(pulse_min_alpha, 1.0, get_pulse(_open_time, pulse_period))


## The pulse's strength [param seconds] in: 1 at the start, easing to 0 and back each [param period].
## The progress overlay's halo swells by the same one (plan 2026-12-08-progress-grid).
static func get_pulse(seconds: float, period: float) -> float:
	return 0.5 + 0.5 * cos(TAU * seconds / maxf(period, 0.01))


## The PAUSED label (tests).
func get_label() -> Label:
	return _label


## Pauses the game, hides the HUDs, blurs the view and shows the text.
func open() -> void:
	if _open:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_hide_huds()
	_open_time = 0.0
	_label.modulate.a = 1.0
	_fit_text()
	visible = true


## Hides the screen, shows the HUDs again and lets the game carry on.
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.visible = true
	_hidden_layers.clear()
	get_tree().paused = _was_paused


func _build() -> void:
	_blur = ColorRect.new()
	_blur.name = "Blur"
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = blur_shader
	_blur.material = material
	add_child(_blur)
	_label = Label.new()
	_label.name = "Text"
	_label.text = "PAUSED"
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override(&"font", font)
	_label.add_theme_color_override(&"font_color", Color.WHITE)
	add_child(_label)
	_fit_text()


func _fit_text() -> void:
	if _label:
		var height := get_viewport().get_visible_rect().size.y
		_label.add_theme_font_size_override(&"font_size", maxi(int(height * text_height), 8))


## Hides every other visible CanvasLayer in the world (the ship HUD with its compass, the testing HUD).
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
