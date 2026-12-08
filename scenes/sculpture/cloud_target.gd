extends SculptureTarget

## A cloud target (plan claude/plans/2026-12-06-cloud-targets-plan.md): a [SculptureTarget] whose hit
## turns the sculpture into a cloud. It looks apart from a shape target: its own colour (set by the
## [SculptureShaper]) and [member triangle_count] small triangles around the ring, pointing out and
## slowly turning around it. The triangles sit on the ring, so they rock and pop with it, in its
## colour. No class name: a new one isn't known to game-mode runs until the editor rescans.

## Triangles around the ring.
@export_range(1, 32) var triangle_count: int = 8
## Seconds the triangles take to turn once around the ring.
@export var triangle_spin_period: float = 6.0
## Where each triangle starts and ends, out from the ring's middle, at [member SculptureTarget.width] 1
## (the ring's outer edge is 0.5).
@export var triangle_inner: float = 0.58
@export var triangle_outer: float = 0.72
## Each triangle's base, as wide as this.
@export var triangle_width: float = 0.1

## The triangles: one mesh on the ring, turning about the ring's axis.
var triangles: MeshInstance3D


func _ready() -> void:
	super()
	triangles = MeshInstance3D.new()
	triangles.name = "Triangles"
	triangles.mesh = _make_triangles()
	triangles.material_override = _material
	triangles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.add_child(triangles)


func _process(delta: float) -> void:
	super(delta)
	if triangles and triangle_spin_period > 0.0:
		triangles.rotation.y = wrapf(triangles.rotation.y + TAU * delta / triangle_spin_period, 0.0, TAU)


## Flat triangles in the ring's own plane (the torus lies around its Y axis), each with its base toward
## the ring and its tip pointing out, seen from both sides.
func _make_triangles() -> ArrayMesh:
	var vertices := PackedVector3Array()
	for index in triangle_count:
		var angle := TAU * index / triangle_count
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-out.z, 0.0, out.x) * triangle_width * 0.5
		var base := out * triangle_inner
		var tip := out * triangle_outer
		vertices.append_array([base - across, base + across, tip, base + across, base - across, tip])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
