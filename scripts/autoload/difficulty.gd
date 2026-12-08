extends Node

## The round settings the next world starts with (plans claude/plans/archive/2026-12-01-difficulty-setting-plan.md
## and claude/plans/2026-12-05-progression-mode-plan.md), chosen on the main menu and saved per
## computer in [member config_path]:
## - The Zurds' level: [constant PROGRESSION] (the default: it steps up from Peaceful to Hard as clouds
##   are made, see [Progression]), or a fixed Peaceful, Easy, Normal or Hard. Normal is the game as
##   built and changes nothing. Each level's numbers are a [DifficultyLevel] in data/difficulty/.
## - The cloud size: 0 for Progression (the default: 5, 10, 15, 25, … as clouds are made), or a fixed
##   number of parts from [constant CLOUD_SIZES].
## - The round length, in minutes: one of [constant ROUND_MINUTES], 10 by default.
## - The two kinds of sculpture target (plan 2026-12-06-cloud-targets), each on or off by itself, both
##   off by default: shape targets (a hit steps the sculpture toward a shape) and cloud targets (a hit
##   turns it into a cloud). The [SculptureShaper] reads them as a world starts.
## The [RoundKeeper] reads them as a world starts, so a running world keeps them. Without one (tests,
## unless they ask for a round) a world runs at Normal with its MassManager's own cloud size.

## Fired after the Zurd level changed.
signal level_changed(level: StringName)
## Fired after any of the choices changed (and was saved).
signal settings_changed

const CONFIG_PATH := "user://game_config.json"

const PROGRESSION := &"progression"
const PEACEFUL := &"peaceful"
const EASY := &"easy"
const NORMAL := &"normal"
const HARD := &"hard"

## The fixed levels in menu order, with their names.
const LEVELS := {PEACEFUL: "Peaceful", EASY: "Easy", NORMAL: "Normal", HARD: "Hard"}
## Every Zurd choice in menu order, with its name: Progression, then the fixed levels.
const ZURD_CHOICES := {PROGRESSION: "Progression", PEACEFUL: "Peaceful", EASY: "Easy", NORMAL: "Normal", HARD: "Hard"}
## The fixed cloud sizes offered, in parts. 0 (Progression) is offered too.
const CLOUD_SIZES: Array[int] = [5, 10, 15, 25, 40, 60, 80, 100]
## The round lengths offered, in minutes.
const ROUND_MINUTES: Array[int] = [2, 5, 10, 15]
const DEFAULT_ROUND_MINUTES := 10

const _SETTINGS := {
	PEACEFUL: preload("res://data/difficulty/peaceful.tres"),
	EASY: preload("res://data/difficulty/easy.tres"),
	NORMAL: preload("res://data/difficulty/normal.tres"),
	HARD: preload("res://data/difficulty/hard.tres"),
}

## Where the choices are saved: [constant CONFIG_PATH]. The test runner points it at a temporary file
## before this autoload is ready; tests use [method set_config_path].
var config_path: String = CONFIG_PATH

var _level: StringName = PROGRESSION
var _cloud_size: int = 0
var _round_minutes: int = DEFAULT_ROUND_MINUTES
var _shape_targets: bool = false
var _cloud_targets: bool = false


func _ready() -> void:
	_load_config()


## The Zurd choice: [constant PROGRESSION] or a fixed level.
func get_level() -> StringName:
	return _level


## True when the Zurds step up as clouds are made.
func is_progression() -> bool:
	return _level == PROGRESSION


## Sets the Zurd choice for the next world: [constant PROGRESSION] or one of [constant LEVELS]. An
## unknown one is refused with a warning.
func set_level(level: StringName) -> void:
	if not ZURD_CHOICES.has(level):
		push_warning("Difficulty: '%s' isn't a difficulty level; keeping %s." % [level, ZURD_CHOICES[_level]])
		return
	if level == _level:
		return
	_level = level
	_save_config()
	level_changed.emit(level)
	settings_changed.emit()


## The numbers of the Zurd choice: a fixed level's, or in Progression, its first level's.
func get_settings() -> DifficultyLevel:
	if _level == PROGRESSION:
		return settings_for(preload("res://scripts/difficulty/progression.gd").get_level(0))
	return _SETTINGS[_level]


## The numbers of [param level] (Normal's for an unknown one, Progression included).
static func settings_for(level: StringName) -> DifficultyLevel:
	return _SETTINGS.get(level, _SETTINGS[NORMAL])


