@tool
class_name ShipInterior
extends Node3D

## The cockpit's interior (plan claude/plans/2026-12-05-ship-interior-plan.md): placeholder
## geometry, grey with a checker and stamped TEMP, until a modelled interior replaces it. Built in
## code from primitives around the camera (which sits at the cockpit's origin, looking down -Z), so
## it can be tuned here and shows in the editor too (the built parts aren't saved). It sits under the
## cockpit's `Interior`, so it leans into turns.
## - A curved dashboard across the bottom of the view, with a rail along its edge ([member rail], the
##   ship's lockout glow). A lower shelf on the right holds the object pedestal.
## - Three gauges set into it: launch stamina (left), the round (middle: the clock, clouds made and
##   the next cloud's size) and the Threat Level (right, five pips; the Zurds' level shows in it).
## - Slim struts at the corners.

const LIT := Color(0.92, 0.92, 0.92)
const UNLIT := Color(0.2, 0.2, 0.2)
const WARNING := Color(1.0, 0.22, 0.15)
const PlaceholderShader := preload("res://assets/shaders/checkerboard.gdshader")

## Where the dashboard runs, in degrees from straight ahead (positive to the right): the main
## console, with the pedestal's lower shelf between [member shelf_from] and [member shelf_to].
@export var dash_from: float = -100.0
@export var dash_to: float = 100.0
@export var shelf_from: float = 36.0
@export var shelf_to: float = 60.0
## Distance from the camera to the dashboard's front face, and how far the top slopes back.
@export var dash_radius: float = 1.0
@export var dash_depth: float = 0.22
## Heights of the front edge, the back edge of the top, the shelf, and the bottom.
@export var dash_front_height: float = -0.63
@export var dash_back_height: float = -0.52
@export var shelf_height: float = -0.7
@export var dash_bottom: float = -1.5
## The bar's segments in the stamina gauge.
@export var stamina_segments: int = 10
## The ship's launch stamina, shown on the left gauge.
@export var stamina: LaunchStamina

## The rail along the dashboard's front edge. The ship's [LaunchStamina] pulses it red while
## launching is locked out.
@onready var rail: MeshInstance3D = $Rail

var clock_label: Label3D
var round_label: Label3D
var stamina_cells: Array[MeshInstance3D] = []
var threat_pips: Array[MeshInstance3D] = []

var _built: Node3D
var _keeper: Node
var _director: Node
var _time: float = 0.0
var _materials: Dictionary = {}


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_update_stamina()
	_update_round()
	_update_threat()


## Lit cells of the stamina bar.
func get_stamina_lit() -> int:
	return stamina_cells.filter(func(cell: MeshInstance3D) -> bool: return cell.material_override != _material(&"cell_off")).size()


## Lit pips of the Threat gauge.
func get_threat_lit() -> int:
	return threat_pips.filter(func(pip: MeshInstance3D) -> bool: return pip.material_override != _material(&"cell_off")).size()


# ==============================================================================
# READINGS
# ==============================================================================

func _update_stamina() -> void:
	if stamina == null or stamina_cells.is_empty():
		return
	var fill := clampf(stamina.display_value / maxf(stamina.max_stamina, 0.001), 0.0, 1.0)
	var lit := ceili(fill * stamina_cells.size() - 0.001)
	var lit_material := _material(&"cell_on")
	if stamina.is_exhausted:
		lit = stamina_cells.size()
		lit_material = _material(&"cell_warning") if stamina.get_lockout_pulse() > 0.5 else _material(&"cell_on")
	for i in stamina_cells.size():
		stamina_cells[i].material_override = lit_material if i < lit else _material(&"cell_off")


func _update_round() -> void:
	if clock_label == null:
		return
	if _keeper == null or not is_instance_valid(_keeper):
		_keeper = get_tree().get_first_node_in_group(&"round_keeper")
	if _keeper == null:
		clock_label.text = "--:--"
		clock_label.modulate = LIT
		round_label.text = "free flight"
		return
	clock_label.text = _keeper.call(&"get_clock_text")
	if _keeper.call(&"shows_cloud_size"):
		round_label.text = "clouds %d  ·  next %d" % [_keeper.get(&"clouds_made"), _keeper.get(&"cloud_size")]
	else:
		round_label.text = "clouds %d" % _keeper.get(&"clouds_made")
	var ending: bool = _keeper.call(&"is_ending")
	clock_label.modulate = LIT.lerp(WARNING, 0.5 + 0.5 * sin(_time * TAU * 1.5)) if ending else LIT


