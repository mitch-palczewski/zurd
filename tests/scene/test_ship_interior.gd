extends "res://tests/test_case.gd"

## The cockpit's interior (plan 2026-12-05-ship-interior): it's under the cockpit's leaning
## `Interior`, its rail shows the lockout, and its gauges follow the game: the stamina bar the
## launch stamina meter (all red while locked out), the round gauge the round (or "free flight"
## without one), and the Threat pips the Threat Level. The forecast board (plan
## 2026-12-17-objective-cards): the objective board's three cards on the left wing, easy to hard from
## left to right, equally wide on screen and reaching down past the bottom of the view, staying level
## when the interior leans, each showing its name, recipe, pictures and percentage, blank without a
## card, and a met card flashing and dropping away, the other cards dropping with it, and all three
## rising with new cards (plan 2026-12-19-reset-cards-on-met). The world has no terrain; the ship hovers at 100 m.

const ShipInteriorScript := preload("res://scenes/characters/player/interior/ship_interior.gd")
const LION := "res://scenes/objects/rigid/Leone_01_rigid.tscn"
const TREE := "res://scenes/objects/rigid/Tree_Stock_01_rigid.tscn"
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"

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
	# The forecast board hangs from the cockpit itself, outside the leaning interior.
	visuals.append_array(interior.forecast_cards[0].get_parent().find_children("*", "VisualInstance3D", true, false))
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


func test_the_forecast_board_shows_the_three_cards_on_the_left_wing() -> void:
	await _setup()
	var cards := interior.forecast_cards
	if not check_equal(cards.size(), 3, "three cards"):
		return
	var angles: Array[float] = []
	for card in cards:
		var seen := interior.to_local(card.global_position)
		angles.append(rad_to_deg(atan2(seen.x, -seen.z)))
	check(angles.all(func(angle: float) -> bool: return angle < -35.0), "all on the left wing, past the centre box (%s)" % [angles])
	check(angles[0] < angles[1] and angles[1] < angles[2], "easy, medium, hard from left to right")
	var widths: Array[float] = []
	var view_bottom := tan(deg_to_rad(45.0))
	var below := true
	for card in cards:
		var seen := interior.to_local(card.global_position)
		widths.append(card.card_size.x / -seen.z)
		below = below and (seen.y - card.card_size.y * 0.5) / -seen.z < -view_bottom
	check(absf(widths[0] - widths[1]) < 0.001 and absf(widths[1] - widths[2]) < 0.001, "equally wide on screen (%s)" % [widths])
	check(below, "each reaching down past the bottom of the view")

	var board := world.find_child("ObjectiveBoard", true, false) as ObjectiveBoard
	var named := ObjectiveDeck.make_named(PackedStringArray([LION, TREE, SLAB]), PackedInt32Array([4, 8, 2]), 20)
	board.set_cards([ObjectiveDeck.make_count(15), ObjectiveDeck.make_one_model(LION, 12), named])
	await wait_frames(2)
	check_equal([cards[0].title_label.text, cards[1].title_label.text, cards[2].title_label.text], ["FAIR", "HAIL", "FRONT"], "each card shows its name")
	check_equal(cards[0].get_recipe_texts(), PackedStringArray(["15", "ITEMS"]), "the easy card its count of items")
	check(cards[1].get_picture_models() == PackedStringArray([LION]) and cards[1].get_recipe_texts() == PackedStringArray(["×12"]), "the medium card its model's picture and count")
	var counts := PackedStringArray()
	for wanted in named.counts:
		counts.append("×%d" % wanted)
	check(cards[2].get_picture_models() == named.models and cards[2].get_recipe_texts() == counts, "the named card each model's picture and count (%s)" % [cards[2].get_recipe_texts()])
	check(cards.all(func(card: ForecastCard) -> bool: return card.percent_label.text == "0%" and card.caption_label.text == "CHANCE OF CLOUD"), "and each its percentage: 0% with no sculpture")

	var manager := get_mass_manager(world)
	var first := spawn_object(SLAB, ship.global_position + Vector3(0.0, 0.0, -30.0))
	var second := spawn_beside(SLAB, first, Vector3.DOWN)
	for i in manager.hits_to_fuse:
		first.body_entered.emit(second)
	check(await wait_until(func() -> bool: return cards[0].percent_label.text == "13%", 2.0), "a sculpture of 2 raises the easy card to 13%% (%s)" % cards[0].percent_label.text)
	check_equal(cards[1].percent_label.text, "0%", "but not a card it can't meet")

	board.set_cards([ObjectiveDeck.make_count(15), null, null])
	await wait_frames(2)
	check(cards[1].title_label.text == "" and cards[1].percent_label.text == "--%" and cards[1].get_recipe_texts().is_empty(), "a tier without a card stays blank")


