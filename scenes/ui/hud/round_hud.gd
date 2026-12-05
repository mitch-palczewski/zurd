class_name RoundHud
extends CanvasLayer

## The round's 2D HUD (plan claude/plans/2026-12-05-progression-mode-plan.md), made by its [RoundKeeper]
## and built in code: a very simple placeholder game-over panel over the paused game when the round
## ends, with the clouds made and a button back to the main menu. The clock, clouds, next size and
## level show on the cockpit's round gauge instead (plan 2026-12-05-ship-interior).

const MENU_PATH := "uid://68dobhnbf23d" # main_menu.tscn

## The round it shows. Set by the keeper before it's added.
var keeper: Node

var game_over_panel: PanelContainer
var game_over_label: Label
var menu_button: Button


func _ready() -> void:
	# The game-over panel works while the round has the game paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	_build_game_over_panel()
	EventBus.round_ended.connect(_on_round_ended)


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
