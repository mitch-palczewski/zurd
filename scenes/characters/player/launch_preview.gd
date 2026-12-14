class_name LaunchPreview
extends Node3D

## A launch station's selection preview (Launch-Station Design Doc §4): a pedestal that rises out of
## the cockpit floor with a small copy of the selected object turning on top. It only displays; its
## [LaunchStation] calls [method show_object]. Each call retargets from wherever the preview is, so
## transitions never queue.

## Scale of a shrunk object. Not 0: a zero scale gives a basis that can't be inverted.
const MIN_SCALE := 0.01

@export_group("Object")
## Largest dimension of a fitted object copy.
@export var box_size: float = 0.12
## Gap between the disc and the bottom of the object's bounds.
@export var hover_height: float = 0.02
@export_range(0.0, 360.0, 0.1, "degrees") var turn_speed_degrees: float = 60.0

@export_group("Timing")
## Time for the pedestal to rise out of the floor or sink back into it.
@export var rise_time: float = 0.25
## Time for an object to grow from nothing, with a slight overshoot.
@export var pop_time: float = 0.2
## Time for an object to shrink away, on a hide and at the start of a step.
@export var shrink_time: float = 0.12

@export_group("Pedestal")
## How far below its shown position the hidden pedestal sits: its height plus a margin, so it hides
## fully under the floor.
@export var sink_depth: float = 0.14

@export_group("Lock Sign")
## A thin ring around the pedestal's top while the selection is locked (plan 2026-11-27-pedestal-lock).
## A placeholder look.
@export var lock_color: Color = Color(1.0, 0.8, 0.25, 0.6)
## The ring's inner radius and its width.
@export var lock_radius: float = 0.064
@export var lock_width: float = 0.005
## Height of the ring above the pedestal's base: just over the disc's top.
@export var lock_height: float = 0.121
## Time for the ring to fade in or out.
@export var lock_fade_time: float = 0.15

@export_group("Threat")
## While a latched Zurd counts down to eating the shown object (plan 2026-12-13-latch-drains-arsenal), the
## object jiggles like a sculpture nearing a cloud, from [member threat_jiggle_min] to
## [member threat_jiggle_max] as the count runs out, swelling [member threat_jiggle_rate] times a second.
@export var threat_jiggle_min: float = 0.04
@export var threat_jiggle_max: float = 0.2
@export var threat_jiggle_rate: float = 3.0
## How much the jiggle squashes it upright as it swells (as SculptureJiggle's squash).
@export_range(0.0, 1.0) var threat_squash: float = 0.35
## The red pulse, as a bitten object's (SculptureFx): this colour, [member threat_pulse_rate] times a
## second, between [member threat_pulse_min] and full.
@export var threat_color: Color = Color(1.0, 0.0, 0.0, 0.85)
@export var threat_pulse_rate: float = 4.0
@export_range(0.0, 1.0) var threat_pulse_min: float = 0.15

@export_group("Eaten")
## An eaten object floats up [member consume_rise] over [member consume_time], tumbling
## [member consume_tumble_degrees] a second, and shrinks away over the last [member consume_shrink_share].
@export var consume_time: float = 2.5
@export var consume_rise: float = 0.12
@export var consume_tumble_degrees: float = 90.0
@export_range(0.0, 1.0) var consume_shrink_share: float = 0.4

@onready var pedestal: Node3D = $Pedestal
@onready var turntable: Node3D = $Pedestal/Turntable

## The scene the preview ends on; null while it is hidden or hiding.
var _target_scene: PackedScene
## The scene whose copy is on the turntable; null when none is.
var _shown_scene: PackedScene
## One copy per scene shown so far, kept hidden on the turntable when not shown. Null for a scene
## without meshes.
var _copies: Dictionary[PackedScene, Node3D] = {}
var _tween: Tween
var _lock_ring: MeshInstance3D
var _lock_material: StandardMaterial3D
var _lock_tween: Tween
var _locked: bool = false
## The threat now (0 to 1), its clock, and the red overlay on the shown copy while threatened.
var _threat: float = 0.0
var _threat_time: float = 0.0
var _threat_overlay: StandardMaterial3D
var _threat_copy: Node3D
## Eaten copies floating away: {node, overlay, age, axis, start, scale}.
var _consuming: Array[Dictionary] = []


func _ready() -> void:
	# The scene shows the pedestal up, for tuning in the editor; it starts in the floor and rises.
	pedestal.position.y = -sink_depth
	pedestal.visible = false
	turntable.scale = Vector3.ONE * MIN_SCALE
	_build_lock_ring()
	_threat_overlay = _make_overlay()


