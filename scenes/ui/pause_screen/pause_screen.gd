class_name PauseScreen
extends CanvasLayer

## The pause menu (plans 2026-12-07-pause-screen, 2026-12-12-object-unlocks part 2): Start (or Escape),
## action `pause`, pauses the game, hides the world's HUDs, blurs the view out of focus and shows a menu
## in a CRT on-screen-display face: Resume, Reset World, Controls, Main Menu. Up / down move, X chooses,
## A goes back, and the mouse works too (hover selects, click chooses). Reset World and Main Menu ask
## "Are you sure?" first, starting on No. Start closes it from any page. It does nothing while the
## progress overlay or the unlock card is open, and they do nothing while it is.

const PAUSE_ACTION := &"pause"
const MAIN_MENU_PATH := "uid://68dobhnbf23d" # main_menu.tscn

enum Page { LIST, CONFIRM, CONTROLS }
enum Item { RESUME, RESET_WORLD, CONTROLS, MAIN_MENU }

const ITEM_NAMES: Array[String] = ["Resume", "Reset World", "Controls", "Main Menu"]
const UP_ACTIONS: Array[StringName] = [&"ship_forward", &"ui_up"]
const DOWN_ACTIONS: Array[StringName] = [&"ship_reverse", &"ui_down"]
const LEFT_ACTIONS: Array[StringName] = [&"ship_turn_left", &"ui_left"]
const RIGHT_ACTIONS: Array[StringName] = [&"ship_turn_right", &"ui_right"]
const CHOOSE_ACTION := &"launch_station_fire"
const BACK_ACTION := &"ship_swat_ahead"

## The progress overlay; the pause button does nothing while it's open.
@export var progress_overlay: ProgressOverlay
## The unlock card; the pause button does nothing while it's open.
@export var unlock_card: UnlockCard
## The ship ability card: the pause button does nothing while it is open (plan 2026-12-15-powerup-bricks).
@export var ship_ability_card: ShipAbilityCard
## The game over screen; the pause button does nothing while it's open (plan 2026-12-13-latch-drains-arsenal).
@export var game_over: GameOverScreen
## A menu line's height, as a share of the screen's.
@export_range(0.01, 0.5) var text_height: float = 0.06
## The selected line's dimmest opacity while it pulses.
@export_range(0.0, 1.0) var pulse_min_alpha: float = 0.35
## Seconds for one pulse, bright to dim and back.
@export var pulse_period: float = 2.5
@export var font: Font = preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")
@export var blur_shader: Shader = preload("res://assets/shaders/blur.gdshader")

## How a choice changes scene: [code]func(path: String)[/code]. Tests swap it to catch the request.
var change_scene: Callable = func(path: String) -> void: SceneChanger.change_scene_async(path)

var _open: bool = false
var _was_paused: bool = false
## Seconds since it opened, counted while paused, for the pulse.
var _open_time: float = 0.0
var _hidden_layers: Array[CanvasLayer] = []
var _page: Page = Page.LIST
var _selected: int = Item.RESUME
## The item the question is about, and whether Yes is picked (it starts on No).
var _confirming: Item = Item.RESET_WORLD
var _yes: bool = false

var _blur: ColorRect
var _list: VBoxContainer
var _item_labels: Array[Label] = []
var _confirm_box: VBoxContainer
var _question: Label
var _yes_label: Label
var _no_label: Label
var _controls_box: VBoxContainer
var _controls_label: Label
## The Controls page's dark, beveled backing (2026-12-15).
var _controls_panel: BeveledPanel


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
		elif not (progress_overlay and progress_overlay.is_open()) and not (unlock_card and unlock_card.is_open()) \
				and not (game_over and game_over.is_open()) and not (ship_ability_card and ship_ability_card.is_open()):
			open()
		return
	if not _open:
		return
	_open_time += delta
	match _page:
		Page.LIST:
			if _any_just_pressed(UP_ACTIONS):
				select(_selected - 1)
			elif _any_just_pressed(DOWN_ACTIONS):
				select(_selected + 1)
			elif Input.is_action_just_pressed(CHOOSE_ACTION):
				choose(_selected as Item)
		Page.CONFIRM:
			if _any_just_pressed(LEFT_ACTIONS):
				pick_yes(true)
			elif _any_just_pressed(RIGHT_ACTIONS):
				pick_yes(false)
			elif Input.is_action_just_pressed(CHOOSE_ACTION):
				answer(_yes)
			elif Input.is_action_just_pressed(BACK_ACTION):
				answer(false)
		Page.CONTROLS:
			if Input.is_action_just_pressed(BACK_ACTION) or Input.is_action_just_pressed(CHOOSE_ACTION):
				show_page(Page.LIST)
	_show_selection()


