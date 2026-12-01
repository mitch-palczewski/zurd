class_name ButtonSwatInput
extends Node

## Swats with a button: a button has no cursor to aim with, so it swats straight ahead from the middle
## of the view. Lets one player repel Zurds without a mouse, a lidar or a second player.

const VIEW_CENTER := Vector2(0.5, 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ship_swat_ahead"):
		EventBus.swat_requested.emit(VIEW_CENTER)