func _process(delta: float) -> void:
	if pedestal.visible:
		turntable.rotation.y = wrapf(turntable.rotation.y + deg_to_rad(turn_speed_degrees) * delta, -PI, PI)
	_update_threat(delta)
	_update_consuming(delta)


## Shows [param scene] on the pedestal, raising the pedestal first if it is down. Null hides the
## preview: the object shrinks away, then the pedestal sinks into the floor.
func show_object(scene: PackedScene) -> void:
	if scene == _target_scene:
		return
	_target_scene = scene
	_retarget()


## The scene the preview shows (or is turning to); null while it is hidden or hiding.
func get_shown_scene() -> PackedScene:
	return _target_scene


## Shows or hides the lock sign: a thin ring around the pedestal's top, fading in or out.
func set_locked(locked: bool) -> void:
	if locked == _locked:
		return
	_locked = locked
	if _lock_tween:
		_lock_tween.kill()
	_lock_tween = create_tween()
	if locked:
		_lock_ring.visible = true
	var alpha := lock_color.a if locked else 0.0
	var fade := _lock_tween.tween_property(_lock_material, "albedo_color:a", alpha, lock_fade_time)
	fade.set_trans(Tween.TRANS_SINE)
	if not locked:
		_lock_tween.tween_callback(_lock_ring.hide)


## True while the lock sign is on (or fading in).
func is_lock_shown() -> bool:
	return _locked


func _retarget() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	# Each step starts where the one before it ends, and its duration is scaled by how far it has to go.
	var object_scale := turntable.scale.x
	var height := pedestal.position.y

	if _shown_scene != _target_scene:
		if object_scale > MIN_SCALE:
			var shrink := _tween.tween_property(turntable, "scale", Vector3.ONE * MIN_SCALE, shrink_time * object_scale)
			shrink.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			object_scale = MIN_SCALE
		_tween.tween_callback(_swap_copy.bind(_target_scene))

	if _target_scene:
		_tween.tween_callback(pedestal.show)
		if height < 0.0:
			var rise := _tween.tween_property(pedestal, "position:y", 0.0, rise_time * -height / sink_depth)
			rise.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if not is_equal_approx(object_scale, 1.0):
			var pop := _tween.tween_property(turntable, "scale", Vector3.ONE, pop_time * absf(1.0 - object_scale))
			pop.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var sink_duration := rise_time * (height + sink_depth) / sink_depth
		var sink := _tween.tween_property(pedestal, "position:y", -sink_depth, sink_duration)
		sink.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_tween.tween_callback(pedestal.hide)


func _swap_copy(scene: PackedScene) -> void:
	if _shown_scene and _copies[_shown_scene]:
		_copies[_shown_scene].visible = false
	_shown_scene = scene
	if scene == null:
		return
	if not _copies.has(scene):
		_copies[scene] = _build_copy(scene)
	if _copies[scene]:
		_copies[scene].visible = true
	# Rotation 0 shows the model's front (+Z, glTF forward) to the camera.
	turntable.rotation.y = 0.0


## The lock sign: a thin flat ring around the disc, hidden until the selection is locked.
func _build_lock_ring() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = lock_radius
	torus.outer_radius = lock_radius + lock_width
	torus.rings = 48
	torus.ring_segments = 8
	_lock_material = StandardMaterial3D.new()
	_lock_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lock_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lock_material.albedo_color = Color(lock_color, 0.0)
	_lock_ring = MeshInstance3D.new()
	_lock_ring.name = "LockRing"
	_lock_ring.mesh = torus
	_lock_ring.material_override = _lock_material
	_lock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lock_ring.position.y = lock_height
	# Thin enough to lie flat as a ring around the disc.
	_lock_ring.scale = Vector3(1.0, 0.3, 1.0)
	_lock_ring.visible = false
	pedestal.add_child(_lock_ring)


## A visual-only copy of [param scene] ([MeshCopy]), fitted to [member box_size] and standing
## [member hover_height] above the disc, on the turning axis. Null when the scene has no meshes.
func _build_copy(scene: PackedScene) -> Node3D:
	var copy := MeshCopy.build(scene)
	copy.name = copy.name.trim_suffix("Copy") + "Preview"
	var bounds := MeshCopy.get_bounds(copy)
	var longest := bounds.get_longest_axis_size()
	if longest <= 0.0:
		push_warning("LaunchPreview: '%s' has no meshes to show." % scene.resource_path)
		copy.free()
		return null

	var fit := box_size / longest
	copy.scale = Vector3.ONE * fit
	var bottom_center := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	copy.position = Vector3(0.0, hover_height, 0.0) - bottom_center * fit
	copy.visible = false
	turntable.add_child(copy)
	return copy


