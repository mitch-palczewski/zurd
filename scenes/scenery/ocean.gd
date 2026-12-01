@tool
class_name Ocean
extends Node3D

## Open sea to the horizon in every direction (plan claude/plans/archive/2026-11-26-ocean-world-plan.md).
## Sea level is this node's height; where it sits across (X and Z) doesn't matter.[br]
## Nothing here is infinite: the surface and the floor follow the camera. The surface is one grid,
## evenly spaced near the middle and ever coarser out to [member reach]. It moves to the camera's
## X and Z every frame, snapped to the grid spacing so vertices land on the same spots and don't
## shimmer. ocean.gdshader moves each vertex by the waves at its world position, so the waves stay
## put while the grid moves, and the sea never ends.[br]
## The waves are four Gerstner waves (sharp crests, flat troughs) described only here: this script
## works out their numbers and hands them to the shader with its own clock ([member time]). If
## something ever needs to ride the waves, the same numbers can drive a height lookup here.[br]
## The floor is a flat plane at sea level on the Environment layer, so the ship, Zurds and objects
## stop at mean sea level (the waves are only seen). Jolt's planes are finite (Project Settings,
## physics/jolt_physics_3d/limits/world_boundary_shape_size), so it follows the camera too.[br]
## The surface and floor are made in code and not saved with the scene. In the editor the sea
## follows the editor's camera; there's no floor there. The Graphics autoload sets [member simple].

const GRAVITY := 9.81
## Simple ([member simple]) multiplies the grid spacing by this, and the growth beyond the middle.
const SIMPLE_SPACING := 2.0
const SIMPLE_GROWTH := 1.6
## Shader uniforms this script sets, besides the waves' own (get_wave_parameters).
const SCRIPT_UNIFORMS: Array[String] = ["wave_time", "grid_cells_half", "grid_core_cells", "grid_spacing", "grid_growth", "horizon_distance", "chop_enabled"]

## How the sea looks; each Ocean draws with its own copy, so the file isn't changed by the waves.
@export var material: ShaderMaterial:
	set(value):
		material = value
		_refresh()

@export_group("Waves")
## Metres from the highest crest to the lowest trough, when all four waves line up. Usually the
## waves are a good deal lower than this.
@export_range(0.0, 10.0, 0.1, "or_greater") var wave_height: float = 2.0:
	set(value):
		wave_height = value
		_refresh()
## The four waves' wavelengths, metres from crest to crest. Longer waves are taller and faster.
@export var wavelengths := Vector4(60.0, 37.0, 24.0, 15.0):
	set(value):
		wavelengths = value
		_refresh()
## Direction the swell travels, degrees around the up axis from +X toward +Z.
@export_range(-180.0, 180.0, 1.0) var swell_direction: float = 30.0:
	set(value):
		swell_direction = value
		_refresh()
## Each wave's direction, in degrees off [member swell_direction].
@export var direction_spread := Vector4(0.0, 25.0, -30.0, 12.0):
	set(value):
		direction_spread = value
		_refresh()
## How sharp the crests are: 0 is smooth sine waves, 1 is as sharp as they go without folding over.
@export_range(0.0, 1.0, 0.01) var steepness: float = 0.6:
	set(value):
		steepness = value
		_refresh()
## Speed of the waves, 1 being the speed real waves of these lengths travel at.
@export_range(0.0, 4.0, 0.01) var speed_scale: float = 1.0:
	set(value):
		speed_scale = value
		_refresh()

@export_group("Grid")
## Metres between vertices in the evenly spaced middle (Full; Simple doubles it).
@export_range(0.25, 20.0, 0.25) var grid_spacing: float = 2.0:
	set(value):
		grid_spacing = value
		_refresh()
## Metres across the evenly spaced middle.
@export_range(10.0, 2000.0, 10.0) var core_size: float = 200.0:
	set(value):
		core_size = value
		_refresh()
## How much each cell beyond the middle grows over the one before it.
@export_range(1.005, 1.5, 0.005) var grid_growth: float = 1.05:
	set(value):
		grid_growth = value
		_refresh()
