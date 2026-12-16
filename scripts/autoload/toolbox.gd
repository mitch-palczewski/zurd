extends Node

## The Zurd Augment tokens held this run (plans 2026-12-15-powerup-bricks, 2026-12-15-ship-abilities-cap,
## 2026-12-15-first-zurd-augments), for the Zurd Augments tab of the progress overlay. Autoload
## [code]Toolbox[/code]. Every token is one of the augments in [constant IDS], each with its name,
## description, duration and icon colour ([constant INFO]). At most [constant MAX_TOKENS] are held, kept in
## the order picked up; a duplicate is a token of its own. Using one ([method use_at]) frees its place, and
## a brick comes back on the map for it; the world's [code]ZurdAugments[/code] runs it. Held in memory only
## and cleared wherever [code]CloudLog[/code] is (Reset World, the main menu, the game over screen), so a
## new run starts empty.

## Fires whenever the tokens held change.
signal changed
## Fires when a token is used, with its augment.
signal used(id: StringName)

## The most tokens held at once: the bricks on the map and the tokens held always add up to this.
const MAX_TOKENS := 6

const HURRIED_ZURD := &"hurried_zurd"
const FLY_PAPER := &"fly_paper"
const HEAVY_CLOUDS := &"heavy_clouds"
const DISCO_TEC := &"disco_tec"
const DEFLATION := &"deflation"
const QUAD_SHOT := &"quad_shot"
const GROUNDED_ZURD := &"grounded_zurd"

## Every augment's id.
const IDS: Array[StringName] = [
	HURRIED_ZURD, FLY_PAPER, HEAVY_CLOUDS, DISCO_TEC, DEFLATION, QUAD_SHOT, GROUNDED_ZURD,
]

## Each augment's name, description, how long it lasts in seconds once started, and its icon's colour.
const INFO := {
	HURRIED_ZURD: {
		"name": "Hurried Zurd",
		"description": "Rapid Fire objects aiding in the most important work of making clouds.",
		"duration": 10.0,
		"color": Color(1.0, 0.85, 0.1),
	},
	FLY_PAPER: {
		"name": "Fly Paper",
		"description": "Lure in hungry and disrespecting Zurds, ensnaring them in trap!",
		"duration": 15.0,
		"color": Color(0.35, 0.95, 0.3),
	},
	HEAVY_CLOUDS: {
		"name": "Heavy Clouds",
		"description": "That's one heavy cloud! Chew on that Zurds... Cloud does not take damage for a limited time.",
		"duration": 15.0,
		"color": Color(0.72, 0.76, 0.82),
	},
	DISCO_TEC: {
		"name": "Disco-Tec",
		"description": "Feel the white line fever! Speed increased for a limited time.",
		"duration": 20.0,
		"color": Color(0.97, 0.97, 1.0),
	},
	DEFLATION: {
		"name": "Deflation",
		"description": "Pick on someone your own size! All zurds are weaker for a limited time.",
		"duration": 20.0,
		"color": Color(1.0, 0.45, 0.75),
	},
	QUAD_SHOT: {
		"name": "Quad Shot",
		"description": "4 times the launching power! Produce 4 random objects with every launch.",
		"duration": 15.0,
		"color": Color(1.0, 0.55, 0.12),
	},
	GROUNDED_ZURD: {
		"name": "Grounded Zurd",
		"description": "You're grounded! All zurds temporarily lose the ability to fly.",
		"duration": 20.0,
		"color": Color(0.6, 0.38, 0.2),
	},
}

## The tokens held, in the order picked up.
var _tokens: Array[StringName] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## An augment picked evenly from all of them.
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
## Returns its augment, or &"" when there's none there.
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
	return INFO[id]["name"] if INFO.has(id) else String(id)


static func get_description(id: StringName) -> String:
	return INFO[id]["description"] if INFO.has(id) else ""


## How long [param id] lasts once started, in seconds.
static func get_duration(id: StringName) -> float:
	return float(INFO[id]["duration"]) if INFO.has(id) else 0.0


## The colour of [param id]'s icon.
static func get_color(id: StringName) -> Color:
	return INFO[id]["color"] if INFO.has(id) else Color.WHITE
