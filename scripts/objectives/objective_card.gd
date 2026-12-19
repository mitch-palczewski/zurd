class_name ObjectiveCard
extends RefCounted

## One objective card on the forecast board (Objectives Design Doc §5, plan
## claude/plans/2026-12-17-objective-cards-plan.md): a recipe a sculpture can meet. The moment a
## sculpture meets a card it becomes a cloud and the card pays its points. Each card reads a
## sculpture's [SculptureContents]; [method get_progress] says how close it is, from 0 to 1, and a
## card is met at 1. The [ObjectiveDeck] deals cards. A plain class.
##
## | Kind          | Met when the sculpture…                                                      |
## |---------------|------------------------------------------------------------------------------|
## | COUNT         | holds at least [member count] items                                          |
## | ONE_MODEL     | holds only [member models]'s one model, at least [member count] items        |
## | NAMED         | holds one object of each of [member models] of at least its [member counts]  |
## | BIG_AND_SMALL | holds one object of [member count] items or more, and [member singles] other single objects |
## | GROUP         | holds only [member group]'s models, at least [member count] items            |
## | RINGS         | has had at least [member count] ring hits                                    |
##
## An item is a part: a combined object counts as every object it was made from. NAMED and
## BIG_AND_SMALL allow other objects too.

enum Tier { EASY, MEDIUM, HARD }
enum Kind { COUNT, ONE_MODEL, NAMED, BIG_AND_SMALL, GROUP, RINGS }

var tier: Tier = Tier.EASY
var kind: Kind = Kind.COUNT
## The card's name in its header: a weather word, or the group's name on a group card.
var title: String = ""
var points: int = 1
## Items the card asks for (COUNT, ONE_MODEL, GROUP), the big object's items (BIG_AND_SMALL), or ring
## hits (RINGS).
var count: int = 0
## The model ONE_MODEL asks for, or the models NAMED asks for (scene paths).
var models: PackedStringArray = PackedStringArray()
## NAMED: the items each of [member models] must have, in order.
var counts: PackedInt32Array = PackedInt32Array()
## NAMED: the proportions [member counts] were scaled from, kept so the card can grow with the easy
## count.
var template: PackedInt32Array = PackedInt32Array()
## BIG_AND_SMALL: single, uncombined objects asked for besides the big one.
var singles: int = 0
## GROUP: the catalog group.
var group: StringName = &""
## RINGS: the shape the sculpture's targets build.
var shape: SculptureShape


## How close [param contents] are to meeting this card, from 0 to 1.
func get_progress(contents: SculptureContents) -> float:
	match kind:
		Kind.COUNT:
			return _share(contents.get_part_count(), count)
		Kind.ONE_MODEL:
			if models.is_empty() or not contents.is_only_model(models[0]):
				return 0.0
			return _share(contents.get_part_count(), count)
		Kind.NAMED:
			var have := 0
			var need := 0
			for index in models.size():
				var wanted: int = counts[index] if index < counts.size() else 1
				have += mini(contents.get_biggest_of(models[index]), wanted)
				need += wanted
			return _share(have, need)
		Kind.BIG_AND_SMALL:
			var biggest := contents.get_biggest()
			if biggest == null:
				return 0.0
			var have := mini(biggest.parts, count) + mini(contents.count_singles(biggest), singles)
			return _share(have, count + singles)
		Kind.GROUP:
			if not contents.is_only_group(group):
				return 0.0
			return _share(contents.get_part_count(), count)
		Kind.RINGS:
			return _share(contents.ring_hits, count)
	return 0.0


## True when [param contents] meet this card.
func is_met_by(contents: SculptureContents) -> bool:
	return get_progress(contents) >= 1.0


## [method get_progress] in whole percent, rounded down, so 100 means met.
func get_percent(contents: SculptureContents) -> int:
	return floori(get_progress(contents) * 100.0 + 0.0001)


## True when [param other] asks for the same thing as this card, whatever the counts: the same kind
## and the same models (in any order), group and shape. Two count cards are always alike, and so are
## two big-and-small cards.
func is_like(other: ObjectiveCard) -> bool:
	if other == null or other.kind != kind or other.group != group or other.shape != shape:
		return false
	var mine := Array(models)
	var theirs := Array(other.models)
	mine.sort()
	theirs.sort()
	return mine == theirs


## Items the card asks for in all (for RINGS, its hits).
func get_total() -> int:
	match kind:
		Kind.NAMED:
			var total := 0
			for value in counts:
				total += value
			return total
		Kind.BIG_AND_SMALL:
			return count + singles
	return count


static func _share(have: int, need: int) -> float:
	if need <= 0:
		return 1.0
	return clampf(float(have) / need, 0.0, 1.0)
