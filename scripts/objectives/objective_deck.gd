class_name ObjectiveDeck
extends RefCounted

## Deals the forecast board's cards (Objectives Design Doc §5, plan
## claude/plans/2026-12-17-objective-cards-plan.md), from the object catalog, for an easy count (the
## cloud size the round is at):
## - Easy: a count of exactly the easy count.
## - Medium: one model, any in the catalog, [constant SHARE] of the easy count (at least
##   [constant MIN_GROWN], so it's grown).
## - Hard: one of [member hard_kinds], equally likely: named objects (each grown), one big object among
##   single ones, a catalog group (never Unsorted), or ring hits on a shape. The item cards total
##   [constant SHARE] of the easy count: a recipe's counts are all scaled by the same share
##   ([method scale_counts]), so early in a round they shrink (at least 1 each) and late they ask for
##   bigger objects, never more of them.
## A dealt card grows with the easy count ([method rescale]). A plain class.

## Medium and hard cards ask for this share of the easy count, so a sculpture meets them before it
## reaches the easy card.
const SHARE := 0.8
## The fewest items a medium card asks for: one object, grown from two.
const MIN_GROWN := 2
## Ring hits a ring card asks for.
const RING_HITS := 3
## Named objects on a NAMED card, at most.
const NAMED_COUNT := 3
## The proportions a NAMED card's counts are scaled from.
const NAMED_TEMPLATES := [[4, 8, 2], [2, 6, 4], [6, 3, 3], [5, 5, 2], [3, 6, 3]]
## The big object's share of a BIG_AND_SMALL card's items; the rest are single objects.
const BIG_SHARE := 0.6
## Deals [method deal_unlike] tries before it gives up and lets a card repeat (a deck with nothing
## else to deal).
const REDEALS := 20
## Points each tier pays.
const POINTS: Array[int] = [1, 2, 3]

var rng := RandomNumberGenerator.new()
## Every catalog model with a scene (scene paths).
var models: PackedStringArray = PackedStringArray()
## Each catalog group's models, Unsorted left out: group -> PackedStringArray.
var group_models: Dictionary = {}
## The shapes a ring card picks from.
var shapes: Array[SculptureShape] = []
## The hard kinds dealt, each equally likely.
var hard_kinds: Array[ObjectiveCard.Kind] = [ObjectiveCard.Kind.NAMED, ObjectiveCard.Kind.BIG_AND_SMALL,
		ObjectiveCard.Kind.GROUP, ObjectiveCard.Kind.RINGS]


