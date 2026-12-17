class_name SculptureContents
extends RefCounted

## What a sculpture holds, as an objective card reads it (Objectives Design Doc §4, plan
## claude/plans/2026-12-17-objective-cards-plan.md): one item per object (its model, catalog group and
## parts, a combined object counting as every object it was made from) and its ring hits. Made from a
## [SculptureMass], or from one loose combined object, which counts as a sculpture too. Cards read only
## this, so their rules are tested without a world. A plain class.

## One object in the sculpture.
class Item:
	## The object's scene path: its model. Matching objects share it.
	var model: String
	var group: StringName
	## Launched objects' worth of matter in it: 1, or more for a combined object.
	var parts: int

	func _init(model_path: String, group_name: StringName, part_count: int) -> void:
		model = model_path
		group = group_name
		parts = part_count


var items: Array[Item] = []
## Target hits the sculpture has taken so far ([member SculptureMass.shape_hits]).
var ring_hits: int = 0


## The contents of [param mass]: its pieces and its ring hits.
static func of_mass(mass: SculptureMass) -> SculptureContents:
	var contents := SculptureContents.new()
	for piece in mass.pieces:
		if is_instance_valid(piece) and piece.parts:
			contents.add(piece.source_scene_path, ObjectCatalog.group_of(piece), piece.parts.count())
	contents.ring_hits = mass.shape_hits
	return contents


## The contents of loose [param body]: one item. A loose object is a sculpture only once it's combined
## ([method is_sculpture]).
static func of_body(body: RigidBody3D) -> SculptureContents:
	var contents := SculptureContents.new()
	contents.add(body.scene_file_path, ObjectCatalog.group_of(body), ObjectParts.of(body).count())
	return contents


## Adds an item; returns these contents, so a test can chain them.
func add(model: String, group: StringName, parts: int = 1) -> SculptureContents:
	items.append(Item.new(model, group, parts))
	return self


## True when these contents make a sculpture: two objects or more, or one combined object.
func is_sculpture() -> bool:
	return items.size() >= 2 or (items.size() == 1 and items[0].parts >= 2)


## Every item's parts added up: the sculpture's size as cards count it.
func get_part_count() -> int:
	var total := 0
	for item in items:
		total += item.parts
	return total


## True when every item is [param model] (and there's at least one).
func is_only_model(model: String) -> bool:
	return not items.is_empty() and items.all(func(item: Item) -> bool: return item.model == model)


## True when every item is in [param group] (and there's at least one).
func is_only_group(group: StringName) -> bool:
	return not items.is_empty() and items.all(func(item: Item) -> bool: return item.group == group)


## The most parts any one object of [param model] holds (0 when there's none).
func get_biggest_of(model: String) -> int:
	var biggest := 0
	for item in items:
		if item.model == model:
			biggest = maxi(biggest, item.parts)
	return biggest


## The item with the most parts, or null when empty.
func get_biggest() -> Item:
	var biggest: Item = null
	for item in items:
		if biggest == null or item.parts > biggest.parts:
			biggest = item
	return biggest


## Single, uncombined objects, leaving [param except] out.
func count_singles(except: Item = null) -> int:
	return items.filter(func(item: Item) -> bool: return item != except and item.parts == 1).size()
