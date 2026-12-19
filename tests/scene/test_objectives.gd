extends "res://tests/test_case.gd"

## The forecast board (Objectives Design Doc, plan 2026-12-17-objective-cards): a sculpture becomes a
## cloud only by meeting a card, and the card pays; a loose combined object counts as a sculpture and
## is wrapped into one; a sculpture meeting two cards pays both; every card is reset when one is met,
## each by one of its tier unlike the old (plan 2026-12-19-reset-cards-on-met), but not twice when a
## second cloud's cards were already swept away; a new card already met makes its cloud; the cards grow with the easy count; the board runs
## without a round; tests not about cards see only the easy card; the round counts the points and its
## gauge shows them. Ring cards: rings only while one is up, on every sculpture; each hit builds the
## card's shape; the 3rd hit makes the cloud once its glide ends; hits kept from card to card. The world
## has no terrain or Zurds.

const AREA := Vector3(0.0, 100.0, 300.0)
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
const LION := "res://scenes/objects/rigid/Leone_01_rigid.tscn"
const TREE := "res://scenes/objects/rigid/Tree_Stock_01_rigid.tscn"
const SHAPE_L := preload("res://data/sculpture_shapes/l.tres")
const SHAPE_T := preload("res://data/sculpture_shapes/t.tres")

var world: Node3D
var manager: MassManager
var board: ObjectiveBoard


func _setup(with_round := false) -> void:
	world = await load_world(false, false, with_round, true)
	manager = get_mass_manager(world)
	board = world.find_child("ObjectiveBoard", true, false) as ObjectiveBoard
	manager.cloud_threshold_count = 5
	await wait_physics(1)


func test_tests_see_only_the_easy_card_unless_they_ask() -> void:
	var plain := await load_world(false)
	var plain_board := plain.find_child("ObjectiveBoard", true, false) as ObjectiveBoard
	check(plain_board.easy_only and plain_board.get_card(ObjectiveCard.Tier.MEDIUM) == null and plain_board.get_card(ObjectiveCard.Tier.HARD) == null, "a test world holds the board to the easy card")
	check_equal(plain_board.get_card(ObjectiveCard.Tier.EASY).count, get_mass_manager(plain).cloud_threshold_count, "which asks for the cloud threshold")


func test_the_board_runs_without_a_round() -> void:
	await _setup()
	var keeper := world.find_child("RoundKeeper", true, false)
	check(not keeper.get(&"enabled"), "set-up: no round")
	check(board.cards.all(func(card: ObjectiveCard) -> bool: return card != null), "three cards are dealt anyway")
	check(board.is_in_group(ObjectiveBoard.GROUP), "the board is in its group, for the cockpit")
	check_equal(board.get_card(ObjectiveCard.Tier.EASY).count, 5, "the easy card asks for the cloud threshold")


func test_a_sculpture_becomes_a_cloud_only_by_meeting_a_card() -> void:
	await _setup()
	var easy := ObjectiveDeck.make_count(5)
	board.set_cards([easy, null, null])
	var met := watch(EventBus.objective_met)
	var mass := await _make_sculpture([SLAB, OTHER, THIRD, LION])
	check(not mass.is_cloud, "4 items don't meet a card of 5")
	await wait_seconds(0.4)
	check_equal(board.get_percent(ObjectiveCard.Tier.EASY), 80, "the card reads 80%")
	await _add_to(mass, TREE)
	check(mass.is_cloud, "the 5th makes it a cloud")
	check_equal(board.points, 1, "the easy card pays 1")
	check(met.size() == 1 and met[0][0] == mass and met[0][1] == [easy], "objective_met fires with the card")
	var next := board.get_card(ObjectiveCard.Tier.EASY)
	check(next != null and next != easy and next.count == 5, "a new easy card takes its place")
	check_equal(mass.get_meta(ObjectiveBoard.POINTS_META), 1, "the cloud keeps what it paid")


func test_a_loose_combined_object_is_a_sculpture() -> void:
	await _setup()
	board.set_cards([ObjectiveDeck.make_count(10), ObjectiveDeck.make_one_model(SLAB, 3), null])
	var a := spawn_object(SLAB, AREA)
	var b := spawn_object(SLAB, AREA + Vector3(8.0, 0.0, 0.0))
	var c := spawn_object(SLAB, AREA + Vector3(16.0, 0.0, 0.0))
	var formed := watch(EventBus.cloud_formed)
	for hit in manager.hits_to_fuse:
		b.body_entered.emit(a)
	await wait_physics(3)
	var combined: RigidBody3D = a if is_instance_valid(a) and not a.is_queued_for_deletion() else b
	check_equal(ObjectParts.of(combined).count(), 2, "set-up: two slabs combined, loose")
	check(formed.is_empty(), "a slab of 2 doesn't meet a card of 3")
	for hit in manager.hits_to_fuse:
		c.body_entered.emit(combined)
	await wait_physics(3)
	check_equal(formed.size(), 1, "a slab of 3 meets it: wrapped in a sculpture that becomes a cloud")
	if formed.size() == 1:
		var cloud: SculptureMass = formed[0][0]
		check(cloud.is_cloud and cloud.pieces.size() == 1 and cloud.get_part_count() == 3, "the cloud is the one slab of 3")
	check_equal(board.points, 2, "the medium card pays 2")


