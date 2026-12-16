extends "res://tests/test_case.gd"

## Colour shows behaviour (plan 2026-11-25-zurd-colour-only): a Zurd's colour says what it's doing;
## the ship's bottom pulses red while launching is locked out. The world has no terrain. The ship
## hovers at 100 m.

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func before_each() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	await wait_physics(2)


func test_a_calm_zurd_has_no_colour() -> void:
	var zurd := _spawn()
	await wait_physics(2)
	check_equal(zurd.get_look_color().a, 0.0, "a calm Zurd has no colour")
	check(zurd.body_mesh.material_overlay == null, "and no overlay")


func test_the_role_does_not_colour_a_zurd() -> void:
	var grazer := _spawn(director.grazer_role)
	var shadow := _spawn(director.shadow_role)
	await wait_physics(2)
	check(grazer.body_mesh.material_overlay == null and shadow.body_mesh.material_overlay == null,
			"calm Zurds of different roles look the same")


func test_a_hostile_zurd_is_red() -> void:
	var zurd := _spawn()
	director.start_threat()
	director.threat.quiet_time = 1000.0
	director.threat.add(director.threat.level_scores[1])
	await wait_physics(2)
	check_equal(zurd.get_look_color(), zurd.hostile_color, "Hostile is red")
	await wait_physics(2)
	check(zurd.body_mesh.material_overlay != null, "and shows on its body")


func test_a_calm_zurd_with_food_shows_eating() -> void:
	var zurd := _spawn()
	zurd._target = zurd
	check_equal(zurd.get_look_color(), zurd.eating_color, "a calm Zurd going for food shows eating")
	zurd._target = null


func test_a_stunned_zurd_flashes() -> void:
	var zurd := _spawn()
	zurd.knock_away(zurd.global_position + Vector3.RIGHT)
	var alphas: Array[float] = []
	for i in 12:
		await wait_physics(2)
		if zurd.is_stunned():
			var color := zurd.get_look_color()
			check(color.r == zurd.stunned_color.r and color.g == zurd.stunned_color.g, "stunned shows the stun colour")
			alphas.append(color.a)
	check(alphas.size() > 4, "set-up: it stayed stunned")
	check(alphas.max() - alphas.min() > 0.2, "and it flashes")


func test_a_dispatched_or_blasted_zurd_is_grey() -> void:
	var zurd := _spawn()
	zurd.dispatch_swats = 1
	zurd.take_swat(Vector3.RIGHT * 10.0)
	check(zurd.is_dispatched(), "set-up: its last swat dispatches it")
	await wait_until(func() -> bool: return zurd._expel_knock_left <= 0.0, 5.0)
	check_equal(zurd.get_look_color(), zurd.driven_off_color, "drifting dispatched is grey")
	var blasted := _spawn()
	blasted.expel(blasted.global_position + Vector3.RIGHT)
	await wait_until(func() -> bool: return blasted._expel_knock_left <= 0.0, 5.0)
	check_equal(blasted.get_look_color(), blasted.driven_off_color, "drifting after a blast is grey")


func test_the_ship_bottom_pulses_red_during_a_lockout() -> void:
	var stamina := ship.stamina
	var mesh := stamina.lockout_mesh
	check(mesh != null, "the ship's bottom shows the lockout")
	var base: Color = (mesh.material_override as StandardMaterial3D).albedo_color
	while stamina.spend():
		pass
	check(stamina.is_exhausted, "set-up: the ship is locked out")
	var reds: Array[float] = []
	var reddest := 0.0
	while stamina.is_exhausted:
		await wait_physics(3)
		reds.append(stamina.get_lockout_pulse())
		var shown: Color = (mesh.material_override as StandardMaterial3D).albedo_color
		reddest = maxf(reddest, shown.r - shown.g)
	check(reds.max() > 0.9, "it turns red")
	check(reddest > (base.r - base.g) + 0.2, "and the mesh itself shows it, every frame")
	var swings := 0
	for i in range(1, reds.size() - 1):
		if reds[i] > reds[i - 1] and reds[i] >= reds[i + 1]:
			swings += 1
	check(swings >= 2, "back and forth, more than once")
	await wait_frames(2)
	check_equal((mesh.material_override as StandardMaterial3D).albedo_color, base, "and is back to normal after")


func _spawn(role: ZurdRole = null) -> Zurd:
	return director.spawn_zurd(Vector3(randf_range(-40.0, 40.0), 100.0, -150.0), role if role else director.grazer_role)
