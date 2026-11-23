class_name LaunchStation
extends Node

## One launch button or launch station (Ship-Controls Design Doc §5.3, Launch-Station Design Doc §3).
## It fires through the ship's shared [LaunchObjectComponent] from its own side and keeps its own
## cooldown. A station with previous / next actions holds the ship's selection, shown at all times on
## its [LaunchPreview]: the Random slot, then every catalog object. A selection stays until someone
## changes it. A button with a [member selection_station] fires that station's selection, so what's
## shown is always what launches.

## The selection's Random slot: each launch fires a random object.
const RANDOM_INDEX := -1

## Names this station in [signal EventBus.launch_selection_changed].
@export var station_id: StringName = &"pilot"
@export var launcher: LaunchObjectComponent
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
@export var cooldown_time: float = 0.5
## Seconds a selection button must be held to jump back to the Random slot.
@export var hold_to_random_time: float = 1.5

## The selected slot: [constant RANDOM_INDEX], or an index among the launcher's catalog objects
## ([method LaunchObjectComponent.get_object_scene]).
var selected_index: int = RANDOM_INDEX

var _cooldown_timer: float = 0.0
## How long a selection button has been held, and whether this hold already went back to Random.
var _hold_time: float = 0.0
var _hold_used: bool = false


func _ready() -> void:
	if not launcher:
		push_error("LaunchStation '%s': no launcher assigned." % station_id)
	for action: StringName in [fire_action, prev_action, next_action]:
		if action != &"" and not InputMap.has_action(action):
			push_error("LaunchStation '%s': input action '%s' does not exist." % [station_id, action])
	if preview:
		preview.position.x = side_offset
		_show_selection()


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

	if not launcher:
		return

	if has_selection():
		var prev_pressed := _is_just_pressed(prev_action)
		var next_pressed := _is_just_pressed(next_action)
		if prev_pressed or next_pressed:
			_hold_time = 0.0
			_hold_used = false
			_select(int(next_pressed) - int(prev_pressed))
		else:
			_update_hold(delta)

	if _is_just_pressed(fire_action) and _cooldown_timer <= 0.0:
		launcher.launch_object(get_launch_scene(), side_offset)
		_cooldown_timer = cooldown_time


## True when this station holds a selection of its own.
func has_selection() -> bool:
	return prev_action != &"" or next_action != &""


## The selected object's scene, or null on the Random slot.
func get_selected_scene() -> PackedScene:
	if selection_station:
		return selection_station.get_selected_scene()
	if not has_selection() or not launcher or selected_index == RANDOM_INDEX:
		return null
	if selected_index >= launcher.get_object_count():
		selected_index = RANDOM_INDEX
		return null
	return launcher.get_object_scene(selected_index)


## The object a launch fires: the selected one, or null (random) on the Random slot.
func get_launch_scene() -> PackedScene:
	return get_selected_scene()


## Steps the selection by [param step] through the Random slot and the catalog, wrapping.
func _select(step: int) -> void:
	if step == 0:
		return
	selected_index = wrapi(selected_index + step, RANDOM_INDEX, launcher.get_object_count())
	_show_selection()
	EventBus.launch_selection_changed.emit(station_id, get_selected_scene())


## Holding a selection button for [member hold_to_random_time] goes back to the Random slot, once per
## hold.
func _update_hold(delta: float) -> void:
	if not _is_held(prev_action) and not _is_held(next_action):
		_hold_time = 0.0
		_hold_used = false
		return
	if _hold_used:
		return
	_hold_time += delta
	if _hold_time < hold_to_random_time:
		return
	_hold_used = true
	if selected_index != RANDOM_INDEX:
		selected_index = RANDOM_INDEX
		_show_selection()
		EventBus.launch_selection_changed.emit(station_id, null)


func _show_selection() -> void:
	if not preview:
		return
	var scene := get_selected_scene()
	if scene:
		preview.show_object(scene)
	else:
		preview.show_random()


func _is_just_pressed(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_just_pressed(action)


func _is_held(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_pressed(action)
