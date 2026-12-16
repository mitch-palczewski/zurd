class_name ShipHud
extends CanvasLayer

## The ship's minimal HUD (plan 2026-11-26-compass-cloud-marker-and-bank), drawn in code:
## - A compass: a faint lower arc of an ellipse hugging the top of the view, with an "N" riding it.
##   The arc covers north up to 90° to either side. Past that the N stays at the arc's end and fades.
##   North is the direction the ship faced when it spawned.
## - The wanted level: a row of pips in the top left corner (plan 2026-12-12-zurd-wanted-level).
## - Sculpture markers: a small yellow diamond for every sculpture holding an object the player
##   launched. Off screen it sits on the edge of the frame toward the sculpture; on screen it floats
##   just above the sculpture's middle (plan 2026-11-28-detach-grazing-markers-strafe). Closer ones are
##   more see-through.

@export var ship: Node3D
@export var camera: Camera3D

@export_group("Compass")
## Width of the arc, as a share of the screen's width.
@export_range(0.1, 1.0) var arc_width: float = 0.7
## Distance from the top of the screen to the ends of the arc, as a share of the screen's height.
@export var arc_top: float = 0.012
## How far the middle of the arc dips below its ends, as a share of the screen's height.
@export var arc_dip: float = 0.035
## Turn from north (degrees) that takes the N from the middle of the arc to one end.
@export_range(1.0, 180.0) var arc_degrees: float = 90.0
@export var arc_color: Color = Color(1.0, 1.0, 1.0, 0.2)
## Line width in pixels at 1080 lines tall.
@export var arc_line_width: float = 1.5
## A little more opaque than the arc.
@export var north_color: Color = Color(1.0, 1.0, 1.0, 0.6)
## Opacity of the N when north is straight behind.
@export var north_behind_alpha: float = 0.15
## Font size at 1080 lines tall.
@export var north_font_size: int = 20
## Clear space between the N and the arc on each side, in pixels at 1080 lines tall. The arc breaks
## around the N so the line never runs through it.
@export var north_gap: float = 8.0

@export_group("Sculpture Markers")
@export var marker_color: Color = Color(1.0, 0.9, 0.1)
## Diamond size (corner to corner) in pixels at 1080 lines tall.
@export var marker_size: float = 14.0
## Gap between a marker and the screen's edge, in pixels at 1080 lines tall.
@export var marker_margin: float = 14.0
## How far above an on-screen sculpture's middle its marker floats, in pixels at 1080 lines tall.
@export var marker_lift: float = 24.0
## Opacity at [member near_distance] or closer, and at [member far_distance] or farther.
@export var near_alpha: float = 0.2
@export var far_alpha: float = 1.0
@export var near_distance: float = 30.0
@export var far_distance: float = 400.0

@export_group("Wanted Level")
## The wanted level (the Zurds' Threat Level; plan 2026-12-12-zurd-wanted-level) as a row of pips in
## the top left corner, one lit per level. A placeholder look.
@export var pip_color: Color = Color(1.0, 0.25, 0.2, 0.95)
@export var pip_off_color: Color = Color(1.0, 1.0, 1.0, 0.18)
## Pip diameter, gap between pips and the row's distance from the corner, in pixels at 1080 lines tall.
@export var pip_size: float = 14.0
@export var pip_gap: float = 8.0
@export var pip_margin: float = 22.0
## Seconds the newly lit pips pulse after the level rises, and how much bigger they get.
@export var pip_pulse_time: float = 1.2
@export var pip_pulse_grow: float = 0.6

@export_group("Exhaustion")
## While the ship is exhausted, a red vignette pulses with the dashboard's lockout pulse (plan
## 2026-12-13-tuning-batch): this opaque at the corners at the pulse's peak, clear in the middle.
@export_range(0.0, 1.0) var exhausted_screen_alpha: float = 0.4
## Where the red starts and where it's full, as a share of the way from the middle to a corner
## (0.35 and 1.0 until 2026-12-14; lower creeps further into the view).
@export_range(0.0, 1.0) var exhausted_screen_inner: float = 0.2
@export_range(0.0, 1.5) var exhausted_screen_outer: float = 0.85

