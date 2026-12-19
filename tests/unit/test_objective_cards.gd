extends "res://tests/test_case.gd"

## The objective cards' rules and the deck that deals them (Objectives Design Doc §4–5, plan
## 2026-12-17-objective-cards): each kind met or not by a sculpture's contents, its progress, a
## combined object counting as its parts; medium and hard asking for 80% of the easy count, shrinking
## to fit early and growing late by bigger counts; groups never Unsorted; a new deal never like the
## card it replaces (plan 2026-12-19-reset-cards-on-met).

const CATALOG := "res://data/object_catalog.tres"
const SHAPE := preload("res://data/sculpture_shapes/l.tres")
const LION := "res://scenes/objects/rigid/Leone_01_rigid.tscn"
const TREE := "res://scenes/objects/rigid/Tree_Stock_01_rigid.tscn"
const CUBE := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"
const WALL := "res://scenes/objects/rigid/BrickWall_01_rigid.tscn"
const SHAPE_T := preload("res://data/sculpture_shapes/t.tres")


func _contents() -> SculptureContents:
	return SculptureContents.new()


func test_a_count_card_counts_every_part() -> void:
	var card := ObjectiveDeck.make_count(5)
	var four := _contents().add(LION, &"Animals").add(TREE, &"Nature", 3)
	check(not card.is_met_by(four), "4 items don't meet a card of 5")
	check_equal(card.get_percent(four), 80, "they're 80% of the way")
	four.add(WALL, &"Architecture")
	check(card.is_met_by(four), "a 5th item meets it, a combined object counting as all its parts")
	check_equal(card.get_percent(four), 100, "met is 100%")
	check_equal([card.tier, card.title, card.points], [ObjectiveCard.Tier.EASY, "FAIR", 1], "an easy card, FAIR, worth 1")


func test_a_one_model_card_wants_that_model_only() -> void:
	var card := ObjectiveDeck.make_one_model(LION, 4)
	var lions := _contents().add(LION, &"Animals", 3)
	check_equal(card.get_percent(lions), 75, "a lion grown from 3 is 75% of 4 lions")
	lions.add(LION, &"Animals")
	check(card.is_met_by(lions), "4 lions' worth meets it, combined or not")
	lions.add(TREE, &"Nature")
	check(not card.is_met_by(lions) and card.get_percent(lions) == 0, "one stray object of another model spoils it")
	var loose := _contents().add(LION, &"Animals", 4)
	check(loose.is_sculpture() and card.is_met_by(loose), "one combined lion of 4 is a sculpture and meets it")
	check(not _contents().add(LION, &"Animals").is_sculpture(), "a single uncombined object isn't a sculpture")
	check_equal([card.tier, card.title, card.points], [ObjectiveCard.Tier.MEDIUM, "HAIL", 2], "a medium card, HAIL, worth 2")


func test_a_named_card_wants_each_object_grown() -> void:
	var card := ObjectiveDeck.make_named(PackedStringArray([LION, TREE, CUBE]), PackedInt32Array([1, 2, 1]), 4)
	check_equal(card.counts, PackedInt32Array([1, 2, 1]), "set-up: a lion, a tree of 2, a cube")
	var sculpture := _contents().add(LION, &"Animals").add(TREE, &"Nature").add(TREE, &"Nature").add(CUBE, &"Geometry")
	check(not card.is_met_by(sculpture), "two separate trees aren't one tree grown from 2")
	check_equal(card.get_percent(sculpture), 75, "3 of the 4 items are there")
	sculpture.add(TREE, &"Nature", 2).add(WALL, &"Architecture")
	check(card.is_met_by(sculpture), "a tree of 2 meets it, other objects allowed")
	check_equal([card.title, card.points, card.get_total()], ["FRONT", 3, 4], "FRONT, worth 3, 4 items in all")


func test_a_big_and_small_card_wants_one_big_object_and_singles() -> void:
	var card := ObjectiveDeck.make_big_and_small(10)
	check_equal([card.count, card.singles], [6, 4], "set-up: 60% in one big object, the rest singles")
	var sculpture := _contents().add(WALL, &"Architecture", 6).add(LION, &"Animals").add(TREE, &"Nature").add(CUBE, &"Geometry")
	check(not card.is_met_by(sculpture), "3 singles aren't 4")
	check_equal(card.get_percent(sculpture), 90, "9 of 10")
	sculpture.add(LION, &"Animals", 2)
	check(not card.is_met_by(sculpture), "a combined object isn't a single")
	sculpture.add(LION, &"Animals")
	check(card.is_met_by(sculpture), "a 4th single meets it, any models")
	var small := ObjectiveDeck.make_big_and_small(2)
	var two_singles := _contents().add(LION, &"Animals").add(TREE, &"Nature").add(CUBE, &"Geometry")
	check(not small.is_met_by(two_singles), "the big object isn't counted as a single too")
	check_equal(small.title, "THUNDERHEAD", "named THUNDERHEAD")


