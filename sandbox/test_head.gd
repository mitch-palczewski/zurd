extends Node3D

## Throwaway driver for the floating-head facial API (see scenes/characters/head/head.gd).
## Run with F6. Keys: 1 happy · 2 angry · 3 sad · 4 surprised · 0 idle · T toggle talking · B blink.
## Not shipped code.

@onready var _head: Head = $Head

var _talking: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if not _head:
		return
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1: _head.set_expression(HeadClips.HAPPY)
		KEY_2: _head.set_expression(HeadClips.ANGRY)
		KEY_3: _head.set_expression(HeadClips.SAD)
		KEY_4: _head.set_expression(HeadClips.SURPRISED)
		KEY_0: _head.set_expression(HeadClips.IDLE)
		KEY_T:
			_talking = not _talking
			_head.set_talking(_talking)
		KEY_B:
			_head.blink()