func _update_threat() -> void:
	if threat_pips.is_empty():
		return
	if _director == null or not is_instance_valid(_director):
		_director = get_tree().get_first_node_in_group(&"zurd_director")
	var level: int = _director.call(&"get_threat_level") if _director else 0
	for i in threat_pips.size():
		var on := i < level
		threat_pips[i].material_override = (_material(&"cell_warning") if level >= 4 else _material(&"cell_on")) if on else _material(&"cell_off")


# ==============================================================================
# BUILDING
# ==============================================================================

func _build() -> void:
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	_built.name = "Built"
	add_child(_built)
	stamina_cells.clear()
	threat_pips.clear()

	# The console: a front face and a top sloping back, with the rail on the edge. The shelf is lower.
	var front := PackedVector2Array([Vector2(dash_radius, dash_bottom), Vector2(dash_radius, dash_front_height)])
	var top := PackedVector2Array([Vector2(dash_radius, dash_front_height), Vector2(dash_radius + dash_depth, dash_back_height),
			Vector2(dash_radius + dash_depth + 0.1, dash_back_height), Vector2(dash_radius + dash_depth + 0.1, dash_bottom)])
	var shelf_front := PackedVector2Array([Vector2(dash_radius, dash_bottom), Vector2(dash_radius, shelf_height)])
	var shelf_top := PackedVector2Array([Vector2(dash_radius, shelf_height), Vector2(dash_radius + dash_depth + 0.05, shelf_height),
			Vector2(dash_radius + dash_depth + 0.05, dash_back_height), Vector2(dash_radius + dash_depth + 0.1, dash_back_height)])
	for arc: Vector2 in [Vector2(dash_from, shelf_from), Vector2(shelf_to, dash_to)]:
		_add_mesh("Front", _sweep(front, arc.x, arc.y, _material(&"placeholder")))
		_add_mesh("Top", _sweep(top, arc.x, arc.y, _material(&"placeholder")))
	_add_mesh("ShelfFront", _sweep(shelf_front, shelf_from, shelf_to, _material(&"placeholder")))
	_add_mesh("ShelfTop", _sweep(shelf_top, shelf_from, shelf_to, _material(&"placeholder")))
	var cap := PackedVector2Array([Vector2(dash_radius, dash_bottom), Vector2(dash_radius, dash_front_height),
			Vector2(dash_radius + dash_depth, dash_back_height), Vector2(dash_radius + dash_depth + 0.1, dash_back_height),
			Vector2(dash_radius + dash_depth + 0.1, dash_bottom)])
	_add_mesh("CapLeft", _cap(cap, shelf_from, _material(&"placeholder")))
	_add_mesh("CapRight", _cap(cap, shelf_to, _material(&"placeholder")))

	var rail_mesh := _tube(Vector2(dash_radius - 0.005, dash_front_height + 0.005), 0.013, dash_from, shelf_from, _material(&"rail"))
	_tube(Vector2(dash_radius - 0.005, dash_front_height + 0.005), 0.013, shelf_to, dash_to, _material(&"rail"), rail_mesh)
	_tube(Vector2(dash_radius - 0.005, shelf_height + 0.005), 0.013, shelf_from, shelf_to, _material(&"rail"), rail_mesh)
	if Engine.is_editor_hint():
		# Not on the saved Rail node: the built mesh would be saved into the scene.
		_add_mesh("RailPreview", rail_mesh)
	elif rail:
		rail.mesh = rail_mesh
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_build_stamina_gauge(_add_gauge("StaminaGauge", -27.0, Vector2(0.34, 0.12)))
	_build_round_gauge(_add_gauge("RoundGauge", 0.0, Vector2(0.46, 0.14)))
	_build_threat_gauge(_add_gauge("ThreatGauge", 22.0, Vector2(0.27, 0.12)))
	_build_strut(-1.0)
	_build_strut(1.0)
	_stamp_temp()


## A framed gauge set into the dashboard at [param angle] degrees, facing the camera, with a dark
## face [param size] across. Its contents go on the returned node, at z 0 on the face.
func _add_gauge(gauge_name: String, angle: float, size: Vector2) -> Node3D:
	var at := _polar(deg_to_rad(angle), Vector2(dash_radius + dash_depth * 0.45, lerpf(dash_front_height, dash_back_height, 0.45) + 0.075))
	var gauge := Node3D.new()
	gauge.name = gauge_name
	gauge.transform = Transform3D(Basis.looking_at(at, Vector3.UP), at)
	_built.add_child(gauge)
	_add_box(gauge, "Bezel", Vector3(size.x + 0.025, size.y + 0.025, 0.03), Vector3(0.0, 0.0, -0.016), _material(&"placeholder"))
	_add_box(gauge, "Face", Vector3(size.x, size.y, 0.004), Vector3(0.0, 0.0, -0.002), _material(&"face"))
	var contents := Node3D.new()
	contents.name = "Contents"
	contents.position.z = 0.002
	gauge.add_child(contents)
	return contents


