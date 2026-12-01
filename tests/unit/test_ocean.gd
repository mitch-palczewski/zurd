extends "res://tests/test_case.gd"

## The ocean (ocean world plan): the sea follows the camera snapped to its grid, its grid reaches the
## horizon, the floor is a plane on the Environment layer under the camera, the waves are handed to
## the shader from the script, and the Graphics Ocean setting makes it Simple. How it looks is
## checked by eye, not here.

const OCEAN_SCENE := "res://scenes/scenery/ocean.tscn"
const SEA_LEVEL := -3.0

var _config := ""
var _run_config := ""
var _nodes: Array[Node] = []


func before_each() -> void:
	_run_config = Graphics.config_path
	_config = temp_path("graphics_ocean_test.json")
	DirAccess.remove_absolute(_config)
	Graphics.set_config_path(_config)


func after_each() -> void:
	for node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()
	Graphics.set_config_path(_run_config)
	DirAccess.remove_absolute(_config)


func _add_ocean(camera_position: Vector3) -> Array:
	var camera := Camera3D.new()
	camera.far = 12000.0
	Engine.get_main_loop().root.add_child(camera)
	_nodes.append(camera)
	camera.global_position = camera_position
	camera.make_current()
	var ocean := (load(OCEAN_SCENE) as PackedScene).instantiate() as Ocean
	Engine.get_main_loop().root.add_child(ocean)
	_nodes.append(ocean)
	ocean.global_position = Vector3(0.0, SEA_LEVEL, 0.0)
	await wait_frames(2)
	return [ocean, camera]


func test_the_sea_follows_the_camera_snapped_to_its_grid() -> void:
	var made := await _add_ocean(Vector3(50000.7, 30.0, -1234.3))
	var ocean: Ocean = made[0]
	var camera: Camera3D = made[1]
	var surface := ocean.get_surface()
	var spacing := ocean.get_spacing()
	check_near(surface.global_position.y, SEA_LEVEL, 0.001, "the surface is at sea level")
	check_near(Vector2(surface.global_position.x, surface.global_position.z), Vector2(camera.global_position.x, camera.global_position.z), spacing * 0.5 + 0.001, "the surface is under the camera, 50 km out")
	for value in [surface.global_position.x, surface.global_position.z]:
		check_near(fposmod(value + spacing * 0.5, spacing), spacing * 0.5, 0.001, "snapped to the grid spacing")

	camera.global_position = Vector3(-800.2, 400.0, 3.1)
	await wait_frames(1)
	check_near(surface.global_position, ocean.get_surface_origin(camera.global_position), 0.001, "it follows the camera as it moves")
	check(surface.custom_aabb.end.y >= camera.global_position.y - SEA_LEVEL, "the box it's drawn in reaches up to eye level, where the horizon bends to")


func test_the_floor_is_a_plane_under_the_camera() -> void:
	var made := await _add_ocean(Vector3(2500.0, 30.0, -7000.0))
	var ocean: Ocean = made[0]
	var camera: Camera3D = made[1]
	var floor := ocean.get_floor()
	if not check(floor != null, "the sea has a floor in the game"):
		return
	check_equal(floor.collision_layer, 1, "on the Environment layer only")
	var shapes := floor.find_children("*", "CollisionShape3D", false, false)
	check(shapes.size() == 1 and (shapes[0] as CollisionShape3D).shape is WorldBoundaryShape3D, "one plane")
	check_near(floor.global_position, Vector3(camera.global_position.x, SEA_LEVEL, camera.global_position.z), 0.001, "at mean sea level, right under the camera (Jolt's planes are finite)")
	check(floor.global_basis.is_equal_approx(Basis.IDENTITY), "level")


func test_the_grid_reaches_the_horizon() -> void:
	var ocean := (load(OCEAN_SCENE) as PackedScene).instantiate() as Ocean
	_nodes.append(ocean)
	for simple in [false, true]:
		ocean.simple = simple
		var spacing := ocean.get_spacing()
		var core := ocean.get_core_cells()
		var cells := ocean.get_cells_half()
		check(ocean.get_cell_distance(cells) >= ocean.reach, "the grid's edge is at least the reach away (simple %s)" % simple)
		check(ocean.get_cell_distance(cells - 1) < ocean.reach, "with no cells to spare")
		check_near(ocean.get_cell_distance(core), core * spacing, 0.001, "the middle is evenly spaced")
		check(ocean.get_cell_distance(core + 2) - ocean.get_cell_distance(core + 1) > spacing, "cells beyond the middle grow")
	ocean.simple = false
	var full_cells := ocean.get_cells_half()
	ocean.simple = true
	check(ocean.get_cells_half() < full_cells, "Simple has fewer cells")


func test_the_waves_are_handed_to_the_shader() -> void:
	var made := await _add_ocean(Vector3(0.0, 30.0, 0.0))
	var ocean: Ocean = made[0]
	var copy := ocean.get_surface_material()
	if not check(copy != null and copy != ocean.material, "the surface draws with the Ocean's own copy of the material"):
		return
	check(ocean.get_surface().material_override == copy, "on the surface")
	var waves := ocean.get_wave_parameters()
	for parameter: String in waves:
		check_near(copy.get_shader_parameter(parameter), waves[parameter], 0.0001, "%s matches the script" % parameter)

	var amplitudes: Vector4 = waves["wave_amplitude"]
	check_near(amplitudes.x + amplitudes.y + amplitudes.z + amplitudes.w, ocean.wave_height * 0.5, 0.0001, "the waves together reach half the wave height")
	var steepnesses: Vector4 = waves["wave_steepness"]
	var sharpest := 0.0
	for i in 4:
		var wave: Vector4 = waves["wave_%d" % i]
		sharpest += steepnesses[i] * wave.z * amplitudes[i]
		check_near(Vector2(wave.x, wave.y).length(), 1.0, 0.0001, "wave %d has a direction" % i)
	check_near(sharpest, ocean.steepness, 0.0001, "lined up, the crests are as sharp as the steepness (never folding over below 1)")

	ocean.wave_height = 4.0
	check_near(copy.get_shader_parameter("wave_amplitude"), ocean.get_wave_parameters()["wave_amplitude"], 0.0001, "changing a wave setting reaches the shader at once")
	var before: float = copy.get_shader_parameter("wave_time")
	await wait_frames(3)
	check(copy.get_shader_parameter("wave_time") > before, "the waves' clock runs")
	check(ocean.material.get_shader_parameter("wave_time") == null or is_zero_approx(ocean.material.get_shader_parameter("wave_time")), "the material file is left alone")


func test_simple_ocean_setting() -> void:
	var made := await _add_ocean(Vector3(0.0, 30.0, 0.0))
	var ocean: Ocean = made[0]
	Graphics.set_preset(Graphics.HIGH)
	check(not ocean.simple, "High draws the full sea")
	check(ocean.get_surface_material().get_shader_parameter("chop_enabled"), "with chop")
	var full_cells := ocean.get_cells_half()
	Graphics.set_preset(Graphics.LOW)
	check(ocean.simple, "Low draws the simple sea")
	check(not ocean.get_surface_material().get_shader_parameter("chop_enabled"), "without chop")
	check_equal((ocean.get_surface().mesh as PlaneMesh).subdivide_width, ocean.get_cells_half() * 2 - 1, "its grid is rebuilt")
	check(ocean.get_cells_half() < full_cells, "coarser")
	Graphics.set_setting(Graphics.OCEAN, &"full")
	check(not ocean.simple, "Full gives the full sea back")
