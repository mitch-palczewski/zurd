extends Node

## The difficulty the next world starts at (plan claude/plans/archive/2026-12-01-difficulty-setting-plan.md):
## Peaceful, Easy, Normal or Hard, chosen on the main menu. It turns the Zurds' intensity down or up;
## Normal is the game as built and changes nothing. Each level's numbers are a [DifficultyLevel] in
## data/difficulty/; the [ZurdDirector] takes them when a world starts, so a running world keeps its
## level. A playtesting tool: held in memory only, Normal every time the game starts.

## Fired after the level changed.
signal level_changed(level: StringName)

const PEACEFUL := &"peaceful"
const EASY := &"easy"
const NORMAL := &"normal"
const HARD := &"hard"

## The levels in menu order, with their names.
const LEVELS := {PEACEFUL: "Peaceful", EASY: "Easy", NORMAL: "Normal", HARD: "Hard"}

const _SETTINGS := {
	PEACEFUL: preload("res://data/difficulty/peaceful.tres"),
	EASY: preload("res://data/difficulty/easy.tres"),
	NORMAL: preload("res://data/difficulty/normal.tres"),
	HARD: preload("res://data/difficulty/hard.tres"),
}

var _level: StringName = NORMAL


func get_level() -> StringName:
	return _level


## Sets the level the next world starts at. An unknown level is refused with a warning.
func set_level(level: StringName) -> void:
	if not LEVELS.has(level):
		push_warning("Difficulty: '%s' isn't a difficulty level; keeping %s." % [level, LEVELS[_level]])
		return
	if level == _level:
		return
	_level = level
	level_changed.emit(level)


## The numbers of the current level.
func get_settings() -> DifficultyLevel:
	return _SETTINGS[_level]


## The numbers of [param level] (Normal's for an unknown one).
static func settings_for(level: StringName) -> DifficultyLevel:
	return _SETTINGS.get(level, _SETTINGS[NORMAL])
