extends "res://tests/test_case.gd"

## The tougher-Zurd blend switch (plan 2026-11-28-blend-menu-buttons): with one blend on, the other
## blends' options stay off, and with none on every option behaves as before the blends. The main menu
## has one EK Test button per blend. The world has no terrain; the ship hovers at a height of 100 m.

const MENU := "res://scenes/ui/menus/main_menu.tscn"

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func test_with_raiders_on_thieves_and_duelists_options_stay_off() -> void:
	await _setup(ZurdBlends.Blend.RAIDERS)
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0))
	await wait_physics(2)
	check_equal(zurd.get_hunting_speed(), zurd.movement_component.hunting_speed, "no Thieves hunting boost")
	check_equal(zurd.get_hostile_eat_speed(), 1.0, "no Thieves bite speed-up")
	(ship.get_node(^"LaunchMuzzle") as LaunchObjectComponent).launch_object(null)
	await wait_seconds(3.0)
	check(not zurd.is_stealing() and not zurd.is_latched() and not zurd.is_attacking_ship(), "no stealing or latching")
	check(not zurd.is_charging() and not zurd.is_bouncing_back(), "no Duelists charging")
	check(zurd.get_stun_time() < zurd.stun_time, "but Raiders' shorter stuns are on")


func test_with_thieves_on_raiders_and_duelists_options_stay_off() -> void:
	await _setup(ZurdBlends.Blend.THIEVES)
	var zurd := _hostile_zurd(Vector3(300.0, 0.0, 0.0))
	await wait_physics(2)
	check_equal(zurd.get_stun_time(), zurd.stun_time, "no shorter stuns")
	check_equal(zurd.get_away_time(), zurd.away_time, "no shorter time away")
	check_equal(zurd.sight_component.sight_radius, zurd.role.sight_radius, "no wider sight")
	check(zurd.get_hunting_speed() > zurd.movement_component.hunting_speed, "but Thieves' faster hunting is on")


func test_with_no_blend_nothing_changes_at_full_threat() -> void:
	await _setup(ZurdBlends.Blend.NONE)
	var zurd := _hostile_zurd(Vector3(60.0, 0.0, -60.0))
	await wait_physics(2)
	check_equal(zurd.get_hunting_speed(), zurd.movement_component.hunting_speed, "hunting as before")
	check_equal(zurd.get_stun_time(), zurd.stun_time, "stuns as before")
	await wait_seconds(3.0)
	check(not zurd.is_latched() and not zurd.is_attacking_ship() and not zurd.is_charging(), "no ship attacks")


func test_the_menu_has_an_ek_test_button_per_blend() -> void:
	var menu := (load(MENU) as PackedScene).instantiate()
	var blends: Array = []
	for entry: SceneEntry in menu.scenes:
		if entry.label.begins_with("EK Test"):
			blends.append(entry.blend)
	menu.free()
	check_equal(blends, [ZurdBlends.Blend.THIEVES, ZurdBlends.Blend.RAIDERS, ZurdBlends.Blend.DUELISTS], "Thieves, Raiders and Duelists, in that order")


func _hostile_zurd(offset: Vector3) -> Zurd:
	var zurd := director.spawn_zurd(ship.global_position + offset)
	zurd.hostile_cooldown = 1000.0
	zurd.anger.value = 1.0
	zurd.set_hostile(true)
	return zurd


func _setup(blend: ZurdBlends.Blend) -> void:
	Blends.set_blend(blend)
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	director.start_threat()
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	for i in threat.wave_sizes.size():
		threat.wave_sizes[i] = 0
	threat.add(threat.level_scores[5])
	await wait_physics(1)