func test_a_group_card_wants_that_group_only() -> void:
	var card := ObjectiveDeck.make_group(&"Animals", 3)
	var animals := _contents().add(LION, &"Animals", 2).add("res://scenes/objects/rigid/Bull_01_rigid.tscn", &"Animals")
	check(card.is_met_by(animals), "3 items, all animals, meet it")
	animals.add(TREE, &"Nature")
	check(not card.is_met_by(animals), "a tree spoils it")
	check_equal(card.title, "ANIMALS", "named after its group")


func test_a_ring_card_counts_hits() -> void:
	var card := ObjectiveDeck.make_rings(SHAPE, 3)
	var sculpture := _contents().add(LION, &"Animals").add(TREE, &"Nature")
	sculpture.ring_hits = 2
	check(not card.is_met_by(sculpture) and card.get_percent(sculpture) == 66, "2 of 3 hits: 66%")
	sculpture.ring_hits = 3
	check(card.is_met_by(sculpture), "the 3rd hit meets it")
	check_equal([card.title, card.shape], ["GUST", SHAPE], "GUST, with its shape")


func test_medium_and_hard_ask_for_80_percent() -> void:
	check_equal([ObjectiveDeck.get_share(5), ObjectiveDeck.get_share(10), ObjectiveDeck.get_share(15), ObjectiveDeck.get_share(100)], [4, 8, 12, 80], "80% of the easy count, rounded down")
	check_equal(ObjectiveDeck.get_medium_count(2), 2, "a medium card asks for at least 2, so its object is grown")


func test_recipes_shrink_to_fit_and_grow_by_bigger_counts() -> void:
	check_equal(ObjectiveDeck.scale_counts(PackedInt32Array([4, 8, 2]), 4), PackedInt32Array([1, 2, 1]), "4 / 8 / 2 at 4 items: 1 / 2 / 1")
	check_equal(ObjectiveDeck.scale_counts(PackedInt32Array([4, 8, 2]), 80), PackedInt32Array([23, 46, 11]), "and at 80 items: 23 / 46 / 11")
	check_equal(ObjectiveDeck.scale_counts(PackedInt32Array([4, 8, 2]), 2), PackedInt32Array([1, 1, 1]), "never under 1 each")
	var problems: Array[String] = []
	for proportions: Array in ObjectiveDeck.NAMED_TEMPLATES:
		for total in [3, 4, 7, 12, 31, 80, 113]:
			var counts := ObjectiveDeck.scale_counts(PackedInt32Array(proportions), total)
			var sum := 0
			for value in counts:
				sum += value
			if sum != total or counts.size() != proportions.size():
				problems.append("%s at %d gave %s" % [proportions, total, counts])
	check(problems.is_empty(), "every template adds up to the total it's scaled to (%s)" % [problems])


func test_a_new_deal_is_never_like_the_old_card() -> void:
	check(ObjectiveDeck.make_one_model(LION, 4).is_like(ObjectiveDeck.make_one_model(LION, 12)), "the same model at another count is alike")
	check(not ObjectiveDeck.make_one_model(LION, 4).is_like(ObjectiveDeck.make_one_model(TREE, 4)), "another model isn't")
	var named := ObjectiveDeck.make_named(PackedStringArray([LION, TREE, CUBE]), PackedInt32Array([1, 2, 1]), 4)
	check(named.is_like(ObjectiveDeck.make_named(PackedStringArray([CUBE, LION, TREE]), PackedInt32Array([1, 1, 2]), 4)), "the same named models in another order are alike")
	check(not named.is_like(ObjectiveDeck.make_named(PackedStringArray([LION, TREE, WALL]), PackedInt32Array([1, 2, 1]), 4)), "one other model isn't")
	check(not ObjectiveDeck.make_group(&"Animals", 4).is_like(ObjectiveDeck.make_group(&"Nature", 4)), "another group isn't")
	check(not ObjectiveDeck.make_rings(SHAPE, 3).is_like(ObjectiveDeck.make_rings(SHAPE_T, 3)), "another shape isn't")
	check(not ObjectiveDeck.make_count(4).is_like(ObjectiveDeck.make_one_model(LION, 4)), "another kind isn't")
	check(ObjectiveDeck.make_count(5).is_like(ObjectiveDeck.make_count(10)), "two count cards are always alike")

	var deck := ObjectiveDeck.new(load(CATALOG) as ObjectCatalog, [SHAPE, SHAPE_T] as Array[SculptureShape], 11)
	var repeats: Array[String] = []
	for tier: ObjectiveCard.Tier in [ObjectiveCard.Tier.MEDIUM, ObjectiveCard.Tier.HARD]:
		var old := deck.deal(tier, 15)
		for i in 100:
			var card := deck.deal_unlike(tier, 15, old)
			if card == null or card.tier != tier or card.is_like(old):
				repeats.append("%s after %s" % [card.title if card else "nothing", old.title])
			old = card
	check(repeats.is_empty(), "a medium or hard card is never dealt again like the one it replaces (%s)" % [repeats])
	var easy := deck.deal_unlike(ObjectiveCard.Tier.EASY, 20, ObjectiveDeck.make_count(15))
	check_equal([easy.kind, easy.count], [ObjectiveCard.Kind.COUNT, 20], "the easy card is always a count: only its count changes")


