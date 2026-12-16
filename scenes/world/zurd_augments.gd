class_name ZurdAugments
extends Node

## Runs the Zurd Augments (plan 2026-12-15-first-zurd-augments): one at a time, never stacking. Using a
## token in the progress overlay queues its augment ([method queue]); it starts on the first frame the game
## runs again (the overlay closed), and lasts its [method Toolbox.get_duration]. Its clock runs only while
## the game does, so the pause menu, the progress overlay and every card stop it. The effects themselves
## live with what they change (the launch station, the flight, the Zurds, the sculptures), which ask
## [method get_active] / [method is_on] each frame, so they undo themselves when it ends or the world goes.
## A node in [code]game_systems.tscn[/code].

## The world's runner, or null with none in the tree.
static var _current: ZurdAugments = null

## The augment waiting for the game to run again, or &"".
var _queued: StringName = &""
## The augment running now, or &"".
var _active: StringName = &""
var _time_left: float = 0.0


func _enter_tree() -> void:
	_current = self


func _exit_tree() -> void:
	if _current == self:
		_current = null


## The world's runner, or null.
static func get_runner() -> ZurdAugments:
	return _current if is_instance_valid(_current) else null


## The augment running now in the world, or &"" with none.
static func get_active() -> StringName:
	var runner := get_runner()
	return runner._active if runner else &""


## True while [param id] runs in the world.
static func is_on(id: StringName) -> bool:
	return id != &"" and get_active() == id


## True while an augment runs or waits to start: no other token can be used.
func is_busy() -> bool:
	return _active != &"" or _queued != &""


## The augment waiting to start, or &"".
func get_queued() -> StringName:
	return _queued


## The running augment's seconds left (0 with none).
func get_time_left() -> float:
	return _time_left if _active != &"" else 0.0


## Queues [param id] to start once the game runs again. Returns false, changing nothing, while another
## runs or waits.
func queue(id: StringName) -> bool:
	if is_busy() or not Toolbox.IDS.has(id):
		return false
	_queued = id
	return true


## Starts the queued augment now (also done by itself on the first frame the game runs).
func start() -> void:
	if _queued == &"" or _active != &"":
		return
	_active = _queued
	_queued = &""
	_time_left = Toolbox.get_duration(_active)
	EventBus.augment_started.emit(_active)


## Ends the running augment now.
func end() -> void:
	if _active == &"":
		return
	var id := _active
	_active = &""
	_time_left = 0.0
	# Fly Paper's sticky objects go back to normal, but those holding Zurds, which are trapped.
	if id == Toolbox.FLY_PAPER:
		FlyPaper.end_stickiness(get_tree())
	EventBus.augment_ended.emit(id)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _active == &"":
		start()
		return
	_time_left -= delta
	if _time_left <= 0.0:
		end()
