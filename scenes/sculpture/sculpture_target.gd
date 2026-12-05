class_name SculptureTarget
extends Node3D

## A target on a sculpture (plan claude/plans/2026-12-03-sculpture-shape-targets-plan.md): a glowing
## ring that always faces the camera, rocking a little like a boat on water. It's a child of the sculpture, so it goes when the sculpture
## does, but placed in world space (top level): the [SculptureShaper] puts it in front of the
## sculpture every frame and decides what counts as a hit. Its [member area], a sphere as wide as
## the ring, notices objects flying into it. The scene is 1 m wide at [member width] 1.

## How wide the ring is, in metres.
var width: float = 1.0
## Where in the sculpture's disc it sits, as the players see it: x right, y up, within a circle of
## radius 1. Rolled when it appears and kept (see [member SculptureShaper.target_spread]).
var spot := Vector2.ZERO
## The sculpture radius it's placed by, eased toward the real one; under 0 until first placed.
var radius: float = -1.0
## The rocking, set by the [SculptureShaper]: the tilt side to side (radians; the pitch toward and
## away is [constant PITCH_SHARE] of it), its period in seconds, and the bob in metres (up and down,
## and half as much side to side with the tilt).
var sway_angle: float = 0.0
var sway_period: float = 3.5
var bob_height: float = 0.0

## The pitch toward and away from the camera, times the roll; and its period, times the roll's, so
## the two drift in and out of step and the rocking never quite repeats.
const PITCH_SHARE := 0.6
const PITCH_PERIOD_SHARE := 1.3
## The torus lies flat around its Y axis; standing it up puts that axis along Z, which faces the camera.
const STAND_UP := Basis(Vector3.RIGHT, PI * 0.5)

var _material: StandardMaterial3D
var _popping := false
## Grows while it pops.
var _swell: float = 1.0
## Seconds into the rocking; starts at a random point so rings don't rock in step.
var _sway_time: float = 0.0

@onready var ring: MeshInstance3D = $Ring
@onready var area: Area3D = $Area


func _ready() -> void:
	top_level = true
	_sway_time = randf() * 100.0
	ring.basis = STAND_UP
	# Each target its own copy, for its colour and its fade when it pops.
	_material = (ring.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	ring.material_override = _material
	face_camera()


func _process(delta: float) -> void:
	_sway_time += delta
	face_camera()
	_sway()


## Rocks the ring (not the hit sphere) off facing the camera: a tilt side to side (a circle rolled
## around its own axis looks the same, so it tilts about the vertical), a smaller pitch, a bob up and
## down twice per rock, and a little drift side to side with the tilt.
func _sway() -> void:
	var period := maxf(sway_period, 0.01)
	var phase := TAU * _sway_time / period
	var tilt := sin(phase) * sway_angle
	var pitch := sin(phase / PITCH_PERIOD_SHARE) * sway_angle * PITCH_SHARE
	ring.basis = Basis(Vector3.UP, tilt) * Basis(Vector3.RIGHT, pitch) * STAND_UP
	# The ring sits inside this node's scale (its width), so the bob is in the ring's own units.
	var bob := Vector3(sin(phase) * 0.5, sin(phase * 2.0), 0.0) * bob_height
	ring.position = bob / maxf(width, 0.001)


## How far the ring is rocked off facing the camera, in radians.
func get_sway() -> float:
	return (ring.basis * Vector3.UP).angle_to(Vector3.BACK)


## Turns the ring to face the camera, at [member width].
func face_camera() -> void:
	var facing := global_basis.orthonormalized()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera:
		var toward := camera.global_position - global_position
		if toward.length_squared() > 0.0001:
			var up := Vector3.UP if absf(toward.normalized().dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
			facing = Basis.looking_at(toward, up)
	global_basis = facing.scaled(Vector3.ONE * maxf(width * _swell, 0.001))


func set_color(color: Color) -> void:
	_material.albedo_color = Color(color, _material.albedo_color.a)


## True once it was hit and is on its way out.
func is_popping() -> bool:
	return _popping


## The hit target swells and fades over [param time], then frees itself. It counts nothing more. A
## [param color] with alpha turns it that colour first (grey when misses hide it).
func pop(time: float, color := Color(0.0, 0.0, 0.0, 0.0)) -> void:
	if _popping:
		return
	if color.a > 0.0:
		set_color(color)
	_popping = true
	area.set_deferred(&"monitoring", false)
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"_swell", 1.8, maxf(time, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_material, ^"albedo_color:a", 0.0, maxf(time, 0.01))
	tween.chain().tween_callback(queue_free)