func test_a_sculpture_meeting_two_cards_pays_both() -> void:
	await _setup()
	var easy := ObjectiveDeck.make_count(3)
	var medium := ObjectiveDeck.make_one_model(LION, 3)
	var hard := ObjectiveDeck.make_group(&"Geometry", 3)
	board.set_cards([easy, medium, hard])
	var mass := await _make_sculpture([SLAB, OTHER, THIRD], [&"Geometry", &"Geometry", &"Geometry"])
	check(mass.is_cloud, "3 geometric objects meet the easy and hard cards")
	check_equal(board.points, 4, "and pay both: 1 + 3, not the medium card they didn't meet")
	var olds: Array[ObjectiveCard] = [easy, medium, hard]
	for tier in 3:
		var card := board.get_card(tier)
		check(card != null and card != olds[tier] and card.tier == tier, "every card is reset, the medium one too, by a card of its own tier (tier %d)" % tier)
		if tier != ObjectiveCard.Tier.EASY and card:
			check(not card.is_like(olds[tier]), "never like the old one (%s after %s)" % [card.title, olds[tier].title])


func test_a_cloud_whose_cards_were_swept_away_resets_nothing() -> void:
	await _setup()
	var easy := ObjectiveDeck.make_count(10)
	board.set_cards([easy, null, null])
	var mass := await _make_sculpture([SLAB, OTHER, THIRD])
	check(not mass.is_cloud, "set-up: 3 items meet no card")
	# As if another cloud had met this card and reset the board first, in the same frame.
	var swept: Array[ObjectiveCard] = [ObjectiveDeck.make_count(3)]
	mass.set_meta(ObjectiveBoard.CARDS_META, swept)
	var met := watch(EventBus.objective_met)
	board.call(&"_on_cloud_formed", mass)
	check_equal(board.points, 1, "the cloud still pays its card")
	check(board.get_card(ObjectiveCard.Tier.EASY) == easy, "but the board isn't reset a second time")
	check_equal(met.size(), 1, "the card is still reported met")


func test_a_new_card_already_met_makes_its_cloud() -> void:
	await _setup()
	board.set_cards([ObjectiveDeck.make_count(10), null, null])
	var mass := await _make_sculpture([SLAB, OTHER, THIRD], [&"Geometry", &"Geometry", &"Geometry"])
	check(not mass.is_cloud, "set-up: 3 items meet no card")
	board.set_cards([ObjectiveDeck.make_count(10), null, ObjectiveDeck.make_group(&"Geometry", 3)])
	await wait_physics(2)
	check(mass.is_cloud, "a new card it already meets makes it a cloud")
	check_equal(board.points, 3, "and pays")


func test_the_cards_grow_with_the_easy_count() -> void:
	await _setup()
	var named := ObjectiveDeck.make_named(PackedStringArray([LION, TREE, SLAB]), PackedInt32Array([4, 8, 2]), ObjectiveDeck.get_share(5))
	board.set_cards([ObjectiveDeck.make_count(5), ObjectiveDeck.make_one_model(SLAB, 4), named])
	manager.cloud_threshold_count = 100
	await wait_physics(1)
	check_equal(board.get_card(ObjectiveCard.Tier.EASY).count, 100, "the easy card follows the cloud size")
	check_equal(board.get_card(ObjectiveCard.Tier.MEDIUM).count, 80, "the medium card asks for 80% of it")
	check_equal(named.counts, PackedInt32Array([23, 46, 11]), "the hard card asks for bigger objects")


func test_the_round_counts_the_points() -> void:
	await _setup(true)
	var keeper := world.find_child("RoundKeeper", true, false)
	manager.cloud_threshold_count = 5
	board.set_cards([ObjectiveDeck.make_count(3), null, null])
	await wait_physics(1)
	var mass := await _make_sculpture([SLAB, OTHER, THIRD])
	check(mass.is_cloud, "set-up: a cloud of 3")
	check_equal(keeper.call(&"get_points"), 1, "the round counts the points")
	await wait_frames(2)
	var interiors := world.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is ShipInterior)
	if check(not interiors.is_empty(), "set-up: the cockpit"):
		check_equal((interiors[0] as ShipInterior).round_label.text, "clouds 1  ·  1 pts", "the round gauge shows the clouds and points")


