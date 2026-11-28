class_name SculptureGlow
extends MeshInstance3D

## A soft white halo around a whole sculpture, so it reads as one thing and shows from farther away
## (plan 2026-11-27-controls-closeness-toughness-glow). A [SculptureMass] makes one for itself. Each
## frame it fits an ellipsoid around every piece and pulses its opacity slowly. It hides once the
## sculpture is a cloud.

const SHADER := preload("res://assets/shaders/sculpture_glow.gdshader")

@export var color: Color = Color.WHITE
## Opacity at the bottom and the top of the pulse.
@export_range(0.0, 1.0) var min_opacity: float = 0.12
@export_range(0.0, 1.0) var max_opacity: float = 0.2
## Seconds for one full pulse, low to high and back.
@export var pulse_time: float = 6.0
## Room around the pieces: a share of the sculpture's largest half-size, and at least
## [member min_padding] metres.
@export var padding: float = 0.25
@export var min_padding: float = 1.0
## Higher pulls the glow in from its edge.
@export var feather: float = 1.5

var mass: SculptureMass

var _material: ShaderMaterial
var _time: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	mesh = sphere
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"glow_color", Vector3(color.r, color.g, color.b))
	_material.set_shader_parameter(&"feather", feather)
	material_override = _material
	# Each sculpture pulses on its own beat.
	_phase = randf()
	visible = false


func _process(delta: float) -> void:
	_time += delta
	visible = _should_show()
	if not visible:
		return
	_fit()
	_material.set_shader_parameter(&"opacity", get_opacity())


## The opacity now, between [member min_opacity] and [member max_opacity].
func get_opacity() -> float:
	var wave := 0.5 - 0.5 * cos(TAU * (_time / maxf(pulse_time, 0.01) + _phase))
	return lerpf(min_opacity, max_opacity, wave)


## True if [param global_point] is inside the halo's ellipsoid.
func contains(global_point: Vector3) -> bool:
	var local := global_transform.affine_inverse() * global_point
	return local.length() <= 1.0


func _should_show() -> bool:
	return is_instance_valid(mass) and not mass.is_cloud and mass.pieces.size() >= 2


## Fits the ellipsoid around every piece's boxes, in the mass's own frame.
func _fit() -> void:
	var to_mass := mass.global_transform.affine_inverse()
	var bounds := AABB()
	var first := true
	for piece in mass.pieces:
		if not is_instance_valid(piece) or piece.parts == null:
			continue
		for box in piece.get_boxes(piece.parts.get_size()):
			for corner in [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1),
					Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1)]:
				var point: Vector3 = to_mass * (box * corner)
				if first:
					bounds = AABB(point, Vector3.ZERO)
					first = false
				else:
					bounds = bounds.expand(point)
	if first:
		return
	var half := bounds.size * 0.5
	var largest := maxf(half.x, maxf(half.y, half.z))
	var room := maxf(min_padding, largest * padding)
	# An ellipsoid with half-axes √3 × a box's half-size passes through its corners; the floor keeps a
	# flat sculpture from getting a flat halo.
	var axes := Vector3(
		maxf(half.x * sqrt(3.0), largest * 0.5) + room,
		maxf(half.y * sqrt(3.0), largest * 0.5) + room,
		maxf(half.z * sqrt(3.0), largest * 0.5) + room)
	transform = Transform3D(Basis.from_scale(axes), bounds.get_center())