## A deck dealing from [param catalog]'s objects and [param shape_list]'s shapes. A
## [param seed_value] of 0 or more deals the same cards every time (tests).
func _init(catalog: ObjectCatalog = null, shape_list: Array[SculptureShape] = [], seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	if catalog:
		for entry in catalog.get_usable_entries():
			var path := entry.scene.resource_path
			models.append(path)
			if entry.group == ObjectCatalog.DEFAULT_GROUP:
				continue
			# A packed array is copied out of the dictionary: append, then put it back.
			var in_group: PackedStringArray = group_models.get(entry.group, PackedStringArray())
			in_group.append(path)
			group_models[entry.group] = in_group
	for shape in shape_list:
		if shape:
			shapes.append(shape)


## A new card of [param tier] for [param easy_count].
func deal(tier: ObjectiveCard.Tier, easy_count: int) -> ObjectiveCard:
	match tier:
		ObjectiveCard.Tier.MEDIUM:
			if models.is_empty():
				return null
			return make_one_model(_pick(models), get_medium_count(easy_count))
		ObjectiveCard.Tier.HARD:
			var kinds := get_hard_kinds()
			if kinds.is_empty():
				return null
			return deal_hard(kinds[rng.randi_range(0, kinds.size() - 1)], easy_count)
	return make_count(easy_count)


## A new card of [param tier] for [param easy_count], never like [param old]
## ([method ObjectiveCard.is_like]) unless the deck has nothing else to deal: when every card is reset
## after one is met, no tier shows the same card again. The easy card is always a count, so only its
## count can change.
func deal_unlike(tier: ObjectiveCard.Tier, easy_count: int, old: ObjectiveCard) -> ObjectiveCard:
	var card := deal(tier, easy_count)
	if old == null or tier == ObjectiveCard.Tier.EASY:
		return card
	for i in REDEALS:
		if card == null or not card.is_like(old):
			break
		card = deal(tier, easy_count)
	return card


## The hard kinds this deck can deal: [member hard_kinds], leaving out those it has nothing for (no
## shapes for rings, no groups, no models).
func get_hard_kinds() -> Array[ObjectiveCard.Kind]:
	var kinds: Array[ObjectiveCard.Kind] = []
	for kind in hard_kinds:
		var possible := not models.is_empty()
		if kind == ObjectiveCard.Kind.GROUP:
			possible = not group_models.is_empty()
		elif kind == ObjectiveCard.Kind.RINGS:
			possible = not shapes.is_empty()
		if possible:
			kinds.append(kind)
	return kinds


## A new hard card of [param kind] for [param easy_count].
func deal_hard(kind: ObjectiveCard.Kind, easy_count: int) -> ObjectiveCard:
	var total := get_share(easy_count)
	match kind:
		ObjectiveCard.Kind.NAMED:
			var picked := _shuffled(models).slice(0, NAMED_COUNT)
			var proportions: Array = NAMED_TEMPLATES[rng.randi_range(0, NAMED_TEMPLATES.size() - 1)]
			return make_named(picked, PackedInt32Array(proportions.slice(0, picked.size())), total)
		ObjectiveCard.Kind.BIG_AND_SMALL:
			return make_big_and_small(total)
		ObjectiveCard.Kind.GROUP:
			var groups := group_models.keys()
			return make_group(groups[rng.randi_range(0, groups.size() - 1)], total)
		ObjectiveCard.Kind.RINGS:
			return make_rings(shapes[rng.randi_range(0, shapes.size() - 1)], RING_HITS)
	return null


## Grows (or shrinks) [param card] to [param easy_count], keeping its models, group or shape.
static func rescale(card: ObjectiveCard, easy_count: int) -> void:
	if card == null:
		return
	match card.kind:
		ObjectiveCard.Kind.COUNT:
			card.count = maxi(easy_count, 1)
		ObjectiveCard.Kind.ONE_MODEL:
			card.count = get_medium_count(easy_count)
		ObjectiveCard.Kind.NAMED:
			card.counts = scale_counts(card.template, get_share(easy_count))
		ObjectiveCard.Kind.BIG_AND_SMALL:
			_split_big_and_small(card, get_share(easy_count))
		ObjectiveCard.Kind.GROUP:
			card.count = maxi(get_share(easy_count), MIN_GROWN)


## [constant SHARE] of [param easy_count], rounded down, at least 1.
static func get_share(easy_count: int) -> int:
	return maxi(floori(easy_count * SHARE + 0.0001), 1)


## Items a medium card asks for at [param easy_count].
static func get_medium_count(easy_count: int) -> int:
	return maxi(get_share(easy_count), MIN_GROWN)


## [param proportions] scaled by one share so they add up to [param total], each at least 1 (so they
## add up to more when there are more entries than [param total]). Rounding goes to the largest
## remainders.
static func scale_counts(proportions: PackedInt32Array, total: int) -> PackedInt32Array:
	var result := PackedInt32Array()
	if proportions.is_empty():
		return result
	var weight := 0
	for value in proportions:
		weight += maxi(value, 1)
	var target := maxi(total, proportions.size())
	var remainders: Array[float] = []
	var sum := 0
	for value in proportions:
		var raw := float(maxi(value, 1)) * target / weight
		var whole := maxi(floori(raw), 1)
		result.append(whole)
		remainders.append(raw - floorf(raw))
		sum += whole
	var order := range(proportions.size())
	order.sort_custom(func(a: int, b: int) -> bool: return remainders[a] > remainders[b] if remainders[a] != remainders[b] else proportions[a] > proportions[b])
	var step := 0
	while sum < target:
		result[order[step % order.size()]] += 1
		sum += 1
		step += 1
	while sum > target:
		var largest := 0
		for index in result.size():
			if result[index] > result[largest]:
				largest = index
		if result[largest] <= 1:
			break
		result[largest] -= 1
		sum -= 1
	return result


# ==============================================================================
# MAKING CARDS
# ==============================================================================

## An easy card: any sculpture of [param items] items.
static func make_count(items: int) -> ObjectiveCard:
	var card := _make(ObjectiveCard.Tier.EASY, ObjectiveCard.Kind.COUNT, "FAIR")
	card.count = maxi(items, 1)
	return card


## A medium card: a sculpture of [param model] only, [param items] items.
static func make_one_model(model: String, items: int) -> ObjectiveCard:
	var card := _make(ObjectiveCard.Tier.MEDIUM, ObjectiveCard.Kind.ONE_MODEL, "HAIL")
	card.models = PackedStringArray([model])
	card.count = maxi(items, 1)
	return card


## A hard card: one object of each of [param named_models], their counts [param proportions] scaled
## to [param total].
static func make_named(named_models: PackedStringArray, proportions: PackedInt32Array, total: int) -> ObjectiveCard:
	var card := _make(ObjectiveCard.Tier.HARD, ObjectiveCard.Kind.NAMED, "FRONT")
	card.models = named_models
	card.template = proportions
	card.counts = scale_counts(proportions, total)
	return card


## A hard card: one object of any model of [constant BIG_SHARE] of [param total] items (at least
## [constant MIN_GROWN]), and the rest single objects (at least 1).
static func make_big_and_small(total: int) -> ObjectiveCard:
	var card := _make(ObjectiveCard.Tier.HARD, ObjectiveCard.Kind.BIG_AND_SMALL, "THUNDERHEAD")
	_split_big_and_small(card, total)
	return card


## A hard card: a sculpture of [param group_name]'s models only, [param items] items.
static func make_group(group_name: StringName, items: int) -> ObjectiveCard:
	var card := _make(ObjectiveCard.Tier.HARD, ObjectiveCard.Kind.GROUP, String(group_name).to_upper())
	card.group = group_name
	card.count = maxi(items, MIN_GROWN)
	return card


## A hard card: [param hits] ring hits, the targets building [param ring_shape].
static func make_rings(ring_shape: SculptureShape, hits: int) -> ObjectiveCard:
	var card := _make(ObjectiveCard.Tier.HARD, ObjectiveCard.Kind.RINGS, "GUST")
	card.shape = ring_shape
	card.count = maxi(hits, 1)
	return card


static func _make(tier: ObjectiveCard.Tier, kind: ObjectiveCard.Kind, title: String) -> ObjectiveCard:
	var card := ObjectiveCard.new()
	card.tier = tier
	card.kind = kind
	card.title = title
	card.points = POINTS[tier]
	return card


static func _split_big_and_small(card: ObjectiveCard, total: int) -> void:
	card.count = maxi(roundi(total * BIG_SHARE), MIN_GROWN)
	card.singles = maxi(total - card.count, 1)


func _pick(from: PackedStringArray) -> String:
	return from[rng.randi_range(0, from.size() - 1)]


func _shuffled(from: PackedStringArray) -> PackedStringArray:
	var copy := from.duplicate()
	for index in range(copy.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held := copy[index]
		copy[index] = copy[other]
		copy[other] = held
	return copy
