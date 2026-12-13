class_name ProgressOverlay
extends CanvasLayer

## The progress overlay (plans 2026-12-06-progress-screen, 2026-12-08-progress-grid): Select (or Tab),
## action `progress_screen`, pauses the game and shows every cloud made since the game started
## ([code]CloudLog[/code]) as puffy white models in a grid [member columns] across, reading left to
## right, at the top right of the space beside the data card. The turn actions step one cloud (running
## on into the next row), forward / reverse step a row; the selection stops at the ends. The grid stays
## still and shifts a row only when the selection moves past its [member visible_rows] rows. The
## selected cloud turns, grows to [member selected_scale] and wears a soft glow hugging its outline (the
## halo, plan 2026-12-08-form-fitting-halo) that swells at the pause screen's pulse and cycles through
## [member halo_colors]. A data card on the right shows its size and the objects that made it. The game
## behind is frozen as a still and out of focus, exactly as on the pause screen; the world's HUDs are
## hidden. No UI design yet.

const OPEN_ACTION := &"progress_screen"
const LEFT_ACTION := &"ship_turn_left"
const RIGHT_ACTION := &"ship_turn_right"
const UP_ACTION := &"ship_forward"
const DOWN_ACTION := &"ship_reverse"
const PuffsScript := preload("res://scenes/sculpture/cloud_puffs.gd")
const Edges := preload("res://scripts/utils/edge_lines.gd")
const DEFAULT_CLOUD_MATERIAL := preload("res://assets/materials/sculpture_cloud.tres")
## Inspecting (plan 2026-12-08-cloud-inspect) reuses ship actions, read only while the overlay is
## open and the game paused: X / Space inspects, A / E goes back, Y / Shift zooms in, B / Ctrl out.
const INSPECT_ACTION := &"launch_station_fire"
const BACK_ACTION := &"ship_swat_ahead"
const ZOOM_IN_ACTION := &"ship_rise"
const ZOOM_OUT_ACTION := &"ship_sink"
## The triggers slide the view while inspecting, as they strafe the ship in flight (RT left, LT right;
## plan 2026-12-09-inspect-strafe).
const STRAFE_LEFT_ACTION := &"ship_strafe_left"
const STRAFE_RIGHT_ACTION := &"ship_strafe_right"
## Meta on a cloud's model: half its box in its own space (the focus point stays inside it).
const HALF_SIZE_META := &"overlay_half_size"
## Meta on a cloud's model: its own cloud material, its puff and ridge materials, and its puff and
## ridge nodes, for fading it into its own colours while inspected.
const CLOUD_LOOK_META := &"overlay_cloud_look"
const EXTRA_LOOKS_META := &"overlay_extra_looks"
const EXTRAS_META := &"overlay_extras"
## The pulse period when there's no pause screen to take it from.
const DEFAULT_PULSE_PERIOD := 2.5
## The data card's face when there's no pause screen to take it from.
const CARD_FONT := preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")

## Puffs, ridges and their materials come from here, as in the sky (the world's CloudSky).
@export var cloud_sky: CloudSky
## The pause screen: the progress button does nothing while it's open (plan 2026-12-07-pause-screen),
## and the backdrop's blur and the halo's pulse come from it.
@export var pause_screen: PauseScreen
## The unlock card: the progress button does nothing while it is open (plan 2026-12-12-object-unlocks).
@export var unlock_card: UnlockCard
## The game over screen; the progress button does nothing while it's open (plan 2026-12-13-latch-drains-arsenal).
@export var game_over: GameOverScreen
## Clouds across each row.
@export_range(1, 8) var columns: int = 4
## Rows on screen at once.
@export_range(1, 6) var visible_rows: int = 3
## How fast the selected cloud turns (radians per second).
@export var turn_speed: float = 0.6
## How big an unselected cloud is in its slot (1 fills it), leaving room for the selected one to grow.
@export_range(0.3, 1.0) var model_fit: float = 0.67
## The selected cloud's size, times an unselected one's.
@export_range(1.0, 2.0) var selected_scale: float = 1.4
## Seconds to grow to [member selected_scale] or shrink back.
@export var grow_time: float = 0.15
## The data card's width, as a share of the screen's.
@export_range(0.1, 0.5) var card_width: float = 0.26
## Gap around the card and between it and the grid, in pixels.
@export var margin: float = 32.0
## Gap between slots, in pixels.
@export var slot_gap: float = 18.0

@export_group("Halo")
## The halo's colours, blended from one to the next over each pulse: vivid colours of the cloud payoff
## (pool purple, canopy gold, sky blue, the burst's white).
@export var halo_colors: PackedColorArray = [
	Color(0.62, 0.2, 1.0), Color(1.0, 0.78, 0.15), Color(0.25, 0.65, 1.0), Color(1.0, 1.0, 1.0),
]
## How far the glow reaches from the cloud's edge, in pixels on a 1080-pixel-high screen (scaled with
## the screen).
@export_range(0.0, 48.0) var halo_width: float = 14.0
## How much wider the glow gets at the top of its pulse.
@export_range(0.0, 1.0) var halo_swell: float = 0.4
@export var halo_shader: Shader = preload("res://assets/shaders/cloud_glow.gdshader")

