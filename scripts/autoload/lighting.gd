extends Node

## The lighting the next world starts with (plan claude/plans/2026-12-13-lighting-presets-plan.md),
## chosen on the main menu and saved per computer in [member config_path]: a [LightingPreset] from
## data/lighting/ ([constant PRESETS]), or [constant WORLD_DEFAULT], each world's own lighting as
## built. Overcast is the default. [WorldLighting] reads the choice as a world starts, so a running
## world keeps its lighting.

## Fired after the choice changed.
signal choice_changed(choice: StringName)

const CONFIG_PATH := "user://lighting_config.json"

## Each world's own lighting, as built (its own file under assets/lighting/).
const WORLD_DEFAULT := &"world_default"
const OVERCAST := &"overcast"
const ARCADE := &"arcade"
const TOY_BOX := &"toy_box"
const GLOOM := &"gloom"
const DEFAULT_CHOICE := OVERCAST

## The presets in menu order.
const PRESETS := {
	OVERCAST: preload("res://data/lighting/overcast.tres"),
	ARCADE: preload("res://data/lighting/arcade.tres"),
	TOY_BOX: preload("res://data/lighting/toy_box.tres"),
	GLOOM: preload("res://data/lighting/gloom.tres"),
}

## Where the choice is saved: [constant CONFIG_PATH]. The test runner points it at a temporary file
## before this autoload is ready; tests use [method set_config_path].
var config_path: String = CONFIG_PATH

var _choice: StringName = DEFAULT_CHOICE


func _ready() -> void:
	_load_config()


## Every choice in menu order as [[id, name], …]: World default, then the presets.
func get_choices() -> Array:
	var choices: Array = [[WORLD_DEFAULT, "World default"]]
	for id: StringName in PRESETS:
		choices.append([id, (PRESETS[id] as LightingPreset).display_name])
	return choices


func get_choice() -> StringName:
	return _choice


## The chosen preset, or null for [constant WORLD_DEFAULT].
func get_preset() -> LightingPreset:
	return PRESETS.get(_choice) as LightingPreset


## Chooses [param choice] for the next world and, with [param save], saves it. An unknown choice is
## refused with a warning. Lighting Shots chooses without saving.
func set_choice(choice: StringName, save := true) -> void:
	if choice != WORLD_DEFAULT and not PRESETS.has(choice):
		push_warning("Lighting: '%s' isn't a lighting choice." % choice)
		return
	if choice == _choice:
		return
	_choice = choice
	if save:
		_save_config()
	choice_changed.emit(_choice)


## Saves to and loads from [param path] from now on: the choice is what [param path] holds (the
## default where it holds none). Tests use it to work on a file of their own.
func set_config_path(path: String) -> void:
	config_path = path
	_load_config()
	choice_changed.emit(_choice)


func _load_config() -> void:
	_choice = DEFAULT_CHOICE
	if not FileAccess.file_exists(config_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(config_path)) != OK or not json.data is Dictionary:
		push_warning("Lighting: %s isn't valid (%s); using the default." % [config_path, json.get_error_message()])
		return
	var choice := StringName(str((json.data as Dictionary).get("lighting", DEFAULT_CHOICE)))
	if choice == WORLD_DEFAULT or PRESETS.has(choice):
		_choice = choice
	else:
		push_warning("Lighting: %s has '%s', which isn't a lighting choice; using %s." % [config_path, choice, DEFAULT_CHOICE])


func _save_config() -> void:
	var file := FileAccess.open(config_path, FileAccess.WRITE)
	if file == null:
		push_error("Lighting: can't write %s (%s)." % [config_path, error_string(FileAccess.get_open_error())])
		return
	file.store_string(JSON.stringify({"lighting": String(_choice)}, "\t"))
