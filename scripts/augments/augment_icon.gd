class_name AugmentIcon
extends RefCounted

## The Zurd Augments' placeholder icons (plan 2026-12-15-first-zurd-augments): small 3D shapes built in
## code, each in its augment's colour ([method Toolbox.get_color]), standing up and facing +Z (the camera
## at yaw 0). Shown in the progress overlay's sockets and on the augment card.
##   Hurried Zurd: a lightning bolt. Fly Paper: a glossy blob. Heavy Clouds: an anvil. Disco-Tec: a wing.
##   Deflation: a dotted circle with a small circle inside. Quad Shot: four dots. Grounded Zurd: a ball
##   with a dotted bounce trail over a ground line.

## How thick the flat shapes are, as a share of the icon's radius.
const DEPTH := 0.3

const BOLT: Array[Vector2] = [
	Vector2(0.15, 1.0), Vector2(-0.5, -0.05), Vector2(-0.05, -0.05), Vector2(-0.25, -1.0),
	Vector2(0.5, 0.15), Vector2(0.05, 0.15), Vector2(0.4, 1.0),
]
const ANVIL: Array[Vector2] = [
	Vector2(-0.8, 0.55), Vector2(0.45, 0.55), Vector2(1.0, 0.45), Vector2(0.4, 0.2), Vector2(0.2, 0.15),
	Vector2(0.2, -0.4), Vector2(0.55, -0.55), Vector2(0.55, -0.75), Vector2(-0.7, -0.75),
	Vector2(-0.7, -0.55), Vector2(-0.35, -0.4), Vector2(-0.35, 0.15), Vector2(-0.8, 0.3),
]
const WING: Array[Vector2] = [
	Vector2(-0.8, -0.47), Vector2(-0.6, 0.03), Vector2(-0.2, 0.43), Vector2(0.3, 0.68), Vector2(0.9, 0.73),
	Vector2(0.6, 0.48), Vector2(0.95, 0.38), Vector2(0.55, 0.18), Vector2(0.9, 0.03), Vector2(0.45, -0.12),
	Vector2(0.75, -0.32), Vector2(0.3, -0.37), Vector2(0.5, -0.62), Vector2(0.0, -0.57), Vector2(-0.4, -0.72),
]


## The icon for [param id], fitting a circle of [param radius] across and up, [constant DEPTH] × radius
## thick. Null for an unknown id.
static func build(id: StringName, radius: float) -> Node3D:
	if not Toolbox.IDS.has(id):
		return null
	var model := Node3D.new()
	model.name = "Icon_%s" % id
	var shape := Node3D.new()
	shape.name = "Shape"
	shape.scale = Vector3.ONE * radius
	model.add_child(shape)
	var material := _material(Toolbox.get_color(id), id == Toolbox.HEAVY_CLOUDS)
	match id:
		Toolbox.HURRIED_ZURD:
			shape.add_child(_extrude(BOLT, material))
		Toolbox.FLY_PAPER:
			_sphere(shape, Vector3(0.0, -0.05, 0.0), 0.62, material)
			_sphere(shape, Vector3(-0.45, 0.25, 0.05), 0.38, material)
			_sphere(shape, Vector3(0.42, 0.3, 0.0), 0.34, material)
			_sphere(shape, Vector3(0.3, -0.5, 0.05), 0.3, material)
			_sphere(shape, Vector3(-0.35, -0.55, 0.0), 0.22, material)
			_sphere(shape, Vector3(-0.1, -0.88, 0.0), 0.1, material)
		Toolbox.HEAVY_CLOUDS:
			shape.add_child(_extrude(ANVIL, material))
		Toolbox.DISCO_TEC:
			shape.add_child(_extrude(WING, material))
		Toolbox.DEFLATION:
			var dots := 14
			for i in dots:
				var angle := TAU * i / dots
				_sphere(shape, Vector3(cos(angle), sin(angle), 0.0) * 0.85, 0.09, material)
			var inner := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.32
			disc.bottom_radius = 0.32
			disc.height = DEPTH
			disc.radial_segments = 32
			inner.mesh = disc
			inner.material_override = material
			inner.rotation = Vector3(PI * 0.5, 0.0, 0.0)
			inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shape.add_child(inner)
		Toolbox.QUAD_SHOT:
			for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1)]:
				_sphere(shape, Vector3(corner.x, corner.y, 0.0) * 0.45, 0.3, material)
		Toolbox.GROUNDED_ZURD:
			_sphere(shape, Vector3(0.5, -0.38, 0.0), 0.34, material)
			# The bounce trail: down from the top left to a bounce, then up and over to the ball.
			var trail := _material(Toolbox.get_color(id).lightened(0.35), false)
			for i in 9:
				var t := float(i) / 8.0
				var x := lerpf(-0.9, 0.2, t)
				var y := -0.65 + 1.35 * pow((0.55 - t) / 0.55, 2.0)
				if t > 0.55:
					y = -0.65 + 0.75 * sin((t - 0.55) / 0.45 * 0.85 * PI)
				_sphere(shape, Vector3(x, y, 0.0), 0.06, trail)
			var ground := MeshInstance3D.new()
			var bar := BoxMesh.new()
			bar.size = Vector3(2.0, 0.1, DEPTH)
			ground.mesh = bar
			ground.material_override = _material(Color(0.3, 0.22, 0.15), false)
			ground.position = Vector3(0.0, -0.8, 0.0)
			ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shape.add_child(ground)
	return model


static func _material(color: Color, shiny: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.9 if shiny else 0.15
	material.roughness = 0.15 if shiny else 0.4
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.2
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _sphere(parent: Node3D, at: Vector3, radius: float, material: Material) -> void:
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	ball.mesh = mesh
	ball.material_override = material
	ball.position = at
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ball)


## A flat shape: [param outline] (in the icon's unit circle) pushed out [constant DEPTH] thick, centred
## on z = 0.
static func _extrude(outline: Array[Vector2], material: Material) -> MeshInstance3D:
	var points := PackedVector2Array(outline)
	var front := Geometry2D.triangulate_polygon(points)
	var half := DEPTH * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		var z := half if side == 0 else -half
		st.set_normal(Vector3(0.0, 0.0, 1.0 if side == 0 else -1.0))
		for i in front.size():
			var p := points[front[i]]
			st.add_vertex(Vector3(p.x, p.y, z))
	var count := points.size()
	for i in count:
		var a := points[i]
		var b := points[(i + 1) % count]
		var edge := (b - a).normalized()
		st.set_normal(Vector3(edge.y, -edge.x, 0.0))
		for corner: Vector3 in [Vector3(a.x, a.y, half), Vector3(b.x, b.y, half), Vector3(b.x, b.y, -half),
				Vector3(a.x, a.y, half), Vector3(b.x, b.y, -half), Vector3(a.x, a.y, -half)]:
			st.add_vertex(corner)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh_instance
