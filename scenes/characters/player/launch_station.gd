class_name LaunchStation
extends Node

## One launch button or launch station (Ship-Controls Design Doc §5.3, Launch-Station Design Doc §3).
## It fires through the ship's shared [LaunchObjectComponent] from its own side, paying for each launch
## from the ship's [LaunchStamina]. A button with a [member selection_station] fires that station's
## selection, so what's shown is always what launches.
##
## A station with previous / next actions holds the ship's selection, shown at all times on its
## [LaunchPreview] (plan 2026-11-27-pedestal-lock):
## - Random (the default): the pedestal shows the next object, rolled at random. A launch fires it, then
##   a new one is rolled.
## - Locked: holding a launch button for [member lock_hold_time] locks in the object that press
##   launched, and every launch fires it. Holding again unlocks, back to Random.
## - Previous / next step from the shown object through the catalog, wrapping. Unlocked, the stepped-to
##   object fires once and Random carries on; locked, it becomes the locked object.

@export var station_id: StringName = &"pilot"
@export var launcher: LaunchObjectComponent
## The bar each launch is paid from. Empty: launches are free.
@export var stamina: LaunchStamina
## Sideways offset of this station's launch point and pedestal from the middle of the ship, matching
## the side the station stands on in the room. Positive is right.
@export var side_offset: float = 0.0
## Shows the selection. Optional: a station without one still selects, it just shows nothing.
@export var preview: LaunchPreview
## The station whose selection this button fires. Empty: its own.
@export var selection_station: LaunchStation

@export_group("Input")
@export var fire_action: StringName = &"ship_launch"
## Leave both selection actions empty for a button that doesn't choose.
@export var prev_action: StringName = &""
@export var next_action: StringName = &""

@export_group("Timing")
## Seconds a launch button must be held to lock the selection, or to unlock it.
@export var lock_hold_time: float = 1.2

## The shown object: an index among the launcher's catalog objects
## ([method LaunchObjectComponent.get_object_scene]), or -1 when the catalog has none.
var selected_index: int = -1
## True while the selection is locked: launches keep firing the shown object.
var is_locked: bool = false

## How long this station's launch button has been held, whether this hold already toggled the lock,
## and the object its press launched (-1 if it didn't launch).
var _fire_hold_time: float = 0.0
var _fire_hold_used: bool = false
var _press_index: int = -1


func _ready() -> void:
	if not launcher:
		push_error("LaunchStation '%s': no launcher assigned." % station_id)
	for action: StringName in [fire_action, prev_action, next_action]:
		if action != &"" and not InputMap.has_action(action):
			push_error("LaunchStation '%s': input action '%s' does not exist." % [station_id, action])
	if preview:
		preview.position.x = side_offset
	if has_selection() and launcher:
		selected_index = launcher.pick_random_index()
		_show_selection()


func _process(delta: float) -> void:
	if not launcher:
		return

	if has_selection():
		var prev_pressed := _is_just_pressed(prev_action)
		var next_pressed := _is_just_pressed(next_action)
		if prev_pressed or next_pressed:
			step(int(next_pressed) - int(prev_pressed))

	if _is_just_pressed(fire_action):
		_fire_hold_time = 0.0
		_fire_hold_used = false
		_press_index = -1
		if stamina == null or stamina.spend():
			var owner_station := _get_owner_station()
			var index := owner_station.selected_index if owner_station.has_selection() else -1
			launcher.launch_object(get_launch_scene(), side_offset)
			_press_index = index
			if owner_station.has_selection():
				owner_station.on_launched()
	else:
		_update_fire_hold(delta)


## True when this station holds a selection of its own.
func has_selection() -> bool:
	return prev_action != &"" or next_action != &""


## The shown object's scene: what the next launch fires. Null when there's no selection (a random
## object) or the catalog is empty.
func get_selected_scene() -> PackedScene:
	if selection_station:
		return selection_station.get_selected_scene()
	if not has_selection() or not launcher:
		return null
	if selected_index < 0 or selected_index >= launcher.get_object_count():
		selected_index = launcher.pick_random_index()
		_show_selection()
	return launcher.get_object_scene(selected_index)


## The object a launch fires: the shown one.
func get_launch_scene() -> PackedScene:
	return get_selected_scene()


## Called after a launch of the shown object. Unlocked, rolls the next random object.
func on_launched() -> void:
	if is_locked:
		return
	_set_index(launcher.pick_random_index())


## Steps the shown object by [param step] through the catalog, wrapping. Unlocked, the new object fires
## on the next launch only; locked, it becomes the locked object.
func step(by: int) -> void:
	var count := launcher.get_object_count() if launcher else 0
	if by == 0 or count == 0:
		return
	_set_index(wrapi(selected_index + by, 0, count))


## Locks the selection on catalog index [param index] (or the shown object if it's -1), or unlocks it
## and rolls a random object.
func toggle_lock(index: int = -1) -> void:
	if is_locked:
		is_locked = false
		if preview:
			preview.set_locked(false)
		_set_index(launcher.pick_random_index())
		return
	is_locked = true
	if preview:
		preview.set_locked(true)
	if index >= 0 and index != selected_index:
		_set_index(index)


func _set_index(index: int) -> void:
	if index == selected_index:
		return
	selected_index = index
	_show_selection()
	EventBus.launch_selection_changed.emit(station_id, get_selected_scene())


## Holding the launch button for [member lock_hold_time] toggles the lock once per hold, on the
## station that holds the selection.
func _update_fire_hold(delta: float) -> void:
	if not _is_held(fire_action):
		_fire_hold_time = 0.0
		_fire_hold_used = false
		return
	if _fire_hold_used:
		return
	_fire_hold_time += delta
	if _fire_hold_time < lock_hold_time:
		return
	_fire_hold_used = true
	var owner_station := _get_owner_station()
	if owner_station.has_selection():
		owner_station.toggle_lock(_press_index)


func _get_owner_station() -> LaunchStation:
	return selection_station if selection_station else self


func _show_selection() -> void:
	if not preview:
		return
	var scene := launcher.get_object_scene(selected_index) if launcher and selected_index >= 0 else null
	preview.show_object(scene)


func _is_just_pressed(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_just_pressed(action)


func _is_held(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_pressed(action)
