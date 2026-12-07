class_name ZurdThreat
extends RefCounted

## The world's Threat Level, from 0 to 5 (plan 2026-11-22-pursuit-zurds). A hidden score rises when
## the players provoke the Zurds and sets the level, which sets how many Pursuit Zurds come and how
## often. After a quiet spell the score drains; the level holds a moment before it drops, so it doesn't
## flicker at a boundary. Plain rules with no scene, unit-tested on their own.

const MAX_LEVEL := 5

## The score each level starts at, from level 0.
var level_scores: Array[float] = [0.0, 15.0, 35.0, 60.0, 90.0, 125.0]
## The most Pursuit Zurds at each level.
var pursuit_caps: Array[int] = [0, 1, 1, 2, 3, 4]
## Seconds between waves at each level.
var wave_intervals: Array[float] = [0.0, 30.0, 25.0, 20.0, 16.0, 13.0]
## Pursuit Zurds per wave at each level.
var wave_sizes: Array[int] = [0, 1, 1, 1, 2, 2]

var max_score: float = 150.0
## Added when a Zurd sees the ship launch (once per launch).
var launch_score: float = 1.5
## Added when a Zurd other than a Pursuit Zurd turns Hostile.
var hostile_score: float = 5.0
## Added when a swat or ram stuns a Zurd.
var stun_score: float = 8.0
## Added when a swat drives a Zurd off.
var driven_off_score: float = 12.0
## Seconds without provocation before the score starts to fall.
var quiet_time: float = 10.0
## How fast the score falls once it does, per second.
var decay_rate: float = 2.0
## Seconds the score must stay below the level before the level drops.
var drop_hold: float = 3.0

## From the difficulty ([method apply_difficulty]): what multiplies every provocation, the highest level
## the score can reach, and the extra Pursuit Zurds allowed at each level above 0. Neutral by default.
var gain: float = 1.0
var max_level: int = MAX_LEVEL
var extra_pursuit: int = 0

var score: float = 0.0
var level: int = 0

var _quiet: float = 0.0
var _below: float = 0.0


## Adds [param amount] to the score: a provocation. The level rises at once.
func add(amount: float) -> void:
	score = clampf(score + amount * gain, 0.0, max_score)
	_quiet = 0.0
	var reached := get_level_for(score)
	if reached > level:
		level = reached
		_below = 0.0


## Keeps [param keep] of the score (a cloud's blast keeps half, plan
## 2026-12-06-fluid-zurd-progression), and the level drops to match at once, with no hold.
func cut(keep: float) -> void:
	score = clampf(score * keep, 0.0, max_score)
	level = get_level_for(score)
	_quiet = 0.0
	_below = 0.0


## Back to no threat at all, at once.
func reset() -> void:
	score = 0.0
	level = 0
	_quiet = 0.0
	_below = 0.0


## Advances [param delta] seconds: the score drains after the quiet time, and the level follows it
## down once it has been below the level for [member drop_hold].
func update(delta: float) -> void:
	_quiet += delta
	if _quiet >= quiet_time:
		score = maxf(score - decay_rate * delta, 0.0)
	var reached := get_level_for(score)
	if reached >= level:
		_below = 0.0
		return
	_below += delta
	if _below >= drop_hold:
		level = reached
		_below = 0.0


## The level [param value] of score reaches.
func get_level_for(value: float) -> int:
	for candidate in range(clampi(max_level, 0, MAX_LEVEL), 0, -1):
		if value >= level_scores[candidate]:
			return candidate
	return 0


func get_pursuit_cap() -> int:
	return pursuit_caps[level] + (extra_pursuit if level > 0 else 0)


## Takes the Threat numbers of [param settings] (plan 2026-12-01-difficulty-setting).
func apply_difficulty(settings: DifficultyLevel) -> void:
	gain = settings.threat_gain
	max_level = settings.max_threat_level
	extra_pursuit = settings.extra_pursuit_zurds


func get_wave_interval() -> float:
	return wave_intervals[level]


func get_wave_size() -> int:
	return wave_sizes[level]