## How close a latched Zurd is to eating the shown object, 0 (none) to 1 (now): it jiggles more and pulses
## red (plan 2026-12-13-latch-drains-arsenal). 0 puts it back at rest.
func set_threat(amount: float) -> void:
	_threat = clampf(amount, 0.0, 1.0)


func get_threat() -> float:
	return _threat


## The red overlay a threatened object wears (tests).
func get_threat_overlay() -> StandardMaterial3D:
	return _threat_overlay


## The shown object's copy, or null (tests).
func get_shown_copy() -> Node3D:
	return _copies.get(_shown_scene) if _shown_scene else null


## How many eaten copies are still floating away (tests).
func get_consuming_count() -> int:
	return _consuming.size()


## The shown object was eaten: its copy leaves the turntable and floats up, tumbling and pulsing red,
## shrinking away over [member consume_time]; the turntable is free for the next object to pop up at
## once. Several eaten in a row float off together.
func consume() -> void:
	var copy := get_shown_copy()
	if copy == null:
		return
	if copy == _threat_copy:
		_calm(copy)
		_threat_copy = null
	_copies.erase(_shown_scene)
	_shown_scene = null
	var overlay := _make_overlay()
	_set_overlay(copy, overlay)
	copy.reparent(self)
	var axis := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	_consuming.append({
		"node": copy, "overlay": overlay, "age": 0.0, "start": copy.transform,
		"axis": axis.normalized() if axis.length() > 0.01 else Vector3.UP,
	})
	turntable.scale = Vector3.ONE * MIN_SCALE
	_retarget()


func _update_threat(delta: float) -> void:
	var copy := get_shown_copy()
	if _threat_copy and (_threat_copy != copy or _threat <= 0.0):
		_calm(_threat_copy)
		_threat_copy = null
	if _threat <= 0.0 or copy == null:
		_threat_time = 0.0
		return
	if _threat_copy != copy:
		_threat_copy = copy
		copy.set_meta(&"_rest_scale", copy.scale)
		copy.set_meta(&"_rest_position", copy.position)
		_set_overlay(copy, _threat_overlay)
	_threat_time += delta
	var swell := sin(TAU * threat_jiggle_rate * _threat_time) * lerpf(threat_jiggle_min, threat_jiggle_max, _threat)
	var size := Vector3(1.0 + swell, 1.0 + swell * (1.0 - 2.0 * threat_squash), 1.0 + swell)
	var rest_scale: Vector3 = copy.get_meta(&"_rest_scale")
	var rest_position: Vector3 = copy.get_meta(&"_rest_position")
	# Swells around the point it stands on, so it doesn't sink into the disc.
	var foot := Vector3(0.0, hover_height, 0.0)
	copy.scale = rest_scale * size
	copy.position = foot - (foot - rest_position) * size
	_threat_overlay.albedo_color.a = _pulse_alpha(_threat_time)


func _update_consuming(delta: float) -> void:
	for entry: Dictionary in _consuming.duplicate():
		var node := entry.node as Node3D
		entry.age += delta
		var t: float = entry.age / maxf(consume_time, 0.01)
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				# Its overlay comes off first, so the copy never holds the last reference to it: a
				# material freed while its mesh is being freed trips the renderer ("material is null").
				_set_overlay(node, null)
				node.queue_free()
			_consuming.erase(entry)
			continue
		var start: Transform3D = entry.start
		var shrink := 1.0 - smoothstep(1.0 - consume_shrink_share, 1.0, t)
		var turn := Basis(entry.axis as Vector3, deg_to_rad(consume_tumble_degrees) * entry.age)
		var turned := turn * start.basis * Basis.from_scale(Vector3.ONE * maxf(shrink, MIN_SCALE))
		var rise := Vector3.UP * consume_rise * ease(t, 0.5)
		node.transform = Transform3D(turned, start.origin + rise)
		(entry.overlay as StandardMaterial3D).albedo_color.a = _pulse_alpha(entry.age)


## Back to rest: its own size and place, no red.
func _calm(copy: Node3D) -> void:
	if not is_instance_valid(copy):
		return
	if copy.has_meta(&"_rest_scale"):
		copy.scale = copy.get_meta(&"_rest_scale")
		copy.position = copy.get_meta(&"_rest_position")
	_set_overlay(copy, null)


func _pulse_alpha(seconds: float) -> float:
	var pulse := 0.5 + 0.5 * cos(TAU * threat_pulse_rate * seconds)
	return threat_color.a * lerpf(threat_pulse_min, 1.0, pulse)


func _make_overlay() -> StandardMaterial3D:
	var overlay := StandardMaterial3D.new()
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	overlay.albedo_color = threat_color
	return overlay


static func _set_overlay(copy: Node3D, overlay: Material) -> void:
	for mesh in copy.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = overlay