## Metres from the camera to where the sea meets the horizon. Keep it inside the camera's far
## plane (the ship's camera sees 12 km).
@export_range(100.0, 50000.0, 100.0) var reach: float = 11000.0:
	set(value):
		reach = value
		_refresh()
## A cheaper sea for slow computers: a coarser grid and no small chop. Set by the Graphics
## autoload's Ocean setting.
@export var simple := false:
	set(value):
		simple = value
		_refresh()
@export_group("")

## Seconds on the waves' clock.
var time := 0.0

var _surface: MeshInstance3D
var _floor: StaticBody3D
var _surface_material: ShaderMaterial
## The material [member _surface_material] was copied from.
var _material_source: ShaderMaterial
var _plane: PlaneMesh
var _editor_sync_left := 0.0


func _ready() -> void:
	_surface = MeshInstance3D.new()
	_surface.name = "Surface"
	_surface.top_level = true
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plane = PlaneMesh.new()
	_plane.size = Vector2(2.0, 2.0)
	_surface.mesh = _plane
	add_child(_surface, false, Node.INTERNAL_MODE_BACK)
	if not Engine.is_editor_hint():
		_floor = StaticBody3D.new()
		_floor.name = "Floor"
		_floor.top_level = true
		_floor.collision_layer = 1
		_floor.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = WorldBoundaryShape3D.new()
		_floor.add_child(shape)
		add_child(_floor, false, Node.INTERNAL_MODE_BACK)
	_refresh()
	_follow_camera()


func _process(delta: float) -> void:
	time += delta
	if _surface_material:
		_surface_material.set_shader_parameter(&"wave_time", time)
	if Engine.is_editor_hint():
		# Tuning the material in the Inspector shows in the editor within half a second.
		_editor_sync_left -= delta
		if _editor_sync_left <= 0.0:
			_editor_sync_left = 0.5
			_copy_look()
	_follow_camera()


## The sea's surface (made in code).
func get_surface() -> MeshInstance3D:
	return _surface


## The collision floor (made in code; none in the editor).
func get_floor() -> StaticBody3D:
	return _floor


## The material the surface draws with: this Ocean's own copy of [member material].
func get_surface_material() -> ShaderMaterial:
	return _surface_material


## Metres between vertices in the grid's evenly spaced middle, after [member simple].
func get_spacing() -> float:
	return grid_spacing * (SIMPLE_SPACING if simple else 1.0)


## How much each cell beyond the middle grows over the one before, after [member simple].
func get_growth() -> float:
	return 1.0 + (grid_growth - 1.0) * (SIMPLE_GROWTH if simple else 1.0)


## Cells from the grid's middle to its edge that are evenly spaced.
func get_core_cells() -> int:
	return maxi(ceili(core_size * 0.5 / get_spacing()), 1)


## Cells from the grid's middle to its edge: enough that the edge is at least [member reach] away.
func get_cells_half() -> int:
	var spacing := get_spacing()
	var growth := get_growth()
	var core := get_core_cells()
	var beyond := maxf(reach - core * spacing, 0.0)
	return core + ceili(log(1.0 + beyond * log(growth) / spacing) / log(growth))


## Metres from the grid's middle to the vertex [param cell] cells out, as the shader places it.
func get_cell_distance(cell: float) -> float:
	var spacing := get_spacing()
	var core := get_core_cells()
	if cell <= core:
		return cell * spacing
	var growth := get_growth()
	return core * spacing + spacing * (pow(growth, cell - core) - 1.0) / log(growth)


## Where the surface goes for a camera at [param camera_position]: under it at sea level, snapped
## to the grid spacing.
func get_surface_origin(camera_position: Vector3) -> Vector3:
	var spacing := get_spacing()
	return Vector3(snappedf(camera_position.x, spacing), global_position.y, snappedf(camera_position.z, spacing))