func test_the_forecast_board_stays_level_when_the_interior_leans() -> void:
	await _setup()
	var leaning := ship.get_node(^"Cockpit/Interior") as Node3D
	var camera := ship.get_node(^"Cockpit/Camera3D") as Camera3D
	var card := interior.forecast_cards[0]
	check(not leaning.is_ancestor_of(card), "the board isn't under the leaning interior")
	var seen := camera.global_transform.affine_inverse() * card.global_transform
	leaning.rotation.z = deg_to_rad(10.0)
	check((camera.global_transform.affine_inverse() * card.global_transform).is_equal_approx(seen), "the interior leaning into a turn doesn't move it in the view")
	leaning.rotation.z = 0.0
	leaning.visible = false
	check(not card.is_visible_in_tree(), "it hides with the interior (the Lighting Shots tool hides it)")
	leaning.visible = true
	check(card.is_visible_in_tree(), "and shows with it")


func test_a_met_card_drops_away_and_every_card_is_reset() -> void:
	await _setup()
	var board := world.find_child("ObjectiveBoard", true, false) as ObjectiveBoard
	board.easy_only = false
	var cards := interior.forecast_cards
	var rests: Array[Vector3] = []
	for card in cards:
		rests.append(card.position)
	var met := ObjectiveDeck.make_count(2)
	var olds: Array[ObjectiveCard] = [met, ObjectiveDeck.make_one_model(LION, 50), ObjectiveDeck.make_group(&"Animals", 50)]
	board.set_cards(olds)
	await wait_frames(2)
	check(range(3).all(func(i: int) -> bool: return cards[i].shown_card == olds[i]), "set-up: the three cards shown")
	var manager := get_mass_manager(world)
	var first := spawn_object(SLAB, ship.global_position + Vector3(0.0, 0.0, -30.0))
	var second := spawn_beside(SLAB, first, Vector3.DOWN)
	for i in manager.hits_to_fuse:
		first.body_entered.emit(second)
	check(await wait_until(func() -> bool: return cards.all(func(c: ForecastCard) -> bool: return c.is_playing_met()), 2.0), "meeting one card starts every card's animation")
	check(cards[0].shown_card == met and cards[0].percent_label.text == "100%" and cards[0].is_flashing(), "the met card still shows, at 100%, flashing")
	check(not cards[1].is_flashing() and not cards[2].is_flashing() and cards[1].percent_label.text != "100%", "the others drop without the flash, keeping their percentages")
	check(await wait_until(func() -> bool: return range(3).all(func(i: int) -> bool: return cards[i].position.y < rests[i].y - 0.1), 2.0), "all three drop into the wing")
	check(await wait_until(func() -> bool: return range(3).all(func(i: int) -> bool: return not cards[i].is_playing_met() and cards[i].position.is_equal_approx(rests[i])), 3.0), "then rise back")
	for i in 3:
		var shown := cards[i].shown_card
		check(shown != null and shown == board.get_card(i) and shown != olds[i], "card %d shows its new card" % i)
		if i > 0 and shown:
			check(not shown.is_like(olds[i]), "unlike the old one (%s after %s)" % [shown.title, olds[i].title])
	check_equal(cards[0].get_recipe_texts()[0], str(manager.cloud_threshold_count), "the easy count again")


func _setup(with_round := false) -> void:
	world = await load_world(false, false, with_round)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	interior = ship.get_node(^"Cockpit/Interior/ShipInterior") as ShipInteriorScript
	await wait_physics(1)
