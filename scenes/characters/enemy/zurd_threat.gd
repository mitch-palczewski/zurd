class_name ZurdThreat
extends RefCounted

## The world's wanted level, from 0 to 5 (plans 2026-11-22-pursuit-zurds, 2026-12-12-zurd-wanted-level).
## A hidden score rises when the players provoke the Zurds (launches a Zurd sees, swats and rams,
## dispatches) and sets the level. The level is every Zurd's mood: calm at 0, Hostile from 1. Each level
## unlocks what Hostile Zurds do, a fixed ladder: 1 hunt objects, 2 steal launches, 3 charge the ship
## (and Pursuit Zurds come), 4 latch on, 5 full speed. After a quiet spell the score drains; the level
## holds a moment before it drops, so it doesn't flicker at a boundary. Plain rules with no scene,
## unit-tested on their own.

const MAX_LEVEL := 5

## The score each level starts at, from level 0.
var level_scores: Array[float] = [0.0, 15.0, 35.0, 60.0, 90.0, 125.0]
## The most Pursuit Zurds at each level.
var pursuit_caps: Array[int] = [0, 0, 0, 1, 2, 3]
## Seconds between waves at each level.
var wave_intervals: Array[float] = [0.0, 30.0, 25.0, 21.0, 18.0, 16.0]
## Pursuit Zurds per wave at each level.
var wave_sizes: Array[int] = [0, 0, 0, 1, 1, 1]
## The most Zurds attacking the ship at once at each level (none until charges are unlocked).
var ship_attacker_caps: Array[int] = [0, 0, 0, 2, 5, 9]

## The lowest level each Hostile behaviour is unlocked at.
var steal_level: int = 2
var charge_level: int = 3
var latch_level: int = 4

var max_score: float = 150.0
## Added when a Zurd sees the ship launch (once per launch).
var launch_score: float = 1.5
## Added when a swat or the ship ramming stuns a Zurd.
var stun_score: float = 5.0
## Added when a swat dispatches a Zurd (plan 2026-12-05-dispatch-and-respawn): a little, so fighting
## back isn't punished much.
var dispatch_score: float = 3.0
## Seconds without provocation before the score starts to fall.
var quiet_time: float = 10.0
## How fast the score falls once it does, per second.
var decay_rate: float = 2.0
## Seconds the score must stay below the level before the level drops.
var drop_hold: float = 3.0

## From the difficulty ([method apply_difficulty]): what multiplies every provocation, the highest level
## the score can reach, and the extra Pursuit Zurds allowed at each level that sends them. Neutral by
## default.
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


## Back to no threat at all, at once (a cloud's blast).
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


## True from level 1: every Zurd is Hostile.
func is_hostile() -> bool:
	return level > 0


func can_steal() -> bool:
	return level >= steal_level


func can_charge() -> bool:
	return level >= charge_level


func can_latch() -> bool:
	return level >= latch_level


func get_ship_attacker_cap() -> int:
	return ship_attacker_caps[level]


func get_pursuit_cap() -> int:
	return pursuit_caps[level] + (extra_pursuit if pursuit_caps[level] > 0 else 0)


## Takes the Threat numbers of [param settings] (plan 2026-12-01-difficulty-setting).
func apply_difficulty(settings: DifficultyLevel) -> void:
	gain = settings.threat_gain
	max_level = settings.max_threat_level
	extra_pursuit = settings.extra_pursuit_zurds


func get_wave_interval() -> float:
	return wave_intervals[level]


func get_wave_size() -> int:
	return wave_sizes[level]