@export_group("Inspect")
## Seconds for the selected cloud to drift from its slot to the middle of the screen, or back.
@export var inspect_time: float = 0.7
## How snugly the inspected cloud fills the space beside the card at zoom [member inspect_fit_zoom]:
## its outline, as it faces you when inspected, reaches this share of that space's width or height,
## whichever comes first. Its size at rest is that divided by [member inspect_fit_zoom], so the rest
## size doesn't depend on [member zoom_max] (plan 2026-12-09-inspect-strafe).
@export_range(0.3, 1.0) var inspect_max_fill: float = 0.95
@export var inspect_fit_zoom: float = 1.5
## How fast the stick turns (left / right) and tilts (up / down) the inspected cloud, in radians per second.
@export var inspect_turn_speed: float = 1.8
## Seconds for the turn and tilt to ease up to speed or to a stop.
@export var inspect_turn_ease: float = 0.15
## Zoom limits (Y in, B out, held), how fast it zooms (doublings per second) and the seconds it takes
## to ease up to that speed or to a stop.
@export var zoom_min: float = 0.6
@export var zoom_max: float = 4.0
@export var zoom_speed: float = 1.2
@export var zoom_ease: float = 0.35
## How fast the triggers slide the view along the cloud (plan 2026-12-09-inspect-strafe), in the
## cloud's longest side per second at zoom 1 (slower in the cloud's own space as it zooms in, so it
## looks the same on screen). It eases up and down like the turn.
@export var strafe_speed: float = 0.8
## How dark the screen behind the inspected cloud gets (0 none, 1 black), and the seconds it takes to
## fade in or out, eased like a dimmer switch.
@export_range(0.0, 1.0) var dim_strength: float = 0.55
@export var dim_time: float = 1.5
## The grid's blur at its strongest while inspecting (the blur shader's own settings).
@export var inspect_blur_amount: float = 3.0
@export var inspect_blur_spread: float = 12.0

@export_group("Card")
## The data card is frosted glass (plan 2026-12-08-jiggle-colour-card): the view behind it blurred
## and washed this far toward white, black text on top, rounded corners (pixels on a 1080-pixel-high
## screen, scaled with it) and padding around the text. Its height hugs the text.
@export_range(0.0, 1.0) var card_frost: float = 0.15
@export var card_corner_radius: float = 18.0
@export var card_padding: float = 28.0
@export var card_text_color: Color = Color.BLACK
@export var card_shader: Shader = preload("res://assets/shaders/frosted_card.gdshader")
@export_group("")

var _open: bool = false
var _was_paused: bool = false
var _selected: int = 0
var _first_row: int = 0
## Seconds since it opened, counted while paused, for the halo's pulse and colours.
var _open_time: float = 0.0
## Each cloud's model, built the first time it's shown: { CloudRecord: Node3D }.
var _models: Dictionary = {}
var _hidden_layers: Array[CanvasLayer] = []
var _disabled_3d: bool = false
var _rng := RandomNumberGenerator.new()
var _sphere: SphereMesh

var _backdrop: TextureRect
var _blur: ColorRect
var _grid_area: Control
var _grid: Control
var _glow: ShaderMaterial
var _empty_label: Label
var _card: PanelContainer
var _card_style: StyleBoxFlat
var _card_label: Label
var _slots: Array[SubViewportContainer] = []
## Whether each slot's view is drawn every frame (its cloud turns or changes size).
var _slot_live: Array[bool] = []
var _slot_side: float = 0.0

## Inspecting: whether it's on (or going back), how far the drift is (0 in the grid, 1 in the middle)
## and the dimming (0 to 1, slower), the slot it came from, and the hand-turned yaw, tilt and zoom
## with their eased speeds.
var _inspecting: bool = false
var _inspect_amount: float = 0.0
var _dim_amount: float = 0.0
var _inspect_slot: Control
var _inspect_model: Node3D
var _yaw: float = 0.0
var _tilt: float = 0.0
var _zoom: float = 1.0
var _yaw_speed: float = 0.0
var _tilt_speed: float = 0.0
var _zoom_speed: float = 0.0
## The point of the inspected cloud (in the model's own space) held in the middle of the view: the
## triggers slide it, and the cloud turns, tilts and zooms around it. Its slide speed eases.
var _focus: Vector3 = Vector3.ZERO
var _strafe_speed: float = 0.0
## The inspected cloud's size at rest (zoom 1), worked out from its outline when it's inspected.
var _inspect_rest_size: float = 1.0
var _inspect_view: SubViewportContainer
var _inspect_holder: Node3D
var _inspect_blur: ColorRect
var _dim: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	visible = false
	_build()


func _exit_tree() -> void:
	if _open:
		close()
	for model: Node3D in _models.values():
		if is_instance_valid(model):
			model.free()
	_models.clear()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed(OPEN_ACTION):
		if _open:
			close()
		elif not (pause_screen and pause_screen.is_open()) and not (unlock_card and unlock_card.is_open()) \
				and not (game_over and game_over.is_open()):
			open()
		return
	if not _open:
		return
	_open_time += delta
	if _inspect_model:
		if _inspecting and Input.is_action_just_pressed(BACK_ACTION):
			stop_inspecting()
		_update_inspect(delta)
	else:
		if Input.is_action_just_pressed(INSPECT_ACTION):
			inspect()
		elif Input.is_action_just_pressed(LEFT_ACTION):
			move_selection(-1)
		elif Input.is_action_just_pressed(RIGHT_ACTION):
			move_selection(1)
		elif Input.is_action_just_pressed(UP_ACTION):
			move_row(-1)
		elif Input.is_action_just_pressed(DOWN_ACTION):
			move_row(1)
		var model := _get_model_node(get_selected_record())
		if model and not _inspect_model:
			model.rotate_y(turn_speed * delta)
	_update_dim(delta)
	_update_sizes(delta)
	_update_halo()
	# The text's height settles once it's laid out at the card's width.
	_fit_card()


