@tool
class_name ShipInterior
extends Node3D

## The cockpit's interior (plan claude/plans/2026-12-05-ship-interior-plan.md): a spaceship's bridge
## dressed as a hunting lodge, temporary art until a modelled interior exists. Built in code from
## primitives around the camera (which sits at the cockpit's origin, looking down -Z), so it can be
## tuned here and shows in the editor too (the built parts aren't saved). It sits under the
## cockpit's `Interior`, so it leans into turns.
## - A curved dashboard across the bottom of the view: oxblood leather in front with brass studs,
##   walnut on top, and a brass rail along its edge ([member rail], the ship's lockout glow). A
##   lower shelf on the right holds the object pedestal.
## - Three brass-rimmed gauges set into it, with amber glowing readings: launch stamina (left), the
##   round (middle: the clock, clouds made, the next cloud's size and the Zurds' level) and the Threat
##   Level (right, five pips).
## - Slim walnut struts at the corners, a brass plaque, an antler trophy on the console, and a warm
##   lamp over it.

const AMBER := Color(1.0, 0.66, 0.22)
const AMBER_DIM := Color(0.2, 0.11, 0.04)
const WARNING := Color(1.0, 0.22, 0.15)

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

## The brass rail along the dashboard's front edge. The ship's [LaunchStamina] pulses it red while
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
		clock_label.modulate = AMBER
		round_label.text = "free flight"
		return
	clock_label.text = _keeper.call(&"get_clock_text")
	round_label.text = _keeper.call(&"get_round_text")
	var ending: bool = _keeper.call(&"is_ending")
	clock_label.modulate = AMBER.lerp(WARNING, 0.5 + 0.5 * sin(_time * TAU * 1.5)) if ending else AMBER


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

	# The console: leather front, walnut top sloping back, brass rail on the edge. The shelf is lower.
	var front := PackedVector2Array([Vector2(dash_radius, dash_bottom), Vector2(dash_radius, dash_front_height)])
	var top := PackedVector2Array([Vector2(dash_radius, dash_front_height), Vector2(dash_radius + dash_depth, dash_back_height),
			Vector2(dash_radius + dash_depth + 0.1, dash_back_height), Vector2(dash_radius + dash_depth + 0.1, dash_bottom)])
	var shelf_front := PackedVector2Array([Vector2(dash_radius, dash_bottom), Vector2(dash_radius, shelf_height)])
	var shelf_top := PackedVector2Array([Vector2(dash_radius, shelf_height), Vector2(dash_radius + dash_depth + 0.05, shelf_height),
			Vector2(dash_radius + dash_depth + 0.05, dash_back_height), Vector2(dash_radius + dash_depth + 0.1, dash_back_height)])
	for arc: Vector2 in [Vector2(dash_from, shelf_from), Vector2(shelf_to, dash_to)]:
		_add_mesh("Leather", _sweep(front, arc.x, arc.y, _material(&"leather")))
		_add_mesh("Walnut", _sweep(top, arc.x, arc.y, _material(&"walnut")))
		_add_studs(arc.x, arc.y)
	_add_mesh("ShelfLeather", _sweep(shelf_front, shelf_from, shelf_to, _material(&"leather")))
	_add_mesh("ShelfWalnut", _sweep(shelf_top, shelf_from, shelf_to, _material(&"walnut")))
	var cap := PackedVector2Array([Vector2(dash_radius, dash_bottom), Vector2(dash_radius, dash_front_height),
			Vector2(dash_radius + dash_depth, dash_back_height), Vector2(dash_radius + dash_depth + 0.1, dash_back_height),
			Vector2(dash_radius + dash_depth + 0.1, dash_bottom)])
	_add_mesh("CapLeft", _cap(cap, shelf_from, _material(&"walnut")))
	_add_mesh("CapRight", _cap(cap, shelf_to, _material(&"walnut")))

	var rail_mesh := _tube(Vector2(dash_radius - 0.005, dash_front_height + 0.005), 0.013, dash_from, shelf_from, _material(&"brass"))
	_tube(Vector2(dash_radius - 0.005, dash_front_height + 0.005), 0.013, shelf_to, dash_to, _material(&"brass"), rail_mesh)
	_tube(Vector2(dash_radius - 0.005, shelf_height + 0.005), 0.013, shelf_from, shelf_to, _material(&"brass"), rail_mesh)
	if Engine.is_editor_hint():
		# Not on the saved Rail node: the built mesh would be saved into the scene.
		_add_mesh("RailPreview", rail_mesh)
	elif rail:
		rail.mesh = rail_mesh
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_build_stamina_gauge(_add_gauge("StaminaGauge", -27.0, Vector2(0.34, 0.12)))
	_build_round_gauge(_add_gauge("RoundGauge", 0.0, Vector2(0.46, 0.14)))
	_build_threat_gauge(_add_gauge("ThreatGauge", 22.0, Vector2(0.27, 0.12)))
	_build_plaque()
	_build_strut(-1.0)
	_build_strut(1.0)
	_build_antlers()

	# A warm lamp over the console, as in a lodge, so it reads against a dark sky.
	var light := OmniLight3D.new()
	light.name = "Lamp"
	light.light_color = Color(1.0, 0.78, 0.5)
	light.light_energy = 1.5
	light.omni_range = 2.2
	light.omni_attenuation = 0.8
	light.shadow_enabled = false
	light.position = Vector3(0.0, -0.15, -0.45)
	_built.add_child(light)


