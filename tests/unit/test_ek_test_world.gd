extends "res://tests/test_case.gd"

## The EK Test world (eben/tinker, local only): World 1 with the lighting from before the ocean map
## (381b53d) dimmed the shared sky, while the other worlds keep the shared look.

const EK_TEST := "res://scenes/world/ek_test.tscn"
const WORLD_01 := "res://scenes/world/zurd_world01.tscn"


func test_ek_test_keeps_the_brighter_sky_of_the_ek_builds() -> void:
	var ek := _environment_of(EK_TEST)
	var shared := _environment_of(WORLD_01)
	if not check(ek != null and shared != null, "set-up: both worlds have a WorldEnvironment"):
		return
	check(ek != shared, "EK Test has its own environment")
	check_equal(ek.background_energy_multiplier, 1.0, "with the sky at full brightness")
	check_equal(ek.ambient_light_energy, 1.0, "and the default ambient light")
	check(ek.sky != null and ek.sky.sky_material is PanoramaSkyMaterial, "under the same panorama sky")


func _environment_of(path: String) -> Environment:
	var world := (load(path) as PackedScene).instantiate()
	var node := world.get_node_or_null(^"Environment/WorldEnvironment") as WorldEnvironment
	var environment := node.environment if node else null
	world.free()
	return environment