## Y and N answer the question on the keyboard.
func _input(event: InputEvent) -> void:
	if not _open or _page != Page.CONFIRM:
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


## The page shown now (tests).
func get_page() -> Page:
	return _page


## The selected item on the list (tests).
func get_selected() -> int:
	return _selected


## True while Yes is picked on the question (tests).
func is_yes_picked() -> bool:
	return _yes


## The menu's line labels, in order (tests).
func get_item_labels() -> Array[Label]:
	return _item_labels


## The Controls page's text (tests).
func get_controls_text() -> String:
	return _controls_label.text


## The Controls page's backing (tests).
func get_controls_backing() -> BeveledPanel:
	return _controls_panel


## The question's text (tests).
func get_question() -> String:
	return _question.text


## The selected line's opacity now: 1 when it opens, easing down to [member pulse_min_alpha] and back
## each [member pulse_period]. It runs while the game is paused.
func get_pulse_alpha() -> float:
	return lerpf(pulse_min_alpha, 1.0, get_pulse(_open_time, pulse_period))


## The pulse's strength [param seconds] in: 1 at the start, easing to 0 and back each [param period].
## The progress overlay's halo swells by the same one (plan 2026-12-08-progress-grid).
static func get_pulse(seconds: float, period: float) -> float:
	return 0.5 + 0.5 * cos(TAU * seconds / maxf(period, 0.01))


## Pauses the game, hides the HUDs, blurs the view and shows the menu, on Resume.
func open() -> void:
	if _open:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_hide_huds()
	_open_time = 0.0
	_selected = Item.RESUME
	show_page(Page.LIST)
	_fit_text()
	visible = true


## Hides the menu, shows the HUDs again and lets the game carry on. The game unpauses at the end of the
## frame, so the X that chose Resume doesn't also launch.
func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.visible = true
	_hidden_layers.clear()
	get_tree().set_deferred(&"paused", _was_paused)


## Selects the list's [param index], stopping at the ends.
func select(index: int) -> void:
	_selected = clampi(index, 0, ITEM_NAMES.size() - 1)
	_show_selection()


## Does what [param item] says: Resume closes, Controls shows the controls, Reset World and Main Menu
## ask first.
func choose(item: Item) -> void:
	_selected = item
	match item:
		Item.RESUME:
			close()
		Item.CONTROLS:
			show_page(Page.CONTROLS)
		Item.RESET_WORLD, Item.MAIN_MENU:
			_confirming = item
			_yes = false
			_question.text = "%s?\nAre you sure?" % ITEM_NAMES[item]
			show_page(Page.CONFIRM)


## Picks Yes ([param yes]) or No on the question.
func pick_yes(yes: bool) -> void:
	_yes = yes
	_show_selection()


## Answers the question: Yes resets the world or goes to the main menu; No goes back to the list.
func answer(yes: bool) -> void:
	if _page != Page.CONFIRM:
		return
	if not yes:
		show_page(Page.LIST)
		return
	# A fresh run: the progress screen's clouds go too (plan 2026-12-12-object-unlocks, Q12).
	CloudLog.clear()
	Toolbox.clear()
	var path := MAIN_MENU_PATH
	if _confirming == Item.RESET_WORLD:
		var world := get_parent()
		path = world.scene_file_path if world else ""
	close()
	if not path.is_empty():
		change_scene.call(path)