@export_group("Augment Tint")
## While some Zurd Augments run, the whole screen is washed in their colour, like a classic shooter's
## power-up (plan 2026-12-15-augment-tuning): magenta for Hurried Zurd and Quad Shot, green for Fly Paper;
## the others have none (a clear colour). Drawn over the world, under the exhaustion red and the marks.
@export var hurried_zurd_tint: Color = Color(1.0, 0.125, 0.88)
@export var quad_shot_tint: Color = Color(1.0, 0.125, 0.88)
@export var fly_paper_tint: Color = Color(0.25, 1.0, 0.25)
## How opaque the wash is.
@export_range(0.0, 1.0) var augment_tint_alpha: float = 0.15
## Seconds it takes to fade in as the augment starts and out as it ends.
@export var augment_tint_fade_time: float = 0.3
## Seconds before the end the wash starts to blink, how far it dips (a share of its strength) and blinks a
## second.
@export var augment_warn_time: float = 4.0
@export_range(0.0, 1.0) var augment_blink_low: float = 0.35
@export var augment_blink_rate: float = 3.0

const EXHAUST_VIGNETTE := preload("res://assets/shaders/exhaust_vignette.gdshader")

## The flat direction north points to. Zero until set (from the ship's facing on the first frame).
var north: Vector3 = Vector3.ZERO
var _vignette: ColorRect
var _vignette_material: ShaderMaterial
var _tint: ColorRect
## How far the wash has faded in, 0 to 1, and the colour it shows (kept while it fades out).
var _tint_level: float = 0.0
var _tint_color: Color = Color(0.0, 0.0, 0.0, 0.0)

var _canvas: Control
## The wanted level shown, the level before it last rose, and seconds since it rose.
var wanted_level: int = 0
var _wanted_before: int = 0
var _wanted_rise_time: float = INF
## Markers drawn this frame: [{mass, position, alpha}].
var _markers: Array[Dictionary] = []


func _ready() -> void:
	_tint = ColorRect.new()
	_tint.name = "AugmentTint"
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.visible = false
	add_child(_tint)
	# First, so the pips and markers draw over it.
	_vignette_material = ShaderMaterial.new()
	_vignette_material.shader = EXHAUST_VIGNETTE
	_vignette_material.set_shader_parameter(&"inner", exhausted_screen_inner)
	_vignette_material.set_shader_parameter(&"outer", exhausted_screen_outer)
	_vignette = ColorRect.new()
	_vignette.name = "ExhaustVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.material = _vignette_material
	_vignette.visible = false
	add_child(_vignette)
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	EventBus.threat_level_changed.connect(set_wanted_level)
	add_child(_canvas)


func _process(delta: float) -> void:
	_wanted_rise_time += delta
	if north == Vector3.ZERO and ship:
		set_north(-ship.global_basis.z)
	_update_markers()
	_update_tint(delta)
	_update_vignette()
	_canvas.queue_redraw()


## How strong the red vignette is now, 0 to [member exhausted_screen_alpha]: the ship's lockout pulse
## while it's exhausted, 0 otherwise.
func get_vignette_strength() -> float:
	var player := ship as PlayerShip
	if player == null or player.stamina == null:
		return 0.0
	return exhausted_screen_alpha * player.stamina.get_lockout_pulse()


func _update_vignette() -> void:
	var strength := get_vignette_strength()
	_vignette.visible = strength > 0.0
	_vignette_material.set_shader_parameter(&"strength", strength)


## The wash's colour for [param id], clear for an augment that has none.
func get_augment_tint(id: StringName) -> Color:
	match id:
		Toolbox.HURRIED_ZURD:
			return hurried_zurd_tint
		Toolbox.QUAD_SHOT:
			return quad_shot_tint
		Toolbox.FLY_PAPER:
			return fly_paper_tint
	return Color(0.0, 0.0, 0.0, 0.0)


## The wash's opacity now: 0 with none, up to [member augment_tint_alpha], lower while it blinks.
func get_tint_alpha() -> float:
	return _tint.color.a if _tint and _tint.visible else 0.0


## The wash's colour now (its opacity is [method get_tint_alpha]).
func get_tint_color() -> Color:
	return _tint_color


