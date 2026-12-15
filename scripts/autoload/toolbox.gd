extends Node

## The Ship Ability tokens held this run (plans 2026-12-15-powerup-bricks, 2026-12-15-ship-abilities-cap),
## for the Tool Box tab of the progress overlay. Autoload [code]Toolbox[/code]. A ship ability is a
## placeholder letter, A to Z, until real ones exist. At most [constant MAX_TOKENS] are held, kept in the
## order picked up; a duplicate is a token of its own. Using one ([method use_at]) frees its place, and a
## brick comes back on the map for it. Held in memory only and cleared wherever [code]CloudLog[/code] is
## (Reset World, the main menu, the game over screen), so a new run starts empty.

## Fires whenever the tokens held change.
signal changed
## Fires when a token is used, with its ship ability.
signal used(id: StringName)

## The most tokens held at once: the bricks on the map and the tokens held always add up to this.
const MAX_TOKENS := 6
## Every ship ability's id.
const IDS: Array[StringName] = [
	&"A", &"B", &"C", &"D", &"E", &"F", &"G", &"H", &"I", &"J", &"K", &"L", &"M",
	&"N", &"O", &"P", &"Q", &"R", &"S", &"T", &"U", &"V", &"W", &"X", &"Y", &"Z",
]
## Every ship ability's description, a placeholder until they're designed.
const PLACEHOLDER_DESCRIPTION := "Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, Hello World, "

## The tokens held, in the order picked up.
var _tokens: Array[StringName] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## A ship ability picked evenly from all of them.
func roll() -> StringName:
	return IDS[_rng.randi_range(0, IDS.size() - 1)]


## Adds [param count] tokens of [param id], up to [constant MAX_TOKENS] held; returns how many were added.
func add(id: StringName, count := 1) -> int:
	if not IDS.has(id) or count <= 0:
		return 0
	var added := mini(count, MAX_TOKENS - _tokens.size())
	if added < count:
		push_warning("Toolbox: already holding %d tokens; %s not added." % [MAX_TOKENS, id])
	for i in added:
		_tokens.append(id)
	if added > 0:
		changed.emit()
	return added


## Uses the token at [param index] (pickup order): it's gone, and the tokens after it close the gap.
## Returns its ship ability, or &"" when there's none there.
func use_at(index: int) -> StringName:
	if index < 0 or index >= _tokens.size():
		return &""
	var id: StringName = _tokens[index]
	_tokens.remove_at(index)
	changed.emit()
	used.emit(id)
	return id


## How many tokens of [param id] are held.
func get_count(id: StringName) -> int:
	return _tokens.count(id)


## How many tokens are held, every copy counted.
func get_total() -> int:
	return _tokens.size()


## The tokens held, in the order picked up, each copy on its own.
func get_tokens() -> Array[StringName]:
	return _tokens.duplicate()


func clear() -> void:
	if _tokens.is_empty():
		return
	_tokens.clear()
	changed.emit()


static func get_display_name(id: StringName) -> String:
	return "Ship Ability %s" % id


static func get_description(_id: StringName) -> String:
	return PLACEHOLDER_DESCRIPTION
