extends Node

## The powerups picked up this run (plan 2026-12-15-powerup-bricks), for the Tool Box tab of the
## progress overlay. Autoload [code]Toolbox[/code]. A powerup is a placeholder letter, A to Z, until real
## ones exist. Held in memory only and cleared wherever [code]CloudLog[/code] is (Reset World, the main
## menu, the game over screen), so a new run starts empty.

## Fires whenever a count changes.
signal changed

## Every powerup's id, in the order the Tool Box lists them.
const IDS: Array[StringName] = [
	&"A", &"B", &"C", &"D", &"E", &"F", &"G", &"H", &"I", &"J", &"K", &"L", &"M",
	&"N", &"O", &"P", &"Q", &"R", &"S", &"T", &"U", &"V", &"W", &"X", &"Y", &"Z",
]
## Every powerup's description, a placeholder until they're designed.
const PLACEHOLDER_DESCRIPTION := "Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, "

## How many of each powerup is held: { id: count }.
var _counts: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## A powerup picked evenly from all of them.
func roll() -> StringName:
	return IDS[_rng.randi_range(0, IDS.size() - 1)]


func add(id: StringName, count := 1) -> void:
	if not IDS.has(id) or count <= 0:
		return
	_counts[id] = get_count(id) + count
	changed.emit()


func get_count(id: StringName) -> int:
	return _counts.get(id, 0)


## The powerups held, A to Z, each once however many there are.
func get_entries() -> Array[StringName]:
	var entries: Array[StringName] = []
	for id in IDS:
		if get_count(id) > 0:
			entries.append(id)
	return entries


func clear() -> void:
	if _counts.is_empty():
		return
	_counts.clear()
	changed.emit()


static func get_display_name(id: StringName) -> String:
	return "Powerup %s" % id


static func get_description(_id: StringName) -> String:
	return PLACEHOLDER_DESCRIPTION
