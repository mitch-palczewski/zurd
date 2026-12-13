extends "res://tests/test_case.gd"

## The worlds' lighting (Lighting Design Doc; lighting pass plan): the sky, where the light comes
## from, each world's own lighting and the cockpit's. And the lighting presets chosen on the main menu
## (plan 2026-12-13-lighting-presets): a preset lights the world as it starts, World default leaves
## the world's own, the sky canopy follows a preset's sky, and contact shading goes with the shadows.

const BASE_WORLD := "res://scenes/world/base_world.tscn"
const GROVE_WORLD := "res://scenes/world/zurd_world02.tscn"
const DEFAULT_LIGHTING := "res://assets/lighting/default.tres"
const SKY_SHADER := "res://assets/shaders/sky.gdshader"
const CANOPY_MATERIAL := "res://assets/materials/scenery/sky_canopy.tres"
const FASHION_SHOW := "res://scenes/ui/fashion_show/fashion_show.tscn"
const SHIP_SCENE := "res://scenes/characters/player/player_ship.tscn"
## Each world and the lighting of its own it uses (Lighting Design Doc §9.1).
const WORLD_LIGHTING := {
	"res://scenes/world/zurd_world01.tscn": "res://assets/lighting/world01.tres",
	"res://scenes/world/zurd_world02.tscn": "res://assets/lighting/world02.tres",
	"res://scenes/world/zurd_world04.tscn": "res://assets/lighting/ocean.tres",
}

## The Graphics config file in use before a test switched to its own, or "".
var _run_graphics_config := ""


func after_each() -> void:
	Lighting.set_choice(Lighting.DEFAULT_CHOICE)
	if not _run_graphics_config.is_empty():
		DirAccess.remove_absolute(Graphics.config_path)
		Graphics.set_config_path(_run_graphics_config)
		_run_graphics_config = ""


func test_each_world_has_lighting_of_its_own_with_agx_and_fog() -> void:
	var environments: Array[Environment] = [(load(DEFAULT_LIGHTING) as Environment)]
	for world_path: String in WORLD_LIGHTING:
		var world := (load(world_path) as PackedScene).instantiate()
		var environment := (world.get_node(^"Environment/WorldEnvironment") as WorldEnvironment).environment
		check_equal(environment.resource_path, WORLD_LIGHTING[world_path], "%s uses its own lighting" % world_path.get_file())
		environments.append(environment)
		world.free()
	for environment in environments:
		var what := environment.resource_path.get_file()
		check_equal(environment.tonemap_mode, Environment.TONE_MAPPER_AGX, "%s uses the AgX tonemapper" % what)
		check(environment.fog_enabled and environment.fog_aerial_perspective > 0.0, "%s has fog with aerial perspective" % what)
		check(not environment.volumetric_fog_enabled, "%s has no volumetric fog (too costly)" % what)


func test_the_cockpit_has_a_light_of_its_own_and_the_sun_leaves_it_out() -> void:
	var cockpit_layer := 1 << (ShipInterior.COCKPIT_LAYER - 1)
	check_equal(ProjectSettings.get_setting("layer_names/3d_render/layer_%d" % ShipInterior.COCKPIT_LAYER), "Cockpit", "the cockpit's render layer is named Cockpit")
	check_equal(PlanarReflection.COCKPIT_LAYER, ShipInterior.COCKPIT_LAYER, "the reflection knows the same layer")
	var world := await load_world(false)
	var sun := world.get_node(^"Environment/DirectionalLight3D") as DirectionalLight3D
	check(sun.light_cull_mask & cockpit_layer == 0, "the world's sun leaves out the cockpit layer")
	check(sun.light_cull_mask & 1 != 0, "but lights the world")
	var light := get_ship(world).get_node_or_null(^"Cockpit/Interior/CockpitLight") as DirectionalLight3D
	if check(light != null, "the cockpit has its own light, turning with it"):
		check_equal(light.light_cull_mask, cockpit_layer, "which lights only the cockpit layer")
		check(not light.shadow_enabled, "casts no shadows")
		check(light.global_basis.z.normalized().dot(light.get_parent_node_3d().global_basis.y) > 0.5, "shines down onto the dashboard")
		check_equal(light.sky_mode, DirectionalLight3D.SKY_MODE_LIGHT_ONLY, "and isn't the sky's sun (the disc follows the world's sun)")
	var reflection := PlanarReflection.new()
	check(reflection.cull_mask & cockpit_layer == 0, "the reflection camera leaves out the cockpit")
	reflection.free()


func test_the_fashion_show_uses_agx_like_the_worlds() -> void:
	var show := (load(FASHION_SHOW) as PackedScene).instantiate()
	var stages := show.find_children("*", "WorldEnvironment", true, false)
	if check(not stages.is_empty(), "the fashion show's stage has an environment"):
		check_equal((stages[0] as WorldEnvironment).environment.tonemap_mode, Environment.TONE_MAPPER_AGX, "it uses the AgX tonemapper")
	show.free()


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
	# The world's own lighting, changed below; a preset would replace it as the world starts.
	Lighting.set_choice(Lighting.WORLD_DEFAULT)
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