func _update_tint(delta: float) -> void:
	var active := ZurdAugments.get_active()
	var wanted := get_augment_tint(active)
	var on := wanted.a > 0.0
	if on:
		_tint_color = wanted
	_tint_level = move_toward(_tint_level, 1.0 if on else 0.0, delta / maxf(augment_tint_fade_time, 0.001))
	var blink := 1.0
	var runner := ZurdAugments.get_runner()
	var left := runner.get_time_left() if runner else 0.0
	if on and left <= augment_warn_time:
		var phase := (augment_warn_time - left) * augment_blink_rate * TAU
		blink = lerpf(augment_blink_low, 1.0, 0.5 + 0.5 * cos(phase))
	var alpha := augment_tint_alpha * _tint_level * blink
	_tint.visible = alpha > 0.0
	_tint.color = Color(_tint_color, alpha)


## Points north along [param direction], flattened onto the ground plane.
func set_north(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() > 0.000001:
		north = flat.normalized()


# ==============================================================================
# COMPASS
# ==============================================================================

## Where north is from the ship's facing, in degrees: 0 straight ahead, positive to the left,
## negative to the right, ±180 straight behind.
func get_north_angle() -> float:
	if ship == null or north == Vector3.ZERO:
		return 0.0
	var forward := -ship.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.000001:
		return 0.0
	forward = forward.normalized()
	return rad_to_deg(atan2(forward.cross(north).y, forward.dot(north)))


## Where the N sits along the arc, from -1 (left end) to 1 (right end).
func get_compass_position() -> float:
	return clampf(-get_north_angle() / arc_degrees, -1.0, 1.0)


## The N's opacity: [member north_color]'s alpha within the arc, fading to
## [member north_behind_alpha] as north turns from the arc's end to straight behind.
func get_compass_alpha() -> float:
	var off := absf(get_north_angle())
	if off <= arc_degrees or arc_degrees >= 180.0:
		return north_color.a
	var t := (off - arc_degrees) / (180.0 - arc_degrees)
	return lerpf(north_color.a, north_behind_alpha, clampf(t, 0.0, 1.0))


## The point on the arc at [param t] (-1 left end, 1 right end), in screen pixels.
func get_arc_point(t: float, screen: Vector2) -> Vector2:
	var half_width := screen.x * arc_width * 0.5
	var top := screen.y * arc_top
	var dip := screen.y * arc_dip
	return Vector2(screen.x * 0.5 + t * half_width, top + dip * sqrt(maxf(1.0 - t * t, 0.0)))


## Half the width of the break in the arc around the N, in screen pixels: half the letter plus
## [member north_gap].
func get_north_clearance(screen: Vector2) -> float:
	var ui_scale := screen.y / 1080.0
	var font := ThemeDB.fallback_font
	var size := maxi(int(round(north_font_size * ui_scale)), 8)
	return font.get_string_size("N", HORIZONTAL_ALIGNMENT_CENTER, -1, size).x * 0.5 + north_gap * ui_scale


## The arc as drawn: its pieces either side of the break around the N (one piece when the N is at an
## end, none if the break covers it all).
func get_arc_pieces(screen: Vector2) -> Array[PackedVector2Array]:
	var half_width := screen.x * arc_width * 0.5
	var gap := get_north_clearance(screen) / maxf(half_width, 1.0)
	var north_t := get_compass_position()
	var pieces: Array[PackedVector2Array] = []
	for span in [Vector2(-1.0, north_t - gap), Vector2(north_t + gap, 1.0)]:
		if span.y - span.x <= 0.0:
			continue
		var points := PackedVector2Array()
		var steps := maxi(int(ceil(48.0 * (span.y - span.x) * 0.5)), 2)
		for i in steps + 1:
			points.append(get_arc_point(lerpf(span.x, span.y, float(i) / steps), screen))
		pieces.append(points)
	return pieces


func _draw_compass(screen: Vector2, ui_scale: float) -> void:
	for points in get_arc_pieces(screen):
		_canvas.draw_polyline(points, arc_color, arc_line_width * ui_scale, true)

	var font := ThemeDB.fallback_font
	var size := maxi(int(round(north_font_size * ui_scale)), 8)
	var text_size := font.get_string_size("N", HORIZONTAL_ALIGNMENT_CENTER, -1, size)
	var at := get_arc_point(get_compass_position(), screen)
	var baseline := at + Vector2(-text_size.x * 0.5, font.get_ascent(size) - text_size.y * 0.5)
	_canvas.draw_string(font, baseline, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, size,
		Color(north_color, get_compass_alpha()))


# ==============================================================================
# SCULPTURE MARKERS
# ==============================================================================

## The markers being shown: one {mass, position, alpha, on_screen} per sculpture holding a launched
## object.
func get_markers() -> Array[Dictionary]:
	return _markers


## Marker opacity for a sculpture [param distance] metres away.
func get_marker_alpha(distance: float) -> float:
	var t := inverse_lerp(near_distance, far_distance, distance)
	return lerpf(near_alpha, far_alpha, clampf(t, 0.0, 1.0))


func _update_markers() -> void:
	_markers.clear()
	if camera == null or not camera.is_inside_tree():
		return
	var screen := _canvas.size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var ui_scale := screen.y / 1080.0
	var inset := (marker_margin + marker_size * 0.5) * ui_scale
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if mass == null or mass.is_queued_for_deletion() or mass.is_cloud or not mass.has_launched_object:
			continue
		if mass.pieces.is_empty():
			continue
		var point := mass.get_global_center_of_mass()
		var edge: Variant = _get_edge_point(point, screen, inset)
		var on_screen := edge == null
		var at: Vector2 = camera.unproject_position(point) - Vector2(0.0, marker_lift * ui_scale) if on_screen else edge
		var distance := camera.global_position.distance_to(point)
		_markers.append({"mass": mass, "position": at, "alpha": get_marker_alpha(distance), "on_screen": on_screen})


## The point on the frame's edge (inset by [param inset]) toward [param point], or null when the
## point is on screen.
func _get_edge_point(point: Vector3, screen: Vector2, inset: float) -> Variant:
	var behind := camera.is_position_behind(point)
	var projected := camera.unproject_position(point)
	if not behind and Rect2(Vector2.ZERO, screen).has_point(projected):
		return null

	var center := screen * 0.5
	var direction: Vector2
	if behind:
		# Behind the camera the projection mirrors, so aim by the point's side in camera space.
		var local := camera.global_transform.affine_inverse() * point
		direction = Vector2(local.x, -local.y)
		if direction.length_squared() < 0.000001:
			direction = Vector2.DOWN
	else:
		direction = projected - center
	direction = direction.normalized()

	var half := center - Vector2(inset, inset)
	var reach_x := INF if is_zero_approx(direction.x) else half.x / absf(direction.x)
	var reach_y := INF if is_zero_approx(direction.y) else half.y / absf(direction.y)
	return center + direction * minf(reach_x, reach_y)


func _draw_markers(ui_scale: float) -> void:
	var r := marker_size * 0.5 * ui_scale
	for marker in _markers:
		var at: Vector2 = marker.position
		var points := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
		_canvas.draw_colored_polygon(points, Color(marker_color, marker_color.a * float(marker.alpha)))


func _on_canvas_draw() -> void:
	var screen := _canvas.size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var ui_scale := screen.y / 1080.0
	_draw_compass(screen, ui_scale)
	_draw_markers(ui_scale)
	_draw_wanted(ui_scale)


# ==============================================================================
# WANTED LEVEL
# ==============================================================================

## Shows wanted level [param level]; a rise makes the newly lit pips pulse.
func set_wanted_level(level: int) -> void:
	if level > wanted_level:
		_wanted_before = wanted_level
		_wanted_rise_time = 0.0
	wanted_level = level


## How lit pip [param index] (from 0) is drawn: its radius scale, 1 at rest and bigger while it pulses
## after a rise.
func get_pip_scale(index: int) -> float:
	if index >= wanted_level or index < _wanted_before or _wanted_rise_time >= pip_pulse_time:
		return 1.0
	var t := _wanted_rise_time / maxf(pip_pulse_time, 0.01)
	return 1.0 + pip_pulse_grow * absf(sin(t * TAU * 1.5)) * (1.0 - t)


func _draw_wanted(ui_scale: float) -> void:
	var r := pip_size * 0.5 * ui_scale
	var step := (pip_size + pip_gap) * ui_scale
	var start := Vector2(pip_margin * ui_scale + r, pip_margin * ui_scale + r)
	for i in ZurdThreat.MAX_LEVEL:
		var at := start + Vector2(step * i, 0.0)
		if i < wanted_level:
			_canvas.draw_circle(at, r * get_pip_scale(i), pip_color)
		else:
			_canvas.draw_arc(at, r, 0.0, TAU, 24, pip_off_color, maxf(1.5 * ui_scale, 1.0), true)
