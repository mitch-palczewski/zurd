extends "res://tests/test_case.gd"

## The worlds' lighting (Lighting Design Doc; lighting pass plan): the sky, where the light comes
## from, each world's own lighting and the cockpit's.

const BASE_WORLD := "res://scenes/world/base_world.tscn"
const GROVE_WORLD := "res://scenes/world/zurd_world02.tscn"
const DEFAULT_LIGHTING := "res://assets/lighting/default.tres"
const SKY_SHADER := "res://assets/shaders/sky.gdshader"
const CANOPY_MATERIAL := "res://assets/materials/scenery/sky_canopy.tres"


func test_the_base_world_has_the_default_lighting_and_a_sky_made_in_code() -> void:
	var world := (load(BASE_WORLD) as PackedScene).instantiate()
	var environment := (world.get_node(^"Environment/WorldEnvironment") as WorldEnvironment).environment
	check_equal(environment.resource_path, DEFAULT_LIGHTING, "the base world uses the default lighting")
	var sky_material := environment.sky.sky_material as ShaderMaterial if environment.sky else null
	if check(sky_material != null, "its sky is a shader material"):
		check_equal(sky_material.shader.resource_path, SKY_SHADER, "drawn by the sky shader")
	check_equal(environment.ambient_light_source, Environment.AMBIENT_SOURCE_SKY, "the ambient light comes from the sky")
	check_equal(environment.reflected_light_source, Environment.REFLECTION_SOURCE_SKY, "and so do reflections")
	world.free()


func test_the_sky_canopy_takes_its_colour_from_the_world_sky() -> void:
	# A sky no world has, so the canopy can't match it by its defaults.
	var odd_zenith := Color(0.9, 0.1, 0.3)
	var odd_curve := 2.5
	var world := (load(GROVE_WORLD) as PackedScene).instantiate() as Node3D
	var holder := world.get_node(^"Environment/WorldEnvironment") as WorldEnvironment
	var environment := holder.environment.duplicate(true) as Environment
	var sky_material := environment.sky.sky_material as ShaderMaterial
	sky_material.set_shader_parameter(&"zenith_color", odd_zenith)
	sky_material.set_shader_parameter(&"zenith_curve", odd_curve)
	holder.environment = environment
	await _add_world(world)

	var canopies := world.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is SkyCanopy)
	if not check(not canopies.is_empty(), "the grove world has a sky canopy"):
		return
	var shells := (canopies[0] as Node).get_children(true).filter(func(node: Node) -> bool: return node is MeshInstance3D)
	if not check(not shells.is_empty(), "the canopy has its shells"):
		return
	for shell: MeshInstance3D in shells:
		check_equal(shell.get_instance_shader_parameter(&"sky_zenith_color"), odd_zenith, "%s has the sky's zenith colour" % shell.name)
		check_near(shell.get_instance_shader_parameter(&"sky_zenith_curve"), odd_curve, 0.0001, "and its curve")

	sky_material.set_shader_parameter(&"zenith_color", Color.WHITE)
	sky_material.emit_changed()
	check_equal((shells[0] as MeshInstance3D).get_instance_shader_parameter(&"sky_zenith_color"), Color.WHITE, "a change to the sky reaches the canopy")
	var shared := load(CANOPY_MATERIAL) as ShaderMaterial
	check(shared.get_shader_parameter(&"sky_zenith_color") == null, "the shared canopy material isn't changed")


## Adds [param world] to the tree like load_world does (no round, no Zurds), and frees it after the test.
func _add_world(world: Node3D) -> void:
	var keeper := world.find_child("RoundKeeper", true, false)
	if keeper:
		keeper.set(&"enabled", false)
	var director := world.find_child("ZurdDirector", true, false)
	if director:
		director.set(&"spawn_at_start", false)
	get_tree().root.add_child(world)
	_worlds.append(world)
	await get_tree().process_frame
	await get_tree().physics_frame