## A brass-rimmed gauge set into the dashboard at [param angle] degrees, facing the camera, with a
## dark green face [param size] across. Its contents go on the returned node, at z 0 on the face.
func _add_gauge(gauge_name: String, angle: float, size: Vector2) -> Node3D:
	var at := _polar(deg_to_rad(angle), Vector2(dash_radius + dash_depth * 0.45, lerpf(dash_front_height, dash_back_height, 0.45) + 0.075))
	var gauge := Node3D.new()
	gauge.name = gauge_name
	gauge.transform = Transform3D(Basis.looking_at(at, Vector3.UP), at)
	_built.add_child(gauge)
	_add_box(gauge, "Bezel", Vector3(size.x + 0.025, size.y + 0.025, 0.03), Vector3(0.0, 0.0, -0.016), _material(&"brass"))
	_add_box(gauge, "Face", Vector3(size.x, size.y, 0.004), Vector3(0.0, 0.0, -0.002), _material(&"face"))
	var contents := Node3D.new()
	contents.name = "Contents"
	contents.position.z = 0.002
	gauge.add_child(contents)
	return contents


func _build_stamina_gauge(gauge: Node3D) -> void:
	gauge.add_child(_label("Title", "LAUNCH", 28, Vector3(0.0, 0.035, 0.0)))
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


## A brass plate on the leather under the round gauge.
func _build_plaque() -> void:
	var at := _polar(0.0, Vector2(dash_radius - 0.006, dash_front_height - 0.075))
	var plaque := Node3D.new()
	plaque.name = "Plaque"
	plaque.transform = Transform3D(Basis.looking_at(Vector3(at.x, 0.0, at.z), Vector3.UP), at)
	_built.add_child(plaque)
	_add_box(plaque, "Plate", Vector3(0.24, 0.045, 0.006), Vector3.ZERO, _material(&"brass"))
	var text := _label("Text", "ZURD EXPEDITION", 26, Vector3(0.0, 0.0, 0.004))
	text.modulate = Color(0.22, 0.13, 0.05)
	plaque.add_child(text)


## A walnut strut rising from the dashboard's back at one corner ([param side]: -1 left, 1 right),
## leaning in a little, capped in brass.
func _build_strut(side: float) -> void:
	var bottom := _polar(deg_to_rad(64.0 * side), Vector2(dash_radius + dash_depth + 0.04, dash_back_height))
	var top := _polar(deg_to_rad(59.0 * side), Vector2(dash_radius + dash_depth, 0.0))
	var strut := _add_beam("Strut" + ("Right" if side > 0.0 else "Left"), bottom, top, 0.035, _material(&"walnut"))
	_add_box(strut, "Cap", Vector3(0.045, 0.02, 0.045), Vector3(0.0, bottom.distance_to(top) * 0.5, 0.0), _material(&"brass"))