func test_a_preset_lights_the_world_as_it_starts() -> void:
	Lighting.set_choice(Lighting.GLOOM)
	var preset := Lighting.get_preset()
	var built := (load(WORLD_PATH) as PackedScene).instantiate()
	var built_sun := (built.get_node(^"Environment/DirectionalLight3D") as DirectionalLight3D).basis
	built.free()
	var ship := (load(SHIP_SCENE) as PackedScene).instantiate()
	var built_cockpit_energy := (ship.find_child("CockpitLight", true, false) as DirectionalLight3D).light_energy
	ship.free()

	var world := await load_world(false)
	var holder := world.get_node(^"Environment/WorldEnvironment") as WorldEnvironment
	check(holder.environment == preset.environment, "the world takes the preset's environment")
	var sun := world.get_node(^"Environment/DirectionalLight3D") as DirectionalLight3D
	check_equal(sun.light_color, preset.sun_color, "the sun takes its colour")
	check_near(sun.light_energy, preset.sun_energy, 0.0001, "its energy")
	check_near(sun.shadow_opacity, preset.shadow_opacity, 0.0001, "how dark its shadows are")
	check_near(sun.shadow_blur, preset.shadow_blur, 0.0001, "and how soft")
	check_near(rad_to_deg(asin(sun.basis.z.y)), preset.sun_elevation_degrees, 0.01, "and its height")
	var flat_built := Vector2(built_sun.z.x, built_sun.z.z).normalized()
	var flat_now := Vector2(sun.basis.z.x, sun.basis.z.z).normalized()
	check_near(flat_now.dot(flat_built), 1.0, 0.0001, "while it keeps the world's compass direction")
	var cockpit_light := get_ship(world).find_child("CockpitLight", true, false) as DirectionalLight3D
	check_near(cockpit_light.light_energy, built_cockpit_energy * preset.cockpit_light_scale, 0.0001, "and the cockpit light is scaled by the preset")


func test_world_default_keeps_the_worlds_own_lighting() -> void:
	Lighting.set_choice(Lighting.WORLD_DEFAULT)
	var built := (load(WORLD_PATH) as PackedScene).instantiate()
	var built_sun := built.get_node(^"Environment/DirectionalLight3D") as DirectionalLight3D
	var built_basis := built_sun.basis
	var built_energy := built_sun.light_energy
	built.free()
	var world := await load_world(false)
	var holder := world.get_node(^"Environment/WorldEnvironment") as WorldEnvironment
	check_equal(holder.environment.resource_path, WORLD_LIGHTING[WORLD_PATH], "the world keeps its own lighting")
	var sun := world.get_node(^"Environment/DirectionalLight3D") as DirectionalLight3D
	check(sun.basis.is_equal_approx(built_basis) and is_equal_approx(sun.light_energy, built_energy), "and its own sun")


func test_the_sky_canopy_takes_a_presets_sky() -> void:
	Lighting.set_choice(Lighting.OVERCAST)
	var sky_material := Lighting.get_preset().environment.sky.sky_material as ShaderMaterial
	var world := (load(GROVE_WORLD) as PackedScene).instantiate() as Node3D
	await _add_world(world)
	var canopies := world.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is SkyCanopy)
	if not check(not canopies.is_empty(), "the grove world has a sky canopy"):
		return
	var shells := (canopies[0] as Node).get_children(true).filter(func(node: Node) -> bool: return node is MeshInstance3D)
	if check(not shells.is_empty(), "the canopy has its shells"):
		check_equal((shells[0] as MeshInstance3D).get_instance_shader_parameter(&"sky_horizon_color"),
				sky_material.get_shader_parameter(&"horizon_color"), "the canopy has the preset sky's horizon colour")


func test_contact_shading_goes_with_the_shadows() -> void:
	_run_graphics_config = Graphics.config_path
	var config := temp_path("graphics_lighting_test.json")
	DirAccess.remove_absolute(config)
	Graphics.set_config_path(config)
	Graphics.set_preset(Graphics.HIGH)
	Lighting.set_choice(Lighting.OVERCAST)
	check(Lighting.get_preset().environment.ssao_enabled, "set-up: Overcast uses contact shading (SSAO)")
	var world := await load_world(false)
	var environment := (world.get_node(^"Environment/WorldEnvironment") as WorldEnvironment).environment
	check(environment.ssao_enabled, "with High shadows it's on")
	Graphics.set_setting(Graphics.SHADOWS, &"low")
	check(not environment.ssao_enabled, "with Low shadows it's off")
	Graphics.set_setting(Graphics.SHADOWS, &"off")
	check(not environment.ssao_enabled, "and with none")
	Graphics.set_setting(Graphics.SHADOWS, &"high")
	check(environment.ssao_enabled, "High gives it back")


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