func show_page(page: Page) -> void:
	_page = page
	_list.visible = page == Page.LIST
	_confirm_box.visible = page == Page.CONFIRM
	_controls_box.visible = page == Page.CONTROLS
	if page == Page.CONTROLS:
		_controls_label.text = _controls_text()
	_show_selection()


func _show_selection() -> void:
	var alpha := get_pulse_alpha()
	for i in _item_labels.size():
		var label := _item_labels[i]
		var selected := i == _selected
		label.text = ("> " if selected else "  ") + ITEM_NAMES[i]
		label.modulate.a = alpha if selected else 1.0
	_yes_label.text = ("> " if _yes else "  ") + "Yes"
	_no_label.text = ("  " if _yes else "> ") + "No"
	_yes_label.modulate.a = alpha if _yes else 1.0
	_no_label.modulate.a = 1.0 if _yes else alpha


func _controls_text() -> String:
	var lines := PackedStringArray(["8BitDo arcade stick"])
	lines.append_array(ControlsText.gamepad_lines())
	lines.append_array(["", "Keyboard and mouse"])
	lines.append_array(ControlsText.keyboard_lines())
	lines.append_array(["", "Xbox controller", "Not mapped yet", "", "A / X: back"])
	return "\n".join(lines)


func _build() -> void:
	_blur = ColorRect.new()
	_blur.name = "Blur"
	_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = blur_shader
	_blur.material = material
	add_child(_blur)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_list = VBoxContainer.new()
	_list.name = "List"
	center.add_child(_list)
	for i in ITEM_NAMES.size():
		var label := _make_label(ITEM_NAMES[i])
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.mouse_entered.connect(select.bind(i))
		label.gui_input.connect(_on_item_input.bind(i))
		_list.add_child(label)
		_item_labels.append(label)

	_confirm_box = VBoxContainer.new()
	_confirm_box.name = "Confirm"
	center.add_child(_confirm_box)
	_question = _make_label("Are you sure?")
	_question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_box.add_child(_question)
	var answers := HBoxContainer.new()
	answers.alignment = BoxContainer.ALIGNMENT_CENTER
	answers.add_theme_constant_override(&"separation", 60)
	_confirm_box.add_child(answers)
	_yes_label = _make_label("Yes")
	_no_label = _make_label("No")
	for pair: Array in [[_yes_label, true], [_no_label, false]]:
		var label: Label = pair[0]
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.mouse_entered.connect(pick_yes.bind(pair[1]))
		label.gui_input.connect(_on_answer_input.bind(pair[1]))
		answers.add_child(label)

	_controls_box = VBoxContainer.new()
	_controls_box.name = "Controls"
	center.add_child(_controls_box)
	_controls_label = _make_label("")
	_controls_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_controls_label.gui_input.connect(_on_controls_input)
	_controls_panel = BeveledPanel.new()
	_controls_panel.name = "Backing"
	_controls_panel.padding = Vector2(40.0, 28.0)
	_controls_box.add_child(_controls_panel)
	_controls_panel.add_child(_controls_label)

	show_page(Page.LIST)
	_fit_text()


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", font)
	label.add_theme_color_override(&"font_color", Color.WHITE)
	return label


func _fit_text() -> void:
	if _list == null:
		return
	var height := get_viewport().get_visible_rect().size.y
	var size := maxi(int(height * text_height), 8)
	for label: Label in _item_labels + [_question, _yes_label, _no_label]:
		label.add_theme_font_size_override(&"font_size", size)
	# The controls are a long list: smaller, to fit the screen.
	_controls_label.add_theme_font_size_override(&"font_size", maxi(int(height * 0.022), 8))


func _on_item_input(event: InputEvent, index: int) -> void:
	if _is_click(event) and _page == Page.LIST:
		choose(index as Item)


func _on_answer_input(event: InputEvent, yes: bool) -> void:
	if _is_click(event):
		answer(yes)


func _on_controls_input(event: InputEvent) -> void:
	if _is_click(event):
		show_page(Page.LIST)


static func _is_click(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	return click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT


static func _any_just_pressed(actions: Array[StringName]) -> bool:
	for action in actions:
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			return true
	return false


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