## A pair of antlers on a walnut shield, standing on the console's left end like a trophy.
func _build_antlers() -> void:
	var at := _polar(deg_to_rad(-46.0), Vector2(dash_radius + dash_depth * 0.8, lerpf(dash_front_height, dash_back_height, 0.8) + 0.06))
	var mount := Node3D.new()
	mount.name = "Antlers"
	mount.transform = Transform3D(Basis.looking_at(Vector3(at.x, 0.0, at.z), Vector3.UP), at)
	_built.add_child(mount)
	_add_box(mount, "Shield", Vector3(0.08, 0.1, 0.02), Vector3.ZERO, _material(&"walnut"))
	_add_box(mount, "Rim", Vector3(0.09, 0.11, 0.012), Vector3(0.0, 0.0, -0.008), _material(&"brass"))
	for side: float in [-1.0, 1.0]:
		var base := Vector3(0.018 * side, 0.03, 0.015)
		var bend := base + Vector3(0.05 * side, 0.05, 0.01)
		var tip := bend + Vector3(0.01 * side, 0.07, -0.005)
		_add_beam("Beam", base, bend, 0.01, _material(&"antler"), mount)
		_add_beam("Beam", bend, tip, 0.009, _material(&"antler"), mount)
		for from: Vector3 in [base.lerp(bend, 0.6), bend.lerp(tip, 0.5)]:
			_add_beam("Tine", from, from + Vector3(-0.018 * side, 0.04, 0.01), 0.007, _material(&"antler"), mount)


## Brass studs in two rows on the leather, every few degrees from [param from_deg] to [param to_deg].
func _add_studs(from_deg: float, to_deg: float) -> void:
	var stud := SphereMesh.new()
	stud.radius = 0.008
	stud.height = 0.016
	stud.radial_segments = 8
	stud.rings = 4
	stud.material = _material(&"brass")
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = stud
	var spots: Array[Transform3D] = []
	var step := 5.0
	var angle := from_deg + step * 0.5
	while angle < to_deg:
		for height: float in [dash_front_height - 0.07, dash_front_height - 0.2]:
			if absf(angle) < 8.0 and height > dash_front_height - 0.1:
				continue # the plaque
			spots.append(Transform3D(Basis.IDENTITY, _polar(deg_to_rad(angle), Vector2(dash_radius - 0.002, height))))
		angle += step
	multimesh.instance_count = spots.size()
	for i in spots.size():
		multimesh.set_instance_transform(i, spots[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = "Studs"
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_built.add_child(instance)


func _label(label_name: String, text: String, font_size: int, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.0009
	label.outline_size = 0
	label.modulate = AMBER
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


## A brass tube of [param radius] around the profile point [param centre], swept from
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


func _material(material_name: StringName) -> StandardMaterial3D:
	if _materials.has(material_name):
		return _materials[material_name]
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	match material_name:
		&"walnut":
			material.albedo_color = Color(0.42, 0.24, 0.12)
			material.roughness = 0.5
		&"leather":
			material.albedo_color = Color(0.36, 0.08, 0.06)
			material.roughness = 0.7
		&"brass":
			material.albedo_color = Color(0.8, 0.6, 0.27)
			material.metallic = 0.6
			material.roughness = 0.35
		&"face":
			# Unlit, so the lamp doesn't wash out the readings.
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = Color(0.02, 0.07, 0.04)
		&"antler":
			material.albedo_color = Color(0.86, 0.8, 0.68)
			material.roughness = 0.8
		&"cell_on", &"cell_warning", &"cell_off":
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var colors := {&"cell_on": AMBER, &"cell_warning": WARNING, &"cell_off": AMBER_DIM}
			material.albedo_color = colors[material_name]
	_materials[material_name] = material
	return material
