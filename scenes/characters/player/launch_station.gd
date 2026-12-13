class_name LaunchStation
extends Node

## The ship's launch station (Ship-Controls Design Doc §5.3, Launch-Station Design Doc §3): since
## 2026-12-01 its button is the ship's one launch (plan 2026-12-01-pre-merge-prune). It fires through the
## ship's [LaunchObjectComponent], paying for each launch from the ship's [LaunchStamina].
##
## With previous / next actions it holds the ship's selection, shown at all times on its
## [LaunchPreview] (plan 2026-11-27-pedestal-lock), so what's shown is always what launches:
## - Random (the default): the pedestal shows the next object, rolled at random. A launch fires it, then
##   a new one is rolled.
## - Locked: holding previous or next for [member lock_hold_time] locks in the shown object, and every
##   launch fires it. Holding again unlocks, back to Random (plan 2026-11-28-step-hold-lock). The
##   launch button only launches.
## - Previous / next step from the shown object through the unlocked objects, wrapping, when released (a hold
##   that toggled the lock doesn't step). Unlocked, the stepped-to object fires once and Random carries
##   on; locked, it becomes the locked object.
## - When a cloud unlocks objects (plan 2026-12-12-object-unlocks), it jumps to the first new one, unless
##   locked: then it keeps its object.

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
## Seconds a previous / next button must be held to lock the selection, or to unlock it.
@export var lock_hold_time: float = 0.8

## The shown object: an index among the launcher's catalog objects
## ([method LaunchObjectComponent.get_object_scene]), or -1 when the catalog has none.
var selected_index: int = -1
## True while the selection is locked: launches keep firing the shown object.
var is_locked: bool = false

## The step button being held (1 next, -1 previous, 0 none), how long, and whether this hold already
## toggled the lock (then its release doesn't step).
var _step_held: int = 0
var _step_hold_time: float = 0.0
var _step_hold_used: bool = false
## The scene on the pedestal, kept so an unlock (which shifts the indices) can find it again.
var _shown_scene: PackedScene


func _ready() -> void:
	if not launcher:
		push_error("LaunchStation '%s': no launcher assigned." % station_id)
	for action: StringName in [fire_action, prev_action, next_action]:
		if action != &"" and not InputMap.has_action(action):
			push_error("LaunchStation '%s': input action '%s' does not exist." % [station_id, action])
	EventBus.objects_unlocked.connect(_on_objects_unlocked)
	if has_selection() and launcher:
		selected_index = launcher.pick_random_index()
		_show_selection()


func _process(delta: float) -> void:
	if not launcher:
		return

	if has_selection():
		_update_step_hold(delta)

	# No launching while a Zurd is latched onto the ship (plan 2026-12-12-latch-view, addendum).
	if _is_just_pressed(fire_action) and Zurd.count_latched(get_tree()) == 0 \
			and (stamina == null or stamina.spend()):
		launcher.launch_object(get_launch_scene(), side_offset)
		if has_selection():
			on_launched()


## True when this station holds a selection of its own.
func has_selection() -> bool:
	return prev_action != &"" or next_action != &""


## The shown object's scene: what the next launch fires. Null when there's no selection (a random
## object) or the catalog is empty.
func get_selected_scene() -> PackedScene:
	if not has_selection() or not launcher:
		return null
	if launcher.get_object_count() == 0:
		return null # Everything was eaten (plan 2026-12-13-latch-drains-arsenal).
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


## Locks the selection on the shown object, or unlocks it and rolls a random object.
func toggle_lock() -> void:
	is_locked = not is_locked
	if preview:
		preview.set_locked(is_locked)
	if not is_locked:
		_set_index(launcher.pick_random_index())


func _set_index(index: int) -> void:
	if index == selected_index:
		return
	selected_index = index
	_show_selection()
	EventBus.launch_selection_changed.emit(station_id, get_selected_scene())


## A previous / next button steps when it's released. Held for [member lock_hold_time], it toggles the
## lock instead, once per hold. While one is held, the other is ignored.
func _update_step_hold(delta: float) -> void:
	if _step_held == 0:
		if _is_just_pressed(next_action):
			_step_held = 1
		elif _is_just_pressed(prev_action):
			_step_held = -1
		_step_hold_time = 0.0
		_step_hold_used = false
		return
	if _is_held(next_action if _step_held > 0 else prev_action):
		if not _step_hold_used:
			_step_hold_time += delta
			if _step_hold_time >= lock_hold_time:
				_step_hold_used = true
				toggle_lock()
		return
	if not _step_hold_used:
		step(_step_held)
	_step_held = 0


func _show_selection() -> void:
	var scene := launcher.get_object_scene(selected_index) if launcher and selected_index >= 0 else null
	_shown_scene = scene
	if preview:
		preview.show_object(scene)


## A latched Zurd ([param zurd]) eats the shown object (plan 2026-12-13-latch-drains-arsenal): it floats
## off the pedestal, leaves the arsenal for the run, the lock (if any) comes off and a random object is
## rolled. With nothing left, the run is over ([signal EventBus.arsenal_emptied]). Returns the eaten
## scene, or null when there was nothing to eat.
func drain_shown(zurd: Node3D) -> PackedScene:
	if not has_selection() or not launcher:
		return null
	var scene := get_selected_scene()
	if scene == null or not launcher.remove(scene):
		return null
	if preview:
		preview.consume()
	if is_locked:
		is_locked = false
		if preview:
			preview.set_locked(false)
	selected_index = -2 # Forces the change below.
	_set_index(launcher.pick_random_index() if launcher.get_object_count() > 0 else -1)
	EventBus.object_drained.emit(scene, zurd)
	if launcher.get_object_count() == 0:
		EventBus.arsenal_emptied.emit()
	return scene


## A cloud unlocked [param scenes]: show the first, unless locked; locked, keep the shown object at its
## new index.
func _on_objects_unlocked(scenes: Array) -> void:
	if not has_selection() or not launcher:
		return
	if is_locked or scenes.is_empty():
		selected_index = launcher.find_index(_shown_scene)
		return
	selected_index = -2 # Forces the change below, even onto the same index.
	_set_index(launcher.find_index(scenes[0] as PackedScene))


func _is_just_pressed(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_just_pressed(action)


func _is_held(action: StringName) -> bool:
	return action != &"" and InputMap.has_action(action) and Input.is_action_pressed(action)