func test_the_deck_deals_every_tier() -> void:
	var deck := ObjectiveDeck.new(load(CATALOG) as ObjectCatalog, [SHAPE] as Array[SculptureShape], 7)
	var easy := deck.deal(ObjectiveCard.Tier.EASY, 15)
	check_equal([easy.kind, easy.count], [ObjectiveCard.Kind.COUNT, 15], "easy: the easy count itself")
	var medium := deck.deal(ObjectiveCard.Tier.MEDIUM, 15)
	check(medium.kind == ObjectiveCard.Kind.ONE_MODEL and medium.count == 12 and deck.models.has(medium.models[0]), "medium: a catalog model, 80% of 15")
	check(not deck.group_models.has(ObjectCatalog.DEFAULT_GROUP), "Unsorted is never a group card's group")
	var catalog := load(CATALOG) as ObjectCatalog
	var wrong_lists: Array[String] = []
	for group: StringName in deck.group_models:
		var listed: PackedStringArray = deck.group_models[group]
		if listed.is_empty() or Array(listed).any(func(path: String) -> bool: return catalog.get_group(load(path)) != group):
			wrong_lists.append(String(group))
	check(not deck.group_models.is_empty() and wrong_lists.is_empty(), "each group lists its own models, for the cards' pictures (not: %s)" % [wrong_lists])
	var kinds_seen := {}
	var problems: Array[String] = []
	for easy_count in [5, 10, 15, 40, 100]:
		for i in 40:
			var card := deck.deal(ObjectiveCard.Tier.HARD, easy_count)
			kinds_seen[card.kind] = true
			if card.tier != ObjectiveCard.Tier.HARD or card.points != 3:
				problems.append("not a hard card")
			if card.kind != ObjectiveCard.Kind.RINGS and card.get_total() > maxi(ObjectiveDeck.get_share(easy_count), 3):
				problems.append("%s totals %d at easy %d" % [card.title, card.get_total(), easy_count])
			if card.kind == ObjectiveCard.Kind.NAMED and (card.models.size() != 3 or card.models[0] == card.models[1] or card.models[1] == card.models[2] or card.models[0] == card.models[2]):
				problems.append("named models %s" % [card.models])
			if card.kind == ObjectiveCard.Kind.GROUP and card.title != String(card.group).to_upper():
				problems.append("group card %s named %s" % [card.group, card.title])
			if card.kind == ObjectiveCard.Kind.RINGS and (card.count != ObjectiveDeck.RING_HITS or card.shape != SHAPE):
				problems.append("ring card %d hits" % card.count)
	check(problems.is_empty(), "hard cards fit under 80%% of the easy count, name 3 different models, and are named after their group (%s)" % [problems])
	check_equal(kinds_seen.size(), 4, "all four hard kinds come up")


func test_a_card_grows_with_the_easy_count() -> void:
	var card := ObjectiveDeck.make_named(PackedStringArray([LION, TREE, CUBE]), PackedInt32Array([4, 8, 2]), ObjectiveDeck.get_share(5))
	check_equal(card.counts, PackedInt32Array([1, 2, 1]), "set-up: at the first cloud, 1 / 2 / 1")
	ObjectiveDeck.rescale(card, 100)
	check_equal(card.counts, PackedInt32Array([23, 46, 11]), "at easy 100 the same models ask for 23 / 46 / 11")
	check_equal(card.models, PackedStringArray([LION, TREE, CUBE]), "keeping its models")
	var easy := ObjectiveDeck.make_count(5)
	ObjectiveDeck.rescale(easy, 10)
	check_equal(easy.count, 10, "the easy card follows the easy count")
	var rings := ObjectiveDeck.make_rings(SHAPE, 3)
	ObjectiveDeck.rescale(rings, 100)
	check_equal(rings.count, 3, "a ring card keeps its 3 hits")
