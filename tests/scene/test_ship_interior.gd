extends "res://tests/test_case.gd"

## The cockpit's interior (plan 2026-12-05-ship-interior): it's under the cockpit's leaning
## `Interior`, its rail shows the lockout, and its gauges follow the game: the stamina bar the
## launch stamina meter (all red while locked out), the round gauge the round (or "free flight"
## without one), and the Threat pips the Threat Level. The world has no terrain; the ship hovers at
## 100 m.

const ShipInteriorScript := preload("res://scenes/characters/player/interior/ship_interior.gd")

var world: Node3D
var ship: PlayerShip
var interior: ShipInteriorScript


func after_each() -> void:
	get_tree().paused = false


func test_it_sits_in_the_leaning_cockpit_and_holds_the_lockout_rail() -> void:
	await _setup()
	check(interior != null and interior.get_parent().name == &"Interior", "the interior is under the cockpit's leaning Interior")
	check(ship.stamina.lockout_mesh == interior.rail and interior.rail.mesh != null, "its rail, built, shows the lockout")
	check(not ship.has_node(^"Cockpit/Interior/ShipBottom"), "the old beige ring is gone")
	check_equal(interior.stamina_cells.size(), interior.stamina_segments, "the stamina gauge has its cells")
	check_equal(interior.threat_pips.size(), 5, "and the Threat gauge five pips")


func test_everything_in_the_cockpit_is_on_the_cockpit_layer() -> void:
	await _setup()
	var cockpit := ship.get_node(^"Cockpit/Interior")
	var layer := 1 << (ShipInteriorScript.COCKPIT_LAYER - 1)
	var visuals := cockpit.find_children("*", "VisualInstance3D", true, false)
	check(visuals.size() > 10, "the cockpit has its parts (%d)" % visuals.size())
	var wrong := visuals.filter(func(node: VisualInstance3D) -> bool: return node.layers != layer)
	check(wrong.is_empty(), "every part is on the cockpit layer alone (not: %s)" % ", ".join(wrong.map(func(node: Node) -> String: return str(cockpit.get_path_to(node)))))
	var casting := visuals.filter(func(node: VisualInstance3D) -> bool:
		return node is GeometryInstance3D and (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check(casting.is_empty(), "and none casts shadows")

	# Something added later, as the pedestal does with each object it shows.
	var later := MeshInstance3D.new()
	later.mesh = BoxMesh.new()
	(cockpit.get_node(^"StationPreview") as Node).add_child(later)
	check_equal(later.layers, layer, "a part added later goes on the cockpit layer too")
	check_equal(later.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "and casts no shadows")


func test_the_stamina_bar_follows_the_meter() -> void:
	await _setup()
	var stamina := ship.stamina
	stamina.recover_rate = 0.0
	await wait_frames(2)
	check_equal(interior.get_stamina_lit(), 0, "an empty meter lights nothing")
	for i in 4:
		stamina.spend()
	var expected := ceili(stamina.value / stamina.max_stamina * interior.stamina_segments - 0.001)
	var caught_up := await wait_until(func() -> bool: return interior.get_stamina_lit() == expected, 3.0)
	check(caught_up, "four launches light %d of %d cells (lit: %d)" % [expected, interior.stamina_segments, interior.get_stamina_lit()])
	while stamina.spend():
		pass
	var reds := 0
	for i in 40:
		await wait_frames(3)
		if interior.stamina_cells[0].material_override.albedo_color == ShipInteriorScript.WARNING:
			reds += 1
	check_equal(interior.get_stamina_lit(), interior.stamina_segments, "locked out, every cell is lit")
	check(reds > 0, "and they flash red")


func test_the_round_gauge_shows_the_round() -> void:
	await _setup()
	await wait_frames(2)
	check_equal(interior.round_label.text, "free flight", "a world without a round shows free flight")
	check_equal(interior.clock_label.text, "--:--", "and no clock")
	world.queue_free()
	await wait_frames(2)
	await _setup(true)
	await wait_frames(2)
	var keeper := world.find_child("RoundKeeper", true, false)
	check_equal(interior.clock_label.text, keeper.call(&"get_clock_text"), "a round shows its clock")
	check_equal(interior.round_label.text, "clouds 0  ·  0 pts", "and its clouds and points (the easy card shows the next size)")
	check(not interior.round_label.text.contains("Zurds"), "but not the Zurds' level (the Threat gauge shows it)")
	var title := interior.find_child("StaminaGauge", true, false).find_child("Title", true, false) as Label3D
	check_equal(title.text, "STAMINA", "the stamina gauge is titled STAMINA")


func test_the_threat_pips_follow_the_threat_level() -> void:
	await _setup()
	var director := get_zurd_director(world)
	director.start_threat()
	await wait_frames(2)
	check_equal(interior.get_threat_lit(), 0, "Threat 0 lights no pip")
	director.threat.add(director.threat.level_scores[3])
	await wait_frames(2)
	check_equal(director.get_threat_level(), 3, "set-up: Threat 3")
	check_equal(interior.get_threat_lit(), 3, "Threat 3 lights three")


func _setup(with_round := false) -> void:
	world = await load_world(false, false, with_round)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	interior = ship.get_node(^"Cockpit/Interior/ShipInterior") as ShipInteriorScript
	await wait_physics(1)