func _build_stamina_gauge(gauge: Node3D) -> void:
	gauge.add_child(_label("Title", "STAMINA", 28, Vector3(0.0, 0.035, 0.0)))
	var width := 0.3
	var gap := 0.006
	var cell := (width - gap * (stamina_segments - 1)) / stamina_segments
	for i in stamina_segments:
		var x := -width * 0.5 + cell * 0.5 + i * (cell + gap)
		stamina_cells.append(_add_box(gauge, "Cell%d" % i, Vector3(cell, 0.035, 0.003), Vector3(x, -0.018, 0.0), _material(&"cell_off")))


func _build_round_gauge(gauge: Node3D) -> void:
	clock_label = _label("Clock", "--:--", 72, Vector3(0.0, 0.02, 0.0))
	gauge.add_child(clock_label)
	round_label = _label("Round", "free flight", 26, Vector3(0.0, -0.045, 0.0))
	gauge.add_child(round_label)


func _build_threat_gauge(gauge: Node3D) -> void:
	gauge.add_child(_label("Title", "THREAT", 28, Vector3(0.0, 0.035, 0.0)))
	for i in 5:
		var pip := MeshInstance3D.new()
		pip.name = "Pip%d" % i
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.016
		mesh.bottom_radius = 0.016
		mesh.height = 0.004
		mesh.radial_segments = 16
		mesh.rings = 0
		pip.mesh = mesh
		pip.rotation.x = PI * 0.5
		pip.position = Vector3(-0.088 + i * 0.044, -0.018, 0.0)
		pip.material_override = _material(&"cell_off")
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gauge.add_child(pip)
		threat_pips.append(pip)


## A slim strut rising from the dashboard's back at one corner ([param side]: -1 left, 1 right),
## leaning in a little.
func _build_strut(side: float) -> void:
	var bottom := _polar(deg_to_rad(64.0 * side), Vector2(dash_radius + dash_depth + 0.04, dash_back_height))
	var top := _polar(deg_to_rad(59.0 * side), Vector2(dash_radius + dash_depth, 0.0))
	_add_beam("Strut" + ("Right" if side > 0.0 else "Left"), bottom, top, 0.035, _material(&"placeholder"))


## "TEMP" stamped along the console's front, to mark it as placeholder art.
func _stamp_temp() -> void:
	var stamps := Node3D.new()
	stamps.name = "TempStamps"
	_built.add_child(stamps)
	for angle: float in [-80.0, -50.0, -15.0, 15.0, 48.0, 75.0]:
		var height := shelf_height if angle > shelf_from and angle < shelf_to else dash_front_height
		var at := _polar(deg_to_rad(angle), Vector2(dash_radius - 0.003, height - 0.07))
		var stamp := _label("Temp", "TEMP", 64, Vector3.ZERO)
		stamp.modulate = Color(0.08, 0.08, 0.08, 0.8)
		stamp.transform = Transform3D(Basis.looking_at(Vector3(at.x, 0.0, at.z), Vector3.UP), at)
		stamps.add_child(stamp)


