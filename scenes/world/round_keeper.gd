class_name RoundKeeper
extends Node

## Runs a round (plan claude/plans/2026-12-05-progression-mode-plan.md): make as many clouds as you
## can before the clock runs out. As the world starts it takes the round settings from the
## `Difficulty` autoload (so a running world keeps them):
## - The clock counts down the round length. At 0 the round ends: the game pauses behind the HUD's
##   game-over panel and [signal EventBus.round_ended] fires.
## - The cloud size: in Progression it starts at 5 and steps up as each cloud forms ([Progression]);
##   fixed, it holds all round. It's the [MassManager]'s cloud threshold.
## - The Zurds' level: in Progression it starts Peaceful and gets harder with the clouds made (plan
##   claude/plans/2026-12-06-fluid-zurd-progression-plan.md): each cloud raises the Zurd
##   [member intensity] a step at once ([method Progression.get_intensity]: Easy after the first,
##   then 0.75 of a level per cloud to Hard at the fourth), the director taking that step's numbers
##   ([method Difficulty.settings_at]). Fixed, it holds all round.
## The clock, clouds, next size and level show on the cockpit's round gauge ([ShipInterior]). Each
## cloud's stats are taken as it forms ([SculptureStats]); when the round ends, the [RoundHud] shows
## them in the fashion show (plan claude/plans/2026-12-05-sculpture-fashion-show-plan.md).
## Turned off ([member enabled]), it leaves the world alone: no clock, the MassManager's own cloud
## size and Normal Zurds. Tests turn it off unless they ask for a round.

## The group a running round's keeper is in, for the cockpit's round gauge to find.
const GROUP := &"round_keeper"
const ProgressionTable := preload("res://scripts/difficulty/progression.gd")
const RoundHudScript := preload("res://scenes/ui/hud/round_hud.gd")
const StatsScript := preload("res://scripts/sculpture/sculpture_stats.gd")

@export var enabled: bool = true
@export var mass_manager: MassManager
@export var director: ZurdDirector
## Seconds left at which the HUD starts warning that the round is ending.
@export var warning_time: float = 60.0
@export var show_hud: bool = true

## The round length and the seconds left of it.
var round_length: float = 600.0
var time_left: float = 600.0
## Clouds made this round.
var clouds_made: int = 0
## Every cloud made this round, in order: its [SculptureStats], taken as it formed.
var clouds: Array[StatsScript] = []
## Parts the next cloud takes.
var cloud_size: int = 5
## True once the clock ran out.
var is_over: bool = false
## True when the Zurds and the cloud size follow [Progression].
var zurds_progress: bool = true
var sizes_progress: bool = true
## The Zurd level the round has reached (a `Difficulty` level name). In Progression, the level the
## clouds made have reached; the Zurds may still be gliding toward it, or part-way to the next.
var level: StringName = &"normal"
## In Progression, the Zurd intensity (0 Peaceful, 1 Easy, 2 Normal, 3 Hard, part-way in between;
## see [method Progression.get_intensity]).
var intensity: float = 0.0

var _paused_by_round: bool = false


func _ready() -> void:
	if not enabled:
		set_process(false)
		return
	add_to_group(GROUP)
	round_length = Difficulty.get_round_minutes() * 60.0
	time_left = round_length
	zurds_progress = Difficulty.is_progression()
	sizes_progress = Difficulty.get_cloud_size() == 0
	level = ProgressionTable.get_level(0) if zurds_progress else Difficulty.get_level()
	if zurds_progress:
		intensity = ProgressionTable.get_intensity(0)
	if director:
		director.set_difficulty(Difficulty.settings_at(intensity) if zurds_progress else Difficulty.settings_for(level))
	_apply_cloud_size()
	EventBus.cloud_formed.connect(_on_cloud_formed)
	if show_hud:
		var hud := RoundHudScript.new()
		hud.name = "RoundHud"
		hud.set(&"keeper", self)
		add_child(hud)


func _exit_tree() -> void:
	if _paused_by_round and is_inside_tree():
		get_tree().paused = false


func _process(delta: float) -> void:
	if is_over:
		return
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		end_round()


## Ends the round now: the clock stops at 0, the game pauses, and [signal EventBus.round_ended] fires.
func end_round() -> void:
	if is_over:
		return
	is_over = true
	time_left = 0.0
	_paused_by_round = true
	get_tree().paused = true
	EventBus.round_ended.emit(clouds_made)


## Unpauses the game the round paused, as the game-over panel leaves the world.
func release_pause() -> void:
	if _paused_by_round:
		_paused_by_round = false
		get_tree().paused = false


## The clock as the cockpit shows it: "9:41".
func get_clock_text() -> String:
	var left := ceilf(time_left)
	return "%d:%02d" % [floori(left / 60.0), int(left) % 60]


## The round's line under the clock: "clouds 2 · next 15 · Zurds Easy" (no next size while cloud
## targets are on: [method shows_cloud_size]).
func get_round_text() -> String:
	if not shows_cloud_size():
		return "clouds %d  ·  Zurds %s" % [clouds_made, get_level_name()]
	return "clouds %d  ·  next %d  ·  Zurds %s" % [clouds_made, cloud_size, get_level_name()]


## False while cloud targets are on (plan 2026-12-06-cloud-targets): clouds then come only from cloud
## targets, so the cloud size doesn't apply.
func shows_cloud_size() -> bool:
	return mass_manager == null or mass_manager.clouds_by_size


## True in the round's last [member warning_time] seconds.
func is_ending() -> bool:
	return not is_over and time_left <= warning_time


## The Zurds' level the world runs at now, by name ("Easy").
func get_level_name() -> String:
	if director and director.difficulty:
		return director.difficulty.level_name
	return Difficulty.LEVELS.get(level, "Normal")


func _on_cloud_formed(mass: SculptureMass) -> void:
	if is_over:
		return
	clouds_made += 1
	if mass:
		clouds.append(StatsScript.new(mass, round_length - time_left))
	_apply_cloud_size()
	if not zurds_progress:
		return
	level = ProgressionTable.get_level(clouds_made)
	var next := ProgressionTable.get_intensity(clouds_made)
	if is_equal_approx(next, intensity):
		return
	intensity = next
	if director:
		director.set_difficulty(Difficulty.settings_at(intensity))


## The Zurds' difficulty for the testing HUD. In Progression, the intensity and where it is:
## "1.50 (Easy → Normal)", "2.00 (Normal)". Fixed, the level's name.
func get_intensity_text() -> String:
	if not zurds_progress:
		return get_level_name()
	var steps: Array[StringName] = ProgressionTable.LEVELS
	var low := mini(floori(intensity + 0.0001), steps.size() - 1)
	var low_name: String = Difficulty.LEVELS.get(steps[low], "")
	if intensity - low < 0.0001 or low == steps.size() - 1:
		return "%.2f (%s)" % [intensity, low_name]
	return "%.2f (%s → %s)" % [intensity, low_name, Difficulty.LEVELS.get(steps[low + 1], "")]


func _apply_cloud_size() -> void:
	cloud_size = ProgressionTable.get_cloud_size(clouds_made) if sizes_progress else Difficulty.get_cloud_size()
	if mass_manager:
		mass_manager.cloud_threshold_count = cloud_size