func test_rings_come_only_with_a_ring_card() -> void:
	await _setup()
	var shaper := _get_shaper()
	board.set_cards([ObjectiveDeck.make_count(40), null, null])
	var mass := await _make_sculpture([SLAB, OTHER])
	await wait_seconds(0.3)
	check(shaper.get_target(mass) == null, "no ring without a ring card")
	board.set_cards([ObjectiveDeck.make_count(40), null, ObjectiveDeck.make_rings(SHAPE_L, 3)])
	check(await wait_until(func() -> bool: return shaper.get_target(mass) != null, 3.0), "a ring card brings a ring, on a sculpture of just 2 objects")
	board.set_cards([ObjectiveDeck.make_count(40), null, ObjectiveDeck.make_group(&"Animals", 30)])
	await wait_physics(2)
	check(shaper.get_target(mass) == null, "and the ring goes when the hard card isn't a ring card")


func test_the_third_ring_hit_makes_the_cloud_in_the_cards_shape() -> void:
	await _setup()
	var shaper := _get_shaper()
	board.set_cards([ObjectiveDeck.make_count(40), null, ObjectiveDeck.make_rings(SHAPE_L, 3)])
	var mass := await _make_sculpture([SLAB, OTHER, THIRD])
	for hit in 2:
		await _hit_ring(shaper, mass)
	check(mass.shape == SHAPE_L, "each hit steps toward the ring card's shape")
	check(not mass.is_cloud and mass.shape_hits == 2, "2 hits don't meet a card of 3")
	await wait_seconds(0.4)
	check_equal(board.get_percent(ObjectiveCard.Tier.HARD), 66, "the card reads 66%")
	await _hit_ring(shaper, mass)
	check(not mass.is_cloud and shaper.is_gliding(mass), "the 3rd hit's step glides first")
	check(await wait_until(func() -> bool: return mass.is_cloud, 3.0), "then the cloud forms")
	check_equal(board.points, 3, "and the ring card pays 3")


func test_hits_are_kept_when_the_ring_card_changes() -> void:
	await _setup()
	var shaper := _get_shaper()
	board.set_cards([ObjectiveDeck.make_count(40), null, ObjectiveDeck.make_rings(SHAPE_L, 3)])
	var mass := await _make_sculpture([SLAB, OTHER, THIRD])
	for hit in 2:
		await _hit_ring(shaper, mass)
	await wait_until(func() -> bool: return not shaper.is_gliding(mass), 3.0)
	board.set_cards([ObjectiveDeck.make_count(40), null, ObjectiveDeck.make_rings(SHAPE_T, 3)])
	await wait_physics(2)
	check(mass.shape == SHAPE_L and mass.shape_hits == 2 and not mass.is_cloud, "a new ring card moves nothing and keeps the hits")
	await _hit_ring(shaper, mass)
	check(mass.shape == SHAPE_T, "the next hit turns it toward the new card's shape")
	check(await wait_until(func() -> bool: return mass.is_cloud, 3.0), "and, its 3rd, makes the cloud")


func _get_shaper() -> SculptureShaper:
	var shaper := world.find_child("SculptureShaper", true, false) as SculptureShaper
	shaper.target_respawn_delay = 0.2
	shaper.step_time = 0.3
	manager.detach_interval = 0.0
	return shaper


## Waits for [param mass]'s ring, then hits it (as F10 does, without an object).
func _hit_ring(shaper: SculptureShaper, mass: SculptureMass) -> void:
	await wait_until(func() -> bool: return shaper.get_target(mass) != null, 3.0)
	shaper.hit_target(mass)


## A sculpture of the objects at [param paths], fused in a row, each in its group from [param groups].
func _make_sculpture(paths: Array, groups: Array = []) -> SculptureMass:
	var bodies: Array[RigidBody3D] = []
	for i in paths.size():
		var body := spawn_object(paths[i], AREA + Vector3(i * 8.0, 0.0, 0.0))
		if i < groups.size():
			body.set_meta(ObjectCatalog.GROUP_META, groups[i])
		bodies.append(body)
	var fused := watch(EventBus.object_fused)
	for hit in manager.hits_to_fuse:
		bodies[1].body_entered.emit(bodies[0])
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	for i in range(2, bodies.size()):
		for hit in manager.hits_to_fuse:
			bodies[i].body_entered.emit(mass)
		await wait_physics(2)
	return mass


func _add_to(mass: SculptureMass, path: String) -> void:
	var body := spawn_object(path, mass.global_position + Vector3(0.0, 12.0, 0.0))
	for hit in manager.hits_to_fuse:
		body.body_entered.emit(mass)
	await wait_physics(2)
