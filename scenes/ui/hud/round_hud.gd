class_name RoundHud
extends CanvasLayer

## The round's HUD (plan claude/plans/2026-12-05-progression-mode-plan.md), made by its [RoundKeeper]
## and built in code. A placeholder look:
## - A line near the top of the view: the time left, the clouds made, the next cloud's size and the
##   Zurds' level. In the round's last minute the clock turns red and pulses.
## - When the round ends, a very simple game-over panel over the paused game: the clouds made and a
##   button back to the main menu.

const MENU_PATH := "uid://68dobhnbf23d" # main_menu.tscn

## The round it shows. Set by the keeper before it's added.
var keeper: Node

@export var text_color: Color = Color(1.0, 1.0, 1.0, 0.85)
@export var warning_color: Color = Color(1.0, 0.3, 0.25)
## Font size at 1080 lines tall.
@export var font_size: int = 22
## Distance from the top of the view to the line, in pixels at 1080 lines tall: below the compass.
@export var top_margin: float = 64.0

var status_label: Label
var game_over_panel: PanelContainer
var game_over_label: Label
var menu_button: Button

var _time: float = 0.0


func _ready() -> void:
	# The game-over panel works while the round has the game paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	status_label = Label.new()
	status_label.name = "Status"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	status_label.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	status_label.add_theme_constant_override(&"shadow_offset_x", 1)
	status_label.add_theme_constant_override(&"shadow_offset_y", 1)
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status_label)
	_build_game_over_panel()
	EventBus.round_ended.connect(_on_round_ended)


func _process(delta: float) -> void:
	_time += delta
	if keeper == null:
		return
	var scale := get_viewport().get_visible_rect().size.y / 1080.0
	status_label.add_theme_font_size_override(&"font_size", maxi(roundi(font_size * scale), 8))
	status_label.position.y = top_margin * scale
	status_label.text = get_status_text()
	var color := text_color
	if keeper.call(&"is_ending"):
		var pulse := 0.5 + 0.5 * sin(_time * TAU * 1.5)
		color = warning_color.lerp(text_color, pulse * 0.5)
	status_label.add_theme_color_override(&"font_color", color)


## The status line: "9:41   clouds 2   next cloud 15   Zurds Easy".
func get_status_text() -> String:
	var left: float = ceilf(keeper.get(&"time_left"))
	return "%d:%02d   clouds %d   next cloud %d   Zurds %s" % [floori(left / 60.0), int(left) % 60,
			keeper.get(&"clouds_made"), keeper.get(&"cloud_size"), keeper.call(&"get_level_name")]


## Leaves the finished round for the main menu.
func go_to_menu() -> void:
	menu_button.disabled = true
	if keeper:
		keeper.call(&"release_pause")
	SceneChanger.change_scene_async(MENU_PATH)


func _on_round_ended(clouds: int) -> void:
	game_over_label.text = "Time's up\n\n%d cloud%s" % [clouds, "" if clouds == 1 else "s"]
	game_over_panel.visible = true
	menu_button.grab_focus()


func _build_game_over_panel() -> void:
	var center := CenterContainer.new()
	center.name = "GameOver"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	game_over_panel = PanelContainer.new()
	game_over_panel.name = "Panel"
	game_over_panel.visible = false
	center.add_child(game_over_panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	game_over_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 24)
	margin.add_child(column)
	game_over_label = Label.new()
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_label.add_theme_font_size_override(&"font_size", 36)
	column.add_child(game_over_label)
	menu_button = Button.new()
	menu_button.name = "MenuButton"
	menu_button.text = "Main menu"
	menu_button.pressed.connect(go_to_menu)
	column.add_child(menu_button)