## The numbers at Zurd intensity [param intensity] (plan 2026-12-06-fluid-zurd-progression; see
## [method Progression.get_intensity]): a level's own resource at a whole number (0 Peaceful, 1 Easy,
## 2 Normal, 3 Hard), else a blend of the two around it ([method DifficultyLevel.blend]).
static func settings_at(intensity: float) -> DifficultyLevel:
	var steps: Array[StringName] = preload("res://scripts/difficulty/progression.gd").LEVELS
	var top := steps.size() - 1
	var clamped := clampf(intensity, 0.0, float(top))
	var low := mini(floori(clamped + 0.0001), top)
	var share := clamped - low
	if share <= 0.0001 or low == top:
		return settings_for(steps[low])
	if share >= 0.9999:
		return settings_for(steps[low + 1])
	return DifficultyLevel.blend(settings_for(steps[low]), settings_for(steps[low + 1]), share)


## The cloud size choice: 0 for Progression, or a fixed number of parts.
func get_cloud_size() -> int:
	return _cloud_size


## Sets the cloud size for the next world: 0 for Progression, or one of [constant CLOUD_SIZES]. Any
## other is refused with a warning.
func set_cloud_size(size: int) -> void:
	if size != 0 and not CLOUD_SIZES.has(size):
		push_warning("Difficulty: %d isn't a cloud size choice; keeping %d." % [size, _cloud_size])
		return
	if size == _cloud_size:
		return
	_cloud_size = size
	_save_config()
	settings_changed.emit()


## The round length, in minutes.
func get_round_minutes() -> int:
	return _round_minutes


## Sets the round length for the next world: one of [constant ROUND_MINUTES]. Any other is refused
## with a warning.
func set_round_minutes(minutes: int) -> void:
	if not ROUND_MINUTES.has(minutes):
		push_warning("Difficulty: %d minutes isn't a round length choice; keeping %d." % [minutes, _round_minutes])
		return
	if minutes == _round_minutes:
		return
	_round_minutes = minutes
	_save_config()
	settings_changed.emit()


## True when sculptures get shape targets in the next world.
func get_shape_targets() -> bool:
	return _shape_targets


func set_shape_targets(on: bool) -> void:
	if on == _shape_targets:
		return
	_shape_targets = on
	_save_config()
	settings_changed.emit()


## True when sculptures get cloud targets in the next world (and become clouds only through them).
func get_cloud_targets() -> bool:
	return _cloud_targets


func set_cloud_targets(on: bool) -> void:
	if on == _cloud_targets:
		return
	_cloud_targets = on
	_save_config()
	settings_changed.emit()


## Saves to and loads from [param path] from now on: the choices are what [param path] holds (the
## defaults where it holds none). Tests use it to work on a file of their own.
func set_config_path(path: String) -> void:
	config_path = path
	_load_config()
	settings_changed.emit()


# ==============================================================================
# SAVING
# ==============================================================================

## Starts from the defaults, then takes every valid choice the config file holds. One that isn't a
## choice is skipped (with a warning); the rest still load.
func _load_config() -> void:
	_level = PROGRESSION
	_cloud_size = 0
	_round_minutes = DEFAULT_ROUND_MINUTES
	_shape_targets = false
	_cloud_targets = false
	if not FileAccess.file_exists(config_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(config_path)) != OK or not json.data is Dictionary:
		push_warning("Difficulty: %s isn't valid (%s); using the defaults." % [config_path, json.get_error_message()])
		return
	var data: Dictionary = json.data
	var level := StringName(str(data.get("zurds", PROGRESSION)))
	if ZURD_CHOICES.has(level):
		_level = level
	else:
		push_warning("Difficulty: %s has '%s' for the Zurds, which isn't a choice; using Progression." % [config_path, level])
	var size: Variant = data.get("cloud_size", 0)
	if (size is float or size is int) and (int(size) == 0 or CLOUD_SIZES.has(int(size))):
		_cloud_size = int(size)
	else:
		push_warning("Difficulty: %s has '%s' for the cloud size, which isn't a choice; using Progression." % [config_path, size])
	var minutes: Variant = data.get("round_minutes", DEFAULT_ROUND_MINUTES)
	if (minutes is float or minutes is int) and ROUND_MINUTES.has(int(minutes)):
		_round_minutes = int(minutes)
	else:
		push_warning("Difficulty: %s has '%s' for the round length, which isn't a choice; using %d minutes." % [config_path, minutes, DEFAULT_ROUND_MINUTES])
	_shape_targets = _load_switch(data, "shape_targets")
	_cloud_targets = _load_switch(data, "cloud_targets")


## The on/off choice [param key] in [param data]: off when it's missing, or (with a warning) not true
## or false.
func _load_switch(data: Dictionary, key: String) -> bool:
	var value: Variant = data.get(key, false)
	if value is bool:
		return value
	push_warning("Difficulty: %s has '%s' for %s, which isn't true or false; using off." % [config_path, value, key])
	return false


func _save_config() -> void:
	var file := FileAccess.open(config_path, FileAccess.WRITE)
	if file == null:
		push_error("Difficulty: can't write %s (%s)." % [config_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify({"zurds": String(_level), "cloud_size": _cloud_size, "round_minutes": _round_minutes,
			"shape_targets": _shape_targets, "cloud_targets": _cloud_targets}, "\t"))