func is_open() -> bool:
	return _open


## True from the moment a cloud is inspected until the back button is pressed.
func is_inspecting() -> bool:
	return _inspecting


## How far the inspected cloud has drifted: 0 in its slot, 1 in the middle of the screen.
func get_inspect_amount() -> float:
	return _inspect_amount


## The data card's text (tests).
func get_card_label() -> Label:
	return _card_label


## The view the inspected cloud is drawn in, the blur over the grid and the darkening (tests).
func get_inspect_view() -> Control:
	return _inspect_view


func get_inspect_blur() -> ColorRect:
	return _inspect_blur


func get_dim_alpha() -> float:
	return _dim.color.a if _dim.visible else 0.0


func get_inspect_yaw() -> float:
	return _yaw


func get_inspect_tilt() -> float:
	return _tilt


func get_inspect_zoom() -> float:
	return _zoom


## The point of the inspected cloud held in the middle of the view, in the model's own space (tests).
func get_inspect_focus() -> Vector3:
	return _focus


## The inspected cloud's size at rest (zoom 1), worked out when it was inspected (tests).
func get_inspect_rest_size() -> float:
	return _inspect_rest_size


## Takes the selected cloud out of its slot: it drifts and grows to the middle of the screen while the
## grid blurs and the screen behind it darkens (plan 2026-12-08-cloud-inspect).
func inspect() -> void:
	var record := get_selected_record()
	var model := _get_model_node(record)
	var slot := get_slot_for(_selected)
	if not _open or _inspect_model or model == null or slot == null:
		return
	_inspecting = true
	_inspect_model = model
	_inspect_slot = slot
	_inspect_amount = 0.0
	_yaw = model.rotation.y
	_tilt = 0.0
	_zoom = 1.0
	_yaw_speed = 0.0
	_tilt_speed = 0.0
	_zoom_speed = 0.0
	_focus = Vector3.ZERO
	_strafe_speed = 0.0
	model.get_parent().remove_child(model)
	_inspect_holder.add_child(model)
	_inspect_rest_size = _fit_inspect_size(model)
	(slot.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
	_inspect_view.visible = true
	(_inspect_view.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_inspect_blur.visible = true
	_update_inspect(0.0)


## The inspected cloud's size at rest: at full zoom its outline, facing you as it does now, fills
## [member inspect_max_fill] of the space between the screen's left edge and the card (less the margins)
## across or down, whichever it reaches first. Measured from its objects' boxes seen through the inspect
## camera at size 1.
func _fit_inspect_size(model: Node3D) -> float:
	var camera := _inspect_holder.get_parent().get_node(^"Camera") as Camera3D
	model.basis = Basis(Vector3.UP, _yaw)
	var middle := camera.unproject_position(model.global_position)
	var reach := Vector2.ZERO
	for mesh_instance in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_instance as MeshInstance3D
		if mesh.mesh == null or mesh.get_parent() is MeshInstance3D:
			continue
		var box := mesh.get_aabb()
		for corner in 8:
			var at := camera.unproject_position(mesh.global_transform * box.get_endpoint(corner))
			reach.x = maxf(reach.x, absf(at.x - middle.x))
			reach.y = maxf(reach.y, absf(at.y - middle.y))
	var screen := get_viewport().get_visible_rect().size
	var room := Vector2(screen.x * (1.0 - card_width) * 0.5 - margin, screen.y * 0.5 - margin)
	if reach.x <= 0.0 or reach.y <= 0.0 or room.x <= 0.0 or room.y <= 0.0:
		return selected_scale
	var full := inspect_max_fill * minf(room.x / reach.x, room.y / reach.y)
	return full / maxf(inspect_fit_zoom, 0.01)


## Where the inspected cloud settles: the middle of the space between the screen's left edge and the
## data card.
func get_inspect_center() -> Vector2:
	var screen := get_viewport().get_visible_rect().size
	return Vector2(screen.x * (1.0 - card_width) * 0.5, screen.y * 0.5)


## Sends the inspected cloud back: the same drift in reverse, then it's back in its slot.
func stop_inspecting() -> void:
	_inspecting = false
	# The tilt eases back the short way, however many times it went round.
	_tilt = wrapf(_tilt, -PI, PI)


func _update_inspect(delta: float) -> void:
	var target := 1.0 if _inspecting else 0.0
	_inspect_amount = move_toward(_inspect_amount, target, delta / maxf(inspect_time, 0.001))
	if not _inspecting and _inspect_amount <= 0.0:
		_end_inspect()
		return
	var eased := smoothstep(0.0, 1.0, _inspect_amount)
	if _inspecting:
		var ease_rate := inspect_turn_speed / maxf(inspect_turn_ease, 0.001) * delta
		var turn := Input.get_axis(LEFT_ACTION, RIGHT_ACTION)
		var lean := Input.get_axis(UP_ACTION, DOWN_ACTION)
		_yaw_speed = move_toward(_yaw_speed, turn * inspect_turn_speed, ease_rate)
		_tilt_speed = move_toward(_tilt_speed, lean * inspect_turn_speed, ease_rate)
		_yaw += _yaw_speed * delta
		# Up and down tilt it all the way round, as far as the stick is held.
		_tilt += _tilt_speed * delta
		var zoom := Input.get_axis(ZOOM_OUT_ACTION, ZOOM_IN_ACTION)
		_zoom_speed = move_toward(_zoom_speed, zoom * zoom_speed, zoom_speed / maxf(zoom_ease, 0.001) * delta)
		_zoom = clampf(_zoom * pow(2.0, _zoom_speed * delta), zoom_min, zoom_max)
		if _zoom <= zoom_min or _zoom >= zoom_max:
			_zoom_speed = 0.0 if signf(_zoom_speed) == signf(_zoom - 1.0) else _zoom_speed
		# The triggers slide the view along the screen's left-right, as they strafe the ship: the focus
		# point moves the view's way, so the cloud slides the other way on screen. It stays inside the
		# cloud's own box.
		var strafe := Input.get_axis(STRAFE_LEFT_ACTION, STRAFE_RIGHT_ACTION)
		_strafe_speed = move_toward(_strafe_speed, strafe * strafe_speed, strafe_speed / maxf(inspect_turn_ease, 0.001) * delta)
		var turned := Basis(Vector3.RIGHT, _tilt) * Basis(Vector3.UP, _yaw)
		var across := turned.inverse() * Vector3.RIGHT
		var half: Vector3 = _inspect_model.get_meta(HALF_SIZE_META, Vector3.ZERO)
		_focus = _slide_within(_focus.clamp(-half, half), across * _strafe_speed * model_fit / maxf(_zoom, 0.01) * delta, half)
	# Tilt, zoom and the slide ease back to normal with the drift home; the turn is kept.
	var tilt := _tilt * eased
	var zoom_now := lerpf(1.0, _zoom, eased)
	var focus := _focus * eased

	# The view covers the screen; drawn scaled down to the slot's rect, the cloud looks exactly as in
	# its slot, so the swap can't be seen. It grows to full size as the cloud drifts to the middle.
	var screen := get_viewport().get_visible_rect().size
	var slot_rect := _inspect_slot.get_global_rect()
	var start_scale := slot_rect.size.y / maxf(screen.y, 1.0)
	var view_scale := lerpf(start_scale, 1.0, eased)
	_inspect_view.scale = Vector2.ONE * view_scale
	_inspect_view.position = slot_rect.get_center().lerp(get_inspect_center(), eased) - screen * 0.5 * view_scale
	var size := lerpf(selected_scale, _inspect_rest_size, eased) * zoom_now
	# The focus point sits in the middle of the view, so the cloud turns, tilts and zooms around it.
	var look := Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, _yaw) * Basis.from_scale(Vector3.ONE * size)
	_inspect_model.transform = Transform3D(look, -(look * focus))

	var blur := _inspect_blur.material as ShaderMaterial
	blur.set_shader_parameter(&"blur_amount", inspect_blur_amount * eased)
	blur.set_shader_parameter(&"spread", inspect_blur_spread * eased)
	# Its own colours fade in over the drift to the middle and out over the drift back.
	_set_model_colour(_inspect_model, eased)


## [param from] moved by [param step], but stopping where it would leave the box within [param half]
## of the middle: it stops dead at the edge rather than sliding along it.
static func _slide_within(from: Vector3, step: Vector3, half: Vector3) -> Vector3:
	var reach := 1.0
	for axis in 3:
		if step[axis] > 0.0:
			reach = minf(reach, (half[axis] - from[axis]) / step[axis])
		elif step[axis] < 0.0:
			reach = minf(reach, (-half[axis] - from[axis]) / step[axis])
	return from + step * clampf(reach, 0.0, 1.0)


## The cloud is home: back in its slot, turning as before, and the halo comes back.
func _end_inspect() -> void:
	_inspect_amount = 0.0
	_inspecting = false
	var model := _inspect_model
	_inspect_model = null
	_inspect_view.visible = false
	(_inspect_view.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	_inspect_blur.visible = false
	if model and is_instance_valid(model):
		_set_model_colour(model, 0.0)
		model.get_parent().remove_child(model)
		model.transform = Transform3D(Basis(Vector3.UP, _yaw) * Basis.from_scale(Vector3.ONE * _get_target_scale(model)), Vector3.ZERO)
	if _open:
		_refresh()


## Ends an inspection at once (closing the overlay): the cloud goes straight home, the darkening off.
func _reset_inspect() -> void:
	if _inspect_model:
		_inspecting = false
		_end_inspect()
	_dim_amount = 0.0
	_dim.visible = false


## The darkening behind the inspected cloud fades in and out slowly, eased like a dimmer switch.
func _update_dim(delta: float) -> void:
	var target := 1.0 if _inspecting else 0.0
	_dim_amount = move_toward(_dim_amount, target, delta / maxf(dim_time, 0.001))
	_dim.visible = _dim_amount > 0.0
	_dim.color = Color(0.0, 0.0, 0.0, dim_strength * smoothstep(0.0, 1.0, _dim_amount))

## The selected cloud's place in [code]CloudLog.records[/code].
func get_selected() -> int:
	return _selected


func get_selected_record() -> CloudRecord:
	var records := CloudLog.records
	return records[_selected] if _selected >= 0 and _selected < records.size() else null


## The first cloud in view (the top-left slot's).
func get_first_visible() -> int:
	return _first_row * columns


## The slot showing the cloud at [param index], or null when it isn't in view.
func get_slot_for(index: int) -> Control:
	var slot := index - get_first_visible()
	if index < 0 or index >= CloudLog.records.size() or slot < 0 or slot >= _slots.size():
		return null
	return _slots[slot]


## The slot whose cloud glows now (the selected one), or null when none does.
func get_halo_slot() -> Control:
	for slot in _slots:
		if slot.material == _glow:
			return slot
	return null


## How far the glow reaches now, in pixels of the slot's picture.
func get_halo_width() -> float:
	return _glow.get_shader_parameter(&"width")


## The halo's colour now.
func get_halo_color() -> Color:
	return _glow.get_shader_parameter(&"color")


## Pauses the game, hides the world's HUDs, freezes the view as a still out of focus and shows the
## clouds, the top-left one always selected.
func open() -> void:
	if _open:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_hide_huds()
	# Always the top-left cloud, however many there are (2026-12-08).
	_selected = 0
	_first_row = 0
	_open_time = 0.0
	await _freeze_backdrop()
	if not _open:
		return
	visible = true
	_layout()
	_refresh()
	for model: Node3D in _models.values():
		model.scale = Vector3.ONE * _get_target_scale(model)
	_update_halo()


## Hides the overlay, shows the HUDs again and lets the game carry on.
func close() -> void:
	if not _open:
		return
	_reset_inspect()
	_open = false
	visible = false
	_update_halo()
	for slot in _slots:
		_clear_slot(slot)
	if _disabled_3d:
		get_viewport().disable_3d = false
		_disabled_3d = false
	_backdrop.texture = null
	for hud in _hidden_layers:
		if is_instance_valid(hud):
			hud.visible = true
	_hidden_layers.clear()
	get_tree().paused = _was_paused


## Moves the selection by [param step] clouds, running on across rows and stopping at the first and
## last.
func move_selection(step: int) -> void:
	select(_selected + step)


## Moves the selection [param step] rows down (up when negative). A move past the last cloud lands on
## it when it's in a lower row; past the first or last row it does nothing.
func move_row(step: int) -> void:
	var count := CloudLog.records.size()
	if count == 0:
		return
	var target := _selected + step * columns
	if target < 0:
		return
	if target >= count:
		if _row_of(count - 1) <= _row_of(_selected):
			return
		target = count - 1
	select(target)


func select(index: int) -> void:
	var count := CloudLog.records.size()
	if count == 0 or _inspect_model:
		return
	index = clampi(index, 0, count - 1)
	if index == _selected and _open:
		return
	_selected = index
	if _open:
		_refresh()


## The model of [param record], building it the first time (tests read it too).
func get_model(record: CloudRecord) -> Node3D:
	if record == null:
		return null
	if not _models.has(record):
		_models[record] = _build_model(record)
	return _models[record]


func _get_model_node(record: CloudRecord) -> Node3D:
	return _models.get(record) if record and _models.has(record) else null


## Which slot shows which cloud: the slots stay put, and the grid shifts a row only when the selection
## moves past its rows. Slots past the last cloud are left empty.
func _refresh() -> void:
	var count := CloudLog.records.size()
	var row := _row_of(_selected)
	if row < _first_row:
		_first_row = row
	elif row >= _first_row + visible_rows:
		_first_row = row - visible_rows + 1
	_first_row = clampi(_first_row, 0, maxi(_row_of(count - 1) - visible_rows + 1, 0))
	_empty_label.visible = count == 0
	_card.visible = count > 0
	var first := get_first_visible()
	for i in _slots.size():
		var slot := _slots[i]
		var index := first + i
		var record: CloudRecord = CloudLog.records[index] if index < count else null
		slot.visible = record != null
		_show_in_slot(i, record)
	_update_card()


func _show_in_slot(slot_index: int, record: CloudRecord) -> void:
	var slot := _slots[slot_index]
	var viewport := slot.get_child(0) as SubViewport
	var holder := viewport.get_node(^"Holder") as Node3D
	var model := get_model(record)
	for child in holder.get_children():
		if child != model:
			holder.remove_child(child)
	if model and model.get_parent() != holder:
		if model.get_parent():
			model.get_parent().remove_child(model)
		holder.add_child(model)
	# Drawn once now; _update_sizes keeps the turning or resizing ones drawing every frame.
	_slot_live[slot_index] = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Eases each cloud in view toward its size (the selected one bigger), and draws a slot's view every
## frame only while its cloud turns or changes size; once it settles it's drawn one last time.
func _update_sizes(delta: float) -> void:
	var rate := (selected_scale - 1.0) / maxf(grow_time, 0.001) * delta
	var first := get_first_visible()
	for i in _slots.size():
		var model := _get_model_node(CloudLog.records[first + i]) if first + i < CloudLog.records.size() else null
		if model == null or model == _inspect_model:
			continue
		var target := _get_target_scale(model)
		var size := move_toward(model.scale.x, target, rate)
		model.scale = Vector3.ONE * size
		var live := first + i == _selected or not is_equal_approx(size, target)
		if live != _slot_live[i]:
			_slot_live[i] = live
			var viewport := _slots[i].get_child(0) as SubViewport
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE


## The grid row of the cloud or slot at [param index].
func _row_of(index: int) -> int:
	return floori(float(index) / columns)


func _get_target_scale(model: Node3D) -> float:
	return selected_scale if model == _get_model_node(get_selected_record()) else 1.0


## Puts the glow on the selected cloud's slot only, its reach swollen by the pause screen's pulse, in the
## colour of the moment. Its opacity never changes.
func _update_halo() -> void:
	var selected := get_slot_for(_selected)
	if not (_open and selected and selected.visible and _inspect_model == null):
		selected = null
	for slot in _slots:
		var material: Material = _glow if slot == selected else null
		if slot.material != material:
			slot.material = material
	if selected == null:
		return
	var period := pause_screen.pulse_period if pause_screen else DEFAULT_PULSE_PERIOD
	var swell := 1.0 + halo_swell * PauseScreen.get_pulse(_open_time, period)
	var screen_scale := get_viewport().get_visible_rect().size.y / 1080.0
	_glow.set_shader_parameter(&"width", halo_width * screen_scale * swell)
	_glow.set_shader_parameter(&"color", _get_halo_color_at(_open_time / maxf(period, 0.01)))


## The halo's colour [param pulses] pulses in: each pulse blends from one colour to the next.
func _get_halo_color_at(pulses: float) -> Color:
	if halo_colors.is_empty():
		return Color.WHITE
	var count := halo_colors.size()
	var step := int(floorf(pulses))
	var from := halo_colors[posmod(step, count)]
	var to := halo_colors[posmod(step + 1, count)]
	return from.lerp(to, smoothstep(0.0, 1.0, pulses - floorf(pulses)))


func _clear_slot(slot: SubViewportContainer) -> void:
	var holder := slot.get_child(0).get_node(^"Holder") as Node3D
	for child in holder.get_children():
		holder.remove_child(child)


func _update_card() -> void:
	var record := get_selected_record()
	if record == null:
		_card_label.text = ""
		return
	var lines: PackedStringArray = [
		"Cloud %d of %d" % [record.number, CloudLog.records.size()],
		"",
		"Size: %.1f × %.1f × %.1f m" % [record.size.x, record.size.y, record.size.z],
		"Objects: %d" % record.object_count,
		"",
	]
	var names: Array = record.inventory.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		var count_a: int = record.inventory[a]
		var count_b: int = record.inventory[b]
		return count_a > count_b if count_a != count_b else a < b)
	for object_name: String in names:
		lines.append("%s × %d" % [object_name, record.inventory[object_name]])
	_card_label.text = "\n".join(lines)
	_fit_card()


func _hide_huds() -> void:
	_hidden_layers.clear()
	var world := get_parent()
	if world == null:
		return
	for node in world.find_children("*", "CanvasLayer", true, false):
		var hud := node as CanvasLayer
		if hud != self and hud.visible:
			hud.visible = false
			_hidden_layers.append(hud)


## A still of the game (without its HUDs) behind the overlay; the blur on top puts it out of focus.
## Once the still is taken the world isn't drawn any more until the overlay closes. Without a still (a
## headless run), the blur works on the live screen.
func _freeze_backdrop() -> void:
	_backdrop.texture = null
	if DisplayServer.get_name() == "headless":
		return
	# One more frame, drawn without the HUDs, to take the still from.
	await RenderingServer.frame_post_draw
	if not _open:
		return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	_backdrop.texture = ImageTexture.create_from_image(image)
	get_viewport().disable_3d = true
	_disabled_3d = true


## The backdrop's blur, the pause screen's own shader so both look the same (tests).
func get_blur() -> ColorRect:
	return _blur


# ==============================================================================
# Building
# ==============================================================================

func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_backdrop = TextureRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_blur = ColorRect.new()
	_blur.name = "Blur"
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur_material := ShaderMaterial.new()
	blur_material.shader = pause_screen.blur_shader if pause_screen and pause_screen.blur_shader else preload("res://assets/shaders/blur.gdshader")
	_blur.material = blur_material
	root.add_child(_blur)
	_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_grid_area = Control.new()
	_grid_area.name = "GridArea"
	_grid_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_grid_area)

	_grid = Control.new()
	_grid.name = "Grid"
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid_area.add_child(_grid)

	# Put on the selected slot only, so its cloud glows.
	_glow = ShaderMaterial.new()
	_glow.shader = halo_shader

	for i in columns * visible_rows:
		_slots.append(_make_slot(i))
		_slot_live.append(false)

	_empty_label = Label.new()
	_empty_label.name = "Empty"
	_empty_label.text = "No clouds yet"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_font_override(&"font", pause_screen.font if pause_screen and pause_screen.font else CARD_FONT)
	_empty_label.add_theme_font_size_override(&"font_size", 28)
	# White, on its own, in the middle of the screen (2026-12-08).
	root.add_child(_empty_label)
	_empty_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Inspecting (plan 2026-12-08-cloud-inspect): over the grid a blur and a darkening, then the
	# inspected cloud's view; the card is drawn above them all, so it stays sharp.
	_inspect_blur = ColorRect.new()
	_inspect_blur.name = "InspectBlur"
	_inspect_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inspect_blur_material := ShaderMaterial.new()
	inspect_blur_material.shader = blur_material.shader
	_inspect_blur.material = inspect_blur_material
	_inspect_blur.visible = false
	root.add_child(_inspect_blur)
	_inspect_blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = Color(0.0, 0.0, 0.0, 0.0)
	_dim.visible = false
	root.add_child(_dim)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_inspect_view = _make_view_container("Inspect")
	_inspect_view.stretch = false
	_inspect_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_view.visible = false
	root.add_child(_inspect_view)
	var inspect_viewport := _inspect_view.get_child(0) as SubViewport
	inspect_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_inspect_holder = inspect_viewport.get_node(^"Holder") as Node3D

	# Frosted glass (plan 2026-12-08-jiggle-colour-card): the panel's style box draws the shape in
	# opaque white with soft rounded corners, and its shader fills it with the blurred, whitened view
	# behind it. The text, a child, isn't affected by the shader.
	_card = PanelContainer.new()
	_card.name = "Card"
	_card_style = StyleBoxFlat.new()
	_card_style.bg_color = Color.WHITE
	_card_style.anti_aliasing = true
	_card_style.anti_aliasing_size = 1.5
	_card_style.corner_detail = 12
	_card_style.set_content_margin_all(card_padding)
	_card.add_theme_stylebox_override(&"panel", _card_style)
	var frost := ShaderMaterial.new()
	frost.shader = card_shader
	frost.set_shader_parameter(&"frost", card_frost)
	_card.material = frost
	root.add_child(_card)
	_card_label = Label.new()
	_card_label.name = "Text"
	_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	# The pause screen's CRT face (VCR OSD Mono), so the two screens match.
	_card_label.add_theme_font_override(&"font", pause_screen.font if pause_screen and pause_screen.font else CARD_FONT)
	_card_label.add_theme_font_size_override(&"font_size", 22)
	_card_label.add_theme_color_override(&"font_color", card_text_color)
	_card.add_child(_card_label)


