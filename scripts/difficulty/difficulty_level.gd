class_name DifficultyLevel
extends Resource

## How intense the Zurds are at one difficulty (plan 2026-12-01-difficulty-setting): multipliers and
## caps on the Zurds' own numbers, applied by the [ZurdDirector] as a world starts. The levels live in
## data/difficulty/. Every default here is neutral (×1, +0, no cap), so a level that leaves them, as
## Normal does, changes nothing.

@export var level_name: String = "Normal"

@export_group("Anger")
## False: Zurds never turn Hostile (Peaceful). They still graze and can be swatted.
@export var zurds_turn_hostile: bool = true
## Multiplies the anger every Zurd gains (it scales each Zurd's temper).
@export var anger_gain: float = 1.0

@export_group("Threat")
## Multiplies the Threat score every provocation adds.
@export var threat_gain: float = 1.0
## The highest Threat Level the world reaches (0 to 5).
@export_range(0, 5) var max_threat_level: int = 5
## Added to the Pursuit Zurds allowed at each Threat Level above 0.
@export var extra_pursuit_zurds: int = 0

@export_group("Cast")
## Multiplies the director's Grazer count (rounded).
@export var grazer_count_scale: float = 1.0

@export_group("Hostile Zurds")
## Multiplies how fast a Hostile Zurd hunts and bites.
@export var hostile_speed_scale: float = 1.0
## Added to the swats that drive off a Zurd that isn't timid (at least one). A timid Zurd still flees
## at the first.
@export var bold_swats_bonus: int = 0


## A level part-way from [param from] to [param to] (plan 2026-12-06-fluid-zurd-progression): at
## [param t] 0 it has [param from]'s numbers, at 1 [param to]'s. Multipliers blend; whole numbers
## step only once the way there is fully covered (a step of 1 arrives with [param to] itself, one of 2
## halfway), so they don't pile onto the multipliers' rise; Zurds may turn Hostile part-way if either
## level lets them. It's named after [param from] with a "+" while part-way.
static func blend(from: DifficultyLevel, to: DifficultyLevel, t: float) -> DifficultyLevel:
	var share := clampf(t, 0.0, 1.0)
	var mix := DifficultyLevel.new()
	if share <= 0.0:
		mix.level_name = from.level_name
		mix.zurds_turn_hostile = from.zurds_turn_hostile
	elif share >= 1.0:
		mix.level_name = to.level_name
		mix.zurds_turn_hostile = to.zurds_turn_hostile
	else:
		mix.level_name = from.level_name + "+"
		mix.zurds_turn_hostile = from.zurds_turn_hostile or to.zurds_turn_hostile
	mix.anger_gain = lerpf(from.anger_gain, to.anger_gain, share)
	mix.threat_gain = lerpf(from.threat_gain, to.threat_gain, share)
	mix.max_threat_level = _step(from.max_threat_level, to.max_threat_level, share)
	mix.extra_pursuit_zurds = _step(from.extra_pursuit_zurds, to.extra_pursuit_zurds, share)
	mix.grazer_count_scale = lerpf(from.grazer_count_scale, to.grazer_count_scale, share)
	mix.hostile_speed_scale = lerpf(from.hostile_speed_scale, to.hostile_speed_scale, share)
	mix.bold_swats_bonus = _step(from.bold_swats_bonus, to.bold_swats_bonus, share)
	return mix


## Whole steps from [param from] toward [param to] that [param share] of the way fully covers.
static func _step(from: int, to: int, share: float) -> int:
	var moved := (to - from) * share
	return from + (floori(moved + 0.0001) if moved >= 0.0 else ceili(moved - 0.0001))
