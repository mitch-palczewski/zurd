extends "res://tests/test_case.gd"

## The lighting choice (plan 2026-12-13-lighting-presets): the Lighting autoload starts at Overcast,
## offers World default and the presets, a choice holds until it's changed and is saved per computer
## (except when asked not to), unknown choices are refused, and every preset is complete. Also the
## sun's height helper keeping the compass direction.

const SKY_SHADER := "res://assets/shaders/sky.gdshader"

## The config file in use before a test switched to its own, or "".
var _run_config := ""


func after_each() -> void:
	if not _run_config.is_empty():
		Lighting.set_config_path(_run_config)
		_run_config = ""
	Lighting.set_choice(Lighting.DEFAULT_CHOICE)


func test_overcast_by_default_and_world_default_first() -> void:
	_use_own_config("lighting_defaults.json")
	check_equal(Lighting.get_choice(), Lighting.OVERCAST, "the lighting starts at Overcast")
	check(Lighting.get_preset() == Lighting.PRESETS[Lighting.OVERCAST], "with Overcast's preset")
	var choices := Lighting.get_choices()
	check_equal(choices.size(), Lighting.PRESETS.size() + 1, "World default and every preset are offered")
	check_equal(choices[0], [Lighting.WORLD_DEFAULT, "World default"], "World default first")
	check_equal(choices.map(func(choice: Array) -> String: return choice[1]).slice(1), ["Overcast", "Arcade", "Toy box", "Gloom"],
			"then the presets by name, in order")


func test_a_choice_holds_until_it_is_changed() -> void:
	var changes := watch(Lighting.choice_changed)
	Lighting.set_choice(Lighting.GLOOM)
	check_equal(Lighting.get_choice(), Lighting.GLOOM, "picking Gloom sets it")
	check(Lighting.get_preset() == Lighting.PRESETS[Lighting.GLOOM], "with Gloom's preset")
	check(changes.size() == 1 and changes[0][0] == Lighting.GLOOM, "choice_changed reports it")
	Lighting.set_choice(Lighting.GLOOM)
	check_equal(changes.size(), 1, "picking it again changes nothing")
	Lighting.set_choice(Lighting.WORLD_DEFAULT)
	check(Lighting.get_preset() == null, "World default has no preset: each world keeps its own lighting")


func test_unknown_choices_are_refused() -> void:
	allow_error("isn't a lighting choice")
	Lighting.set_choice(&"disco")
	check_equal(Lighting.get_choice(), Lighting.DEFAULT_CHOICE, "an unknown choice is refused")
	check(was_logged("isn't a lighting choice"), "with a warning")


func test_the_choice_is_saved_per_computer() -> void:
	var path := _use_own_config("lighting_saved.json")
	Lighting.set_choice(Lighting.ARCADE)
	Lighting.set_config_path(temp_path("lighting_other.json"))
	check_equal(Lighting.get_choice(), Lighting.DEFAULT_CHOICE, "set-up: another file starts at the default")
	Lighting.set_config_path(path)
	check_equal(Lighting.get_choice(), Lighting.ARCADE, "the choice is read back from the file it was saved to")
	Lighting.set_choice(Lighting.TOY_BOX, false)
	Lighting.set_config_path(path)
	check_equal(Lighting.get_choice(), Lighting.ARCADE, "a choice made without saving (Lighting Shots) leaves the file alone")


func test_a_bad_file_falls_back_to_the_default() -> void:
	allow_error("isn't a lighting choice")
	var path := temp_path("lighting_bad.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"lighting": "disco"}))
	file.close()
	_use_own_config("lighting_bad.json")
	check_equal(Lighting.get_choice(), Lighting.DEFAULT_CHOICE, "an unknown saved choice falls back to the default")
	check(was_logged("isn't a lighting choice"), "with a warning")


func test_every_preset_is_complete() -> void:
	for id: StringName in Lighting.PRESETS:
		var preset := Lighting.PRESETS[id] as LightingPreset
		var what := String(id)
		check(not preset.display_name.is_empty(), "%s has a name" % what)
		if not check(preset.environment != null, "%s has an environment" % what):
			continue
		var environment := preset.environment
		check_equal(environment.resource_path, "res://assets/lighting/%s.tres" % id, "%s's environment is a file of its own" % what)
		var sky_material := environment.sky.sky_material as ShaderMaterial if environment.sky else null
		if check(sky_material != null, "%s's sky is a shader material" % what):
			check_equal(sky_material.shader.resource_path, SKY_SHADER, "%s's sky is drawn by the sky shader" % what)
		check(environment.fog_enabled, "%s has fog" % what)
		check(not environment.volumetric_fog_enabled, "%s has no volumetric fog (too costly)" % what)
		check(preset.sun_elevation_degrees > 0.0 and preset.sun_elevation_degrees < 90.0, "%s's sun stands above the horizon" % what)
		check(preset.sun_energy > 0.0, "%s's sun shines" % what)


func test_the_suns_height_keeps_its_compass_direction() -> void:
	var from := Basis.looking_at(Vector3(-0.4, -0.7, -0.6), Vector3.UP)
	for degrees: float in [10.0, 45.0, 80.0]:
		var basis := WorldLighting.basis_for_elevation(from, degrees)
		var toward := basis.z
		check_near(rad_to_deg(asin(toward.y)), degrees, 0.01, "the sun stands %d degrees up" % degrees)
		var flat_before := Vector2(from.z.x, from.z.z).normalized()
		var flat_after := Vector2(toward.x, toward.z).normalized()
		check_near(flat_after.dot(flat_before), 1.0, 0.0001, "from the same compass direction (%d degrees)" % degrees)
		check(basis.is_conformal() and is_equal_approx(basis.determinant(), 1.0), "a plain rotation")
	var from_above := WorldLighting.basis_for_elevation(Basis.IDENTITY.rotated(Vector3.RIGHT, -PI / 2.0), 30.0)
	check_near(rad_to_deg(asin(from_above.z.y)), 30.0, 0.01, "a sun straight overhead still gets a height")


## Points the autoload at a file of its own in the run's temporary folder, remembering the run's file
## for after_each. Returns the path.
func _use_own_config(file_name: String) -> String:
	if _run_config.is_empty():
		_run_config = Lighting.config_path
	var path := temp_path(file_name)
	Lighting.set_config_path(path)
	return path