func _make_slot(index: int) -> SubViewportContainer:
	var slot := _make_view_container("Slot%d" % index)
	slot.stretch = true
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.mouse_entered.connect(func() -> void:
		if get_first_visible() + index < CloudLog.records.size():
			select(get_first_visible() + index))
	_grid.add_child(slot)
	return slot


## A container with its own 3D view of a cloud: transparent, lit and framed alike for the slots and
## the inspect view, so a cloud looks the same in each. Its model goes under the view's Holder.
func _make_view_container(container_name: String) -> SubViewportContainer:
	var slot := SubViewportContainer.new()
	slot.name = container_name

	var viewport := SubViewport.new()
	viewport.name = "View"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	slot.add_child(viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	environment.ambient_light_energy = 0.6
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var light := DirectionalLight3D.new()
	light.name = "Sun"
	light.light_energy = 1.1
	light.shadow_enabled = false
	viewport.add_child(light)
	light.rotation_degrees = Vector3(-40.0, -35.0, 0.0)

	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = 30.0
	camera.current = true
	viewport.add_child(camera)
	camera.position = Vector3(0.0, 0.35, 2.4)
	camera.look_at_from_position(camera.position, Vector3.ZERO)

	var holder := Node3D.new()
	holder.name = "Holder"
	viewport.add_child(holder)
	return slot


## The card keeps its column's width and hugs its text's height, never past the screen's bottom
## margin (a very long inventory is cut short there).
func _fit_card() -> void:
	var screen := get_viewport().get_visible_rect().size
	var room := screen.y - margin * 2.0
	var font := _card_label.get_theme_font(&"font")
	var line := font.get_height(_card_label.get_theme_font_size(&"font_size")) + _card_label.get_theme_constant(&"line_spacing")
	_card_label.max_lines_visible = maxi(floori((room - card_padding * 2.0) / maxf(line, 1.0)), 1)
	# A container can't be smaller than its contents, so asking for no height gives the text's.
	_card.size = Vector2(screen.x * card_width - margin, 0.0)


## Sizes the card (on the right, hugging its text) and the grid: square slots [member columns] across
## and [member visible_rows] down, as big as fit, at the top right of the space left of the card.
func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var card_left := screen.x * (1.0 - card_width)
	_card.position = Vector2(card_left, margin)
	_card_style.set_corner_radius_all(roundi(card_corner_radius * screen.y / 1080.0))
	_fit_card()
	_grid_area.position = Vector2(margin, margin)
	_grid_area.size = Vector2(card_left - margin * 2.0, screen.y - margin * 2.0)
	var across := (_grid_area.size.x - slot_gap * (columns - 1)) / columns
	var down := (_grid_area.size.y - slot_gap * (visible_rows - 1)) / visible_rows
	_slot_side = maxf(minf(across, down), 1.0)
	var pitch := _slot_side + slot_gap
	var grid_size := Vector2(pitch * columns - slot_gap, pitch * visible_rows - slot_gap)
	_grid.size = grid_size
	_grid.position = Vector2(_grid_area.size.x - grid_size.x, 0.0)
	for i in _slots.size():
		var slot := _slots[i]
		slot.position = Vector2(i % columns, _row_of(i)) * pitch
		slot.size = Vector2(_slot_side, _slot_side)
	# The inspect view is drawn screen-sized and scaled down to a slot while it drifts.
	(_inspect_view.get_child(0) as SubViewport).size = Vector2i(maxi(int(screen.x), 1), maxi(int(screen.y), 1))
	_inspect_view.size = screen


## A cloud's model: its objects in the cloud look with their puffs and ridges as in the sky, centred,
## scaled so its longest side is [member model_fit] (every cloud fills its slot alike, with room for the
## selected one to grow; the card gives the real size).
func _build_model(record: CloudRecord) -> Node3D:
	var model := Node3D.new()
	model.name = "Cloud%d" % record.number
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	model.add_child(pivot)
	var bounds := record.get_bounds()
	var longest := bounds.get_longest_axis_size()
	var fit := model_fit / longest if longest > 0.0 else model_fit
	pivot.scale = Vector3.ONE * fit
	model.set_meta(HALF_SIZE_META, bounds.size * fit * 0.5)
	pivot.position = -bounds.get_center() * fit

	var base := record.cloud_material if record.cloud_material else DEFAULT_CLOUD_MATERIAL
	var material := base.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"cloud_middle_y", 0.0)
	material.set_shader_parameter(&"cloud_radius", 0.5)
	material.set_shader_parameter(&"burst", 0.0)
	material.set_shader_parameter(&"own_colour", 0.0)
	model.set_meta(CLOUD_LOOK_META, material)
	# Its own copies of the puff and ridge looks, so it can fade them out alone while inspected.
	var puff_material: ShaderMaterial = null
	var ridge_material: ShaderMaterial = null
	if cloud_sky and cloud_sky.puff_material:
		puff_material = cloud_sky.puff_material.duplicate() as ShaderMaterial
	if cloud_sky and cloud_sky.ridge_material:
		ridge_material = cloud_sky.ridge_material.duplicate() as ShaderMaterial
	model.set_meta(EXTRA_LOOKS_META, [puff_material, ridge_material])
	var extras: Array[Node3D] = []

	for entry in record.meshes:
		var mesh: Mesh = entry["mesh"]
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.mesh = mesh
		mesh_instance.transform = entry["transform"]
		mesh_instance.material_override = material
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mesh_instance)
		# Its own colour and surface, shown when inspected (plan 2026-12-08-jiggle-colour-card).
		var own := entry.get("material") as BaseMaterial3D
		if own:
			mesh_instance.set_instance_shader_parameter(&"base_tint", own.albedo_color)
			mesh_instance.set_instance_shader_parameter(&"base_roughness", own.roughness)
			mesh_instance.set_instance_shader_parameter(&"base_metallic", own.metallic)
		if puff_material and cloud_sky.puffs_per_object > 0:
			var puffs := PuffsScript.new()
			puffs.name = "CloudPuffs"
			mesh_instance.add_child(puffs)
			puffs.build(_get_puff_table(mesh), cloud_sky.puffs_per_object, cloud_sky.puff_size, _get_sphere(), puff_material, _rng)
			extras.append(puffs)
		if ridge_material:
			var ridges := MeshInstance3D.new()
			ridges.name = "CloudRidges"
			ridges.mesh = cloud_sky.get_ridge_mesh(mesh)
			ridges.material_override = ridge_material
			ridges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ridges.extra_cull_margin = 1.0
			mesh_instance.add_child(ridges)
			extras.append(ridges)
	model.set_meta(EXTRAS_META, extras)
	return model


