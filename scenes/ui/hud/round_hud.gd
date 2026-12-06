class_name RoundHud
extends CanvasLayer

## The round's 2D HUD (plan claude/plans/2026-12-05-progression-mode-plan.md), made by its [RoundKeeper]:
## when the round ends it opens the fashion show of the round's clouds over the paused game (plan
## claude/plans/2026-12-05-sculpture-fashion-show-plan.md), and leaves for the main menu when the
## show asks to. The clock, clouds, next size and level show on the cockpit's round gauge instead
## (plan 2026-12-05-ship-interior).

const MENU_PATH := "uid://68dobhnbf23d" # main_menu.tscn
const ShowScene := preload("res://scenes/ui/fashion_show/fashion_show.tscn")

## The round it shows. Set by the keeper before it's added.
var keeper: Node
## The fashion show, once the round has ended.
var fashion_show: CanvasLayer

var _leaving: bool = false


func _ready() -> void:
	# The show works while the round has the game paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	EventBus.round_ended.connect(_on_round_ended)


## Leaves the finished round for the main menu.
func go_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	if keeper:
		keeper.call(&"release_pause")
	SceneChanger.change_scene_async(MENU_PATH)


func _on_round_ended(_clouds: int) -> void:
	if fashion_show:
		return
	fashion_show = ShowScene.instantiate()
	var clouds: Array = keeper.get(&"clouds") if keeper else []
	var round_length: float = keeper.get(&"round_length") if keeper else 0.0
	var fx: Node = keeper.get_parent().get_node_or_null(^"SculptureFx") if keeper and keeper.get_parent() else null
	fashion_show.call(&"setup", clouds, round_length, fx)
	fashion_show.connect(&"leave_requested", go_to_menu)
	add_child(fashion_show)