func _label(label_name: String, text: String, font_size: int, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.0009
	label.outline_size = 0
	label.modulate = LIT
	label.position = at
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label


func _add_mesh(mesh_name: String, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_built.add_child(instance)
	return instance


func _add_box(parent: Node3D, box_name: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = box_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## A square beam [param thickness] across from [param from] to [param to], under [param parent]
## (the built parts by default). Its local Y runs along it.
func _add_beam(beam_name: String, from: Vector3, to: Vector3, thickness: float, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var along := to - from
	var up := along.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up, side.cross(up)).orthonormalized()
	var instance := MeshInstance3D.new()
	instance.name = beam_name
	var box := BoxMesh.new()
	box.size = Vector3(thickness, along.length(), thickness)
	instance.mesh = box
	instance.material_override = material
	instance.transform = Transform3D(basis, (from + to) * 0.5)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else _built).add_child(instance)
	return instance


## A point at [param angle] (radians from straight ahead, positive to the right) and [param at]
## (distance from the camera's vertical axis, height).
static func _polar(angle: float, at: Vector2) -> Vector3:
	return Vector3(sin(angle) * at.x, at.y, -cos(angle) * at.x)


## A surface swept around the camera's vertical axis from [param from_deg] to [param to_deg]: the
## [param profile] points (distance from the axis, height) joined in order. Each face's normal points
## toward the camera's side, and it's drawn from both sides.
func _sweep(profile: PackedVector2Array, from_deg: float, to_deg: float, material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := maxi(ceili(absf(to_deg - from_deg) / 2.5), 1)
	for i in segments:
		var a0 := deg_to_rad(lerpf(from_deg, to_deg, float(i) / segments))
		var a1 := deg_to_rad(lerpf(from_deg, to_deg, float(i + 1) / segments))
		for j in profile.size() - 1:
			_quad(surface, _polar(a0, profile[j]), _polar(a1, profile[j]), _polar(a1, profile[j + 1]), _polar(a0, profile[j + 1]))
	surface.set_material(material)
	return surface.commit()


## The flat end of the console at [param angle_deg]: the [param profile] polygon (convex) filled.
func _cap(profile: PackedVector2Array, angle_deg: float, material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var angle := deg_to_rad(angle_deg)
	var first := _polar(angle, profile[0])
	for j in range(1, profile.size() - 1):
		var b := _polar(angle, profile[j])
		var c := _polar(angle, profile[j + 1])
		var normal := (b - first).cross(c - first).normalized()
		if normal.dot(-(first + b + c) / 3.0) < 0.0:
			normal = -normal
		_triangle(surface, first, b, c, [normal, normal, normal])
	surface.set_material(material)
	return surface.commit()


## A tube of [param radius] around the profile point [param centre], swept from
## [param from_deg] to [param to_deg], added to [param into] (a new mesh by default) as a surface.
func _tube(centre: Vector2, radius: float, from_deg: float, to_deg: float, material: Material, into: ArrayMesh = null) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var segments := maxi(ceili(absf(to_deg - from_deg) / 2.5), 1)
	for i in segments:
		var a0 := deg_to_rad(lerpf(from_deg, to_deg, float(i) / segments))
		var a1 := deg_to_rad(lerpf(from_deg, to_deg, float(i + 1) / segments))
		for k in sides:
			var corners: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var angle := a0 if corner.x == 0 else a1
				var around := TAU * float(k + corner.y) / sides
				var offset := Vector2(cos(around), sin(around)) * radius
				corners.append(_polar(angle, centre + offset))
				normals.append(Vector3(sin(angle) * offset.x, offset.y, -cos(angle) * offset.x).normalized())
			_triangle(surface, corners[0], corners[1], corners[2], [normals[0], normals[1], normals[2]])
			_triangle(surface, corners[0], corners[2], corners[3], [normals[0], normals[2], normals[3]])
	surface.set_material(material)
	return surface.commit(into)


## Two triangles a, b, c and a, c, d, with one normal facing the camera's side, wound so that side is
## the front face.
func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal := (b - a).cross(d - a).normalized()
	if normal.dot(-(a + c) * 0.5) < 0.0:
		normal = -normal
	_triangle(surface, a, b, c, [normal, normal, normal])
	_triangle(surface, a, c, d, [normal, normal, normal])


## One triangle, wound so the side its [param normals] point to is the front face: Godot's front
## faces are clockwise as seen from the front.
func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normals: Array) -> void:
	var points: Array[Vector3] = [a, b, c]
	var facing: Vector3 = normals[0] + normals[1] + normals[2]
	if (b - a).cross(c - a).dot(facing) > 0.0:
		points = [a, c, b]
		normals = [normals[0], normals[2], normals[1]]
	for i in 3:
		surface.set_normal(normals[i])
		surface.add_vertex(points[i])


func _material(material_name: StringName) -> Material:
	if _materials.has(material_name):
		return _materials[material_name]
	var material: Material
	match material_name:
		&"placeholder":
			# A grey checker, the usual look of placeholder geometry.
			var checker := ShaderMaterial.new()
			checker.shader = PlaceholderShader
			checker.set_shader_parameter(&"color_a", Color(0.34, 0.34, 0.36))
			checker.set_shader_parameter(&"color_b", Color(0.42, 0.42, 0.44))
			checker.set_shader_parameter(&"square_size", 0.1)
			checker.set_shader_parameter(&"roughness", 0.8)
			material = checker
		&"rail":
			# Plain, so the ship's lockout glow can copy it.
			var plain := StandardMaterial3D.new()
			plain.albedo_color = Color(0.55, 0.55, 0.57)
			material = plain
		&"face":
			var face := StandardMaterial3D.new()
			face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			face.albedo_color = Color(0.06, 0.06, 0.06)
			material = face
		&"cell_on", &"cell_warning", &"cell_off":
			var cell := StandardMaterial3D.new()
			cell.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var colors := {&"cell_on": LIT, &"cell_warning": WARNING, &"cell_off": UNLIT}
			cell.albedo_color = colors[material_name]
			material = cell
	_materials[material_name] = material
	return material