## Fades [param model] between the white cloud (0) and its objects in their own colours (1), its puffs
## and ridges fading out the other way and hidden once gone.
func _set_model_colour(model: Node3D, amount: float) -> void:
	if model == null or not model.has_meta(CLOUD_LOOK_META):
		return
	(model.get_meta(CLOUD_LOOK_META) as ShaderMaterial).set_shader_parameter(&"own_colour", amount)
	for look: ShaderMaterial in model.get_meta(EXTRA_LOOKS_META):
		if look:
			look.set_shader_parameter(&"opacity", 1.0 - amount)
	for extra: Node3D in model.get_meta(EXTRAS_META):
		extra.visible = amount < 1.0


## How far [param model] shows its own colours: 0 the white cloud, 1 fully in colour (tests).
func get_model_colour(model: Node3D) -> float:
	if model == null or not model.has_meta(CLOUD_LOOK_META):
		return 0.0
	return (model.get_meta(CLOUD_LOOK_META) as ShaderMaterial).get_shader_parameter(&"own_colour")


## The data card's panel (tests).
func get_card() -> PanelContainer:
	return _card


## A model's puff surface table, the one the sky worked out when it can (kept on the mesh), else
## worked out now and kept.
func _get_puff_table(mesh: Mesh) -> Dictionary:
	if not mesh.has_meta(CloudSky.PUFF_TABLE_META):
		mesh.set_meta(CloudSky.PUFF_TABLE_META, PuffsScript.make_surface_table(Edges.get_surfaces(mesh)))
	return mesh.get_meta(CloudSky.PUFF_TABLE_META)


func _get_blank_texture() -> ImageTexture:
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _get_sphere() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 10
		_sphere.rings = 5
	return _sphere
