class_name GameOverScreen
extends CanvasLayer

## The end of a run (plan 2026-12-13-latch-drains-arsenal; a placeholder look): when latched Zurds have
## eaten the last object in the arsenal ([signal EventBus.arsenal_emptied]), it waits for the eaten
## object to float away ([member open_delay]), then pauses the game and covers it in red at
## [member cover_alpha], asking "Try again?" with Yes / No. Left / right pick, X answers, the Y and N keys
## and the mouse work too. Yes starts the world over; No goes back to the main menu. Both clear the
## CloudLog. The pause menu and the progress overlay don't open over it.

const MAIN_MENU_PATH := "uid://68dobhnbf23d" # main_menu.tscn
const LEFT_ACTIONS: Array[StringName] = [&"ship_turn_left", &"ui_left"]
const RIGHT_ACTIONS: Array[StringName] = [&"ship_turn_right", &"ui_right"]
const CHOOSE_ACTION := &"launch_station_fire"

## Seconds after the last object is eaten before it opens: its eaten animation (LaunchPreview.consume_time).
@export var open_delay: float = 1.5
@export var cover_color: Color = Color(1.0, 0.0, 0.0)
@export_range(0.0, 1.0) var cover_alpha: float = 0.5
## A line's height, as a share of the screen's.
@export_range(0.01, 0.5) var text_height: float = 0.07
@export var font: Font = preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")

## How an answer changes scene: [code]func(path: String)[/code]. Tests swap it to catch the request.
var change_scene: Callable = func(path: String) -> void: SceneChanger.change_scene_async(path)

var _open: bool = false
## Seconds left before it opens; below 0 while nothing is waiting.
var _delay_left: float = -1.0
var _yes: bool = true

var _cover: ColorRect
var _question: Label
var _yes_label: Label
var _no_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 103
	visible = false
	_build()
	EventBus.arsenal_emptied.connect(_on_arsenal_emptied)
	get_viewport().size_changed.connect(_fit_text)


func _exit_tree() -> void:
	if _open:
		get_tree().paused = false


func _process(delta: float) -> void:
	if not _open:
		# Counts in game time, so it waits while something else pauses the game.
		if _delay_left >= 0.0 and not get_tree().paused:
			_delay_left -= delta
			if _delay_left < 0.0:
				open()
		return
	if _any_just_pressed(LEFT_ACTIONS):
		pick_yes(true)
	elif _any_just_pressed(RIGHT_ACTIONS):
		pick_yes(false)
	elif Input.is_action_just_pressed(CHOOSE_ACTION):
		answer(_yes)


## Y and N answer on the keyboard.
func _input(event: InputEvent) -> void:
	if not _open:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_Y:
		answer(true)
		get_viewport().set_input_as_handled()
	elif key.physical_keycode == KEY_N:
		answer(false)
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _open


## True while it is waiting to open (tests).
func is_pending() -> bool:
	return _delay_left >= 0.0


func is_yes_picked() -> bool:
	return _yes


func get_question() -> String:
	return _question.text


## The red cover (tests).
func get_cover() -> ColorRect:
	return _cover


## Pauses the game and asks, on Yes.
func open() -> void:
	if _open:
		return
	_open = true
	_delay_left = -1.0
	_yes = true
	get_tree().paused = true
	_show_selection()
	_fit_text()
	visible = true


## Yes starts the world over, No goes to the main menu; both clear the CloudLog for a fresh run.
func answer(yes: bool) -> void:
	if not _open:
		return
	_open = false
	visible = false
	CloudLog.clear()
	Toolbox.clear()
	var path := MAIN_MENU_PATH
	if yes:
		var world := get_parent()
		path = world.scene_file_path if world else ""
	get_tree().paused = false
	if not path.is_empty():
		change_scene.call(path)


func pick_yes(yes: bool) -> void:
	_yes = yes
	_show_selection()


func _on_arsenal_emptied() -> void:
	if not _open:
		_delay_left = open_delay


func _show_selection() -> void:
	_yes_label.text = ("> " if _yes else "  ") + "Yes"
	_no_label.text = ("  " if _yes else "> ") + "No"


func _build() -> void:
	_cover = ColorRect.new()
	_cover.name = "Cover"
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.color = Color(cover_color, cover_alpha)
	add_child(_cover)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var column := VBoxContainer.new()
	center.add_child(column)
	_question = _make_label("Try again?")
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_question)
	var answers := HBoxContainer.new()
	answers.alignment = BoxContainer.ALIGNMENT_CENTER
	answers.add_theme_constant_override(&"separation", 60)
	column.add_child(answers)
	_yes_label = _make_label("Yes")
	_no_label = _make_label("No")
	for pair: Array in [[_yes_label, true], [_no_label, false]]:
		var label: Label = pair[0]
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.mouse_entered.connect(pick_yes.bind(pair[1]))
		label.gui_input.connect(_on_answer_input.bind(pair[1]))
		answers.add_child(label)
	_show_selection()
	_fit_text()


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", font)
	label.add_theme_color_override(&"font_color", Color.WHITE)
	return label


func _fit_text() -> void:
	if _question == null:
		return
	var size := maxi(int(get_viewport().get_visible_rect().size.y * text_height), 8)
	for label in [_question, _yes_label, _no_label]:
		(label as Label).add_theme_font_size_override(&"font_size", size)


func _on_answer_input(event: InputEvent, yes: bool) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		answer(yes)


static func _any_just_pressed(actions: Array[StringName]) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false