## The four waves' numbers as the shader takes them: per wave its direction (x, z), wave number
## and angular speed ("wave_0" to "wave_3"), and amplitudes, steepnesses and wavelengths as
## Vector4s.
func get_wave_parameters() -> Dictionary:
	var lengths := [wavelengths.x, wavelengths.y, wavelengths.z, wavelengths.w].map(func(length: float) -> float: return maxf(length, 0.1))
	var total := 0.0
	for length: float in lengths:
		total += length
	var amplitudes := Vector4.ZERO
	var steepnesses := Vector4.ZERO
	var parameters := {}
	for i in 4:
		var length: float = lengths[i]
		var k := TAU / length
		var angle := deg_to_rad(swell_direction + direction_spread[i])
		parameters["wave_%d" % i] = Vector4(cos(angle), sin(angle), k, sqrt(GRAVITY * k) * speed_scale)
		# Taller waves are longer, as at sea; together they reach half the wave height.
		var amplitude := wave_height * 0.5 * length / total
		amplitudes[i] = amplitude
		# Each wave takes a quarter of the steepness, so all four lined up never fold over.
		steepnesses[i] = steepness / (k * amplitude * 4.0) if amplitude > 0.0 else 0.0
	parameters["wave_amplitude"] = amplitudes
	parameters["wave_steepness"] = steepnesses
	parameters["wave_length"] = Vector4(lengths[0], lengths[1], lengths[2], lengths[3])
	return parameters


func _refresh() -> void:
	if not is_node_ready():
		return
	if material != _material_source:
		_material_source = material
		_surface_material = material.duplicate() as ShaderMaterial if material else null
		_surface.material_override = _surface_material
	var cells := get_cells_half()
	_plane.subdivide_width = cells * 2 - 1
	_plane.subdivide_depth = cells * 2 - 1
	if _surface_material == null:
		return
	var parameters := get_wave_parameters()
	parameters["grid_cells_half"] = float(cells)
	parameters["grid_core_cells"] = float(get_core_cells())
	parameters["grid_spacing"] = get_spacing()
	parameters["grid_growth"] = get_growth()
	parameters["horizon_distance"] = reach
	parameters["chop_enabled"] = not simple
	parameters["wave_time"] = time
	for parameter: String in parameters:
		_surface_material.set_shader_parameter(parameter, parameters[parameter])


## Copies the look (every uniform this script doesn't set) from [member material] to this Ocean's
## copy.
func _copy_look() -> void:
	if material == null or _surface_material == null or material.shader == null:
		return
	var own := get_wave_parameters()
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		var uniform_name: String = uniform["name"]
		if own.has(uniform_name) or uniform_name in SCRIPT_UNIFORMS:
			continue
		_surface_material.set_shader_parameter(uniform_name, material.get_shader_parameter(uniform_name))


func _follow_camera() -> void:
	var camera := _get_camera()
	if camera == null or _surface == null:
		return
	var camera_position := camera.global_position
	var origin := get_surface_origin(camera_position)
	_surface.global_transform = Transform3D(Basis.IDENTITY, origin)
	if _floor:
		_floor.global_transform = Transform3D(Basis.IDENTITY, Vector3(camera_position.x, origin.y, camera_position.z))
	# The shader moves vertices up to the waves and, at the horizon, up to eye level: keep them all
	# in the box the camera checks before drawing.
	var eye_above := maxf(camera_position.y - origin.y, 0.0)
	var extent := get_cell_distance(get_cells_half())
	var box := AABB(Vector3(-extent, -wave_height, -extent), Vector3(extent * 2.0, eye_above + wave_height * 2.0, extent * 2.0))
	if not _surface.custom_aabb.is_equal_approx(box):
		_surface.custom_aabb = box


func _get_camera() -> Camera3D:
	if Engine.is_editor_hint():
		var editor := Engine.get_singleton(&"EditorInterface")
		if editor == null:
			return null
		var viewport: SubViewport = editor.get_editor_viewport_3d(0)
		return viewport.get_camera_3d() if viewport else null
	var viewport := get_viewport()
	return viewport.get_camera_3d() if viewport else null
