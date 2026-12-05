class_name LaunchStation
extends Node

## The ship's launch station (Ship-Controls Design Doc §5.3, Launch-Station Design Doc §3): since
## 2026-12-01 its button is the ship's one launch (plan 2026-12-01-pre-merge-prune). It fires through the
## ship's [LaunchObjectComponent], paying for each launch from the ship's [LaunchStamina].
##
## With previous / next actions it holds the ship's selection, shown at all times on its
## [LaunchPreview], so what's shown is always what launches (plan 2026-12-05-random-cycle-selection):
## - Random (the default): the pedestal flicks through every object in a shuffled order, one every
##   [member cycle_interval]. A launch fires the object shown at that moment.
## - Chosen: the first previous / next press stops the flicking on the object shown; further presses
##   step from it through the catalog, wrapping. Every launch fires the chosen object.
## - With no step press and no launch for [member selection_time], the station goes back to Random.

## Names this station in [signal EventBus.launch_selection_changed].
@export var station_id: StringName = &"launch_station"
@export var launcher: LaunchObjectComponent
## The bar each launch is paid from. Empty: launches are free.
@export var stamina: LaunchStamina
## Sideways offset of the launch point from the middle of the ship. Positive is right. Launches leave
## from the middle; the pedestal is placed in the ship scene, on the station's side of the room.
@export var side_offset: float = 0.0
## Shows the selection. Optional: a station without one still selects, it just shows nothing.
@export var preview: LaunchPreview

@export_group("Input")
@export var fire_action: StringName = &"launch_station_fire"
## Leave both selection actions empty for a button that doesn't choose: it launches random objects.
@export var prev_action: StringName = &""
@export var next_action: StringName = &""

@export_group("Timing")
## Seconds a choice lasts after the last step press or launch, before the station goes back to Random.
@export var selection_time: float = 5.0
## Seconds each object shows while the pedestal flicks through them in Random.
@export var cycle_interval: float = 0.12

## The shown object: an index among the launcher's catalog objects
## ([method LaunchObjectComponent.get_object_scene]), or -1 when the catalog has none.
var selected_index: int = -1
## True while an object is chosen; false in Random, while the pedestal flicks through the objects.
var is_chosen: bool = false

## Seconds left before a choice runs out.
var _choice_time_left: float = 0.0
## Random's order: every catalog index once, shuffled each pass, and the position in it.
var _cycle_order: Array[int] = []
var _cycle_position: int = 0
var _cycle_time: float = 0.0


func _ready() -> void:
	if not launcher:
		push_error("LaunchStation '%s': no launcher assigned." % station_id)
	for action: StringName in [fire_action, prev_action, next_action]:
		if action != &"" and not InputMap.has_action(action):
			push_error("LaunchStation '%s': input action '%s' does not exist." % [station_id, action])
	if has_selection() and launcher:
		_advance_cycle()


func _process(delta: float) -> void:
	if not launcher:
		return

	if has_selection():
		var step_by := int(_is_just_pressed(next_action)) - int(_is_just_pressed(prev_action))
		if _is_just_pressed(next_action) or _is_just_pressed(prev_action):
			choose(step_by if step_by != 0 else 1)
		elif is_chosen:
			_choice_time_left -= delta
			if _choice_time_left <= 0.0:
				go_random()
		else:
			_cycle_time += delta
			if _cycle_time >= cycle_interval:
				_cycle_time = fmod(_cycle_time, maxf(cycle_interval, 0.001))
				_advance_cycle()

	if _is_just_pressed(fire_action) and (stamina == null or stamina.spend()):
		launcher.launch_object(get_launch_scene(), side_offset)
		if is_chosen:
			_choice_time_left = selection_time


## True when this station holds a selection of its own.
func has_selection() -> bool:
	return prev_action != &"" or next_action != &""


## The chosen object's scene; null in Random (or with no selection or an empty catalog).
func get_selected_scene() -> PackedScene:
	return get_launch_scene() if is_chosen else null


## The object a launch fires: the shown one, chosen or flicked to. Null (a random object) for a
## station without a selection.
func get_launch_scene() -> PackedScene:
	if not has_selection() or not launcher:
		return null
	if selected_index < 0 or selected_index >= launcher.get_object_count():
		selected_index = launcher.pick_random_index()
		_show_selection(true)
	return launcher.get_object_scene(selected_index)


## A previous / next press. In Random it stops on the shown object without stepping; once chosen it
## steps by [param by]. Either way the choice lasts [member selection_time] from now.
func choose(by: int) -> void:
	if not launcher or launcher.get_object_count() == 0:
		return
	_choice_time_left = selection_time
	if is_chosen:
		step(by)
		return
	is_chosen = true
	if selected_index < 0 or selected_index >= launcher.get_object_count():
		selected_index = launcher.pick_random_index()
		_show_selection(true)
	if preview:
		preview.pop()
	EventBus.launch_selection_changed.emit(station_id, get_selected_scene())


## Steps the shown object by [param step] through the catalog, wrapping.
func step(by: int) -> void:
	var count := launcher.get_object_count() if launcher else 0
	if by == 0 or count == 0:
		return
	selected_index = wrapi(selected_index + by, 0, count)
	_show_selection(false)
	EventBus.launch_selection_changed.emit(station_id, get_selected_scene())


## Ends a choice: the pedestal goes back to flicking through the objects.
func go_random() -> void:
	if not is_chosen:
		return
	is_chosen = false
	_cycle_time = 0.0
	_advance_cycle()
	EventBus.launch_selection_changed.emit(station_id, null)


## Shows the next object in Random's shuffled order, shuffling a new pass when one ends. A new pass
## never starts on the object just shown.
func _advance_cycle() -> void:
	var count := launcher.get_object_count() if launcher else 0
	if count == 0:
		selected_index = -1
		_show_selection(true)
		return
	if _cycle_position >= _cycle_order.size() or _cycle_order.size() != count:
		_cycle_order.clear()
		for i in count:
			_cycle_order.append(i)
		_cycle_order.shuffle()
		if count > 1 and _cycle_order[0] == selected_index:
			_cycle_order.append(_cycle_order.pop_front())
		_cycle_position = 0
	selected_index = _cycle_order[_cycle_position]
	_cycle_position += 1
	_show_selection(true)


## Shows the shown object on the preview: at once (a flick) when [param instant], else with the
## preview's shrink and pop.
func _show_selection(instant: bool) -> void:
	if not preview:
		return
	var scene := launcher.get_object_scene(selected_index) if launcher and selected_index >= 0 else null
	if instant:
		preview.flick_to(scene)
	else:
		preview.show_object(scene)


func _is_just_pressed(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_just_pressed(action)
