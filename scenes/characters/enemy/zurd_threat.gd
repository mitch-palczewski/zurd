class_name ZurdThreat
extends RefCounted

## The world's wanted level, from 0 to 5 (plans 2026-11-22-pursuit-zurds, 2026-12-12-zurd-wanted-level).
## A hidden score rises when the players provoke the Zurds (launches a Zurd sees, swats and rams,
## dispatches) and sets the level. The level is every Zurd's mood: calm at 0, Hostile from 1. Each level
## unlocks what Hostile Zurds do, a fixed ladder: 1 hunt objects, 2 steal launches, 3 charge the ship
## and latch on (and Pursuit Zurds come; latching moved from 4 by plan 2026-12-14-latch-at-level-3), 4 more
## attackers, 5 full speed and a crowd of latchers. After a quiet spell the score drains; the level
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
## The most Zurds attacking the ship at once at each level (none until charges are unlocked). Gentler
## steps since plan 2026-12-14-difficulty-floor (was 0, 0, 0, 2, 5, 9); level 3 back to 2 with latching
## there (plan 2026-12-14-latch-at-level-3), so a latch and a charge can come together.
var ship_attacker_caps: Array[int] = [0, 0, 0, 2, 3, 6]
## The most Zurds latched onto the ship, or flying at it to latch, at once at each level (plan
## 2026-12-14-difficulty-floor): one at the level that unlocks latching, a crowd only at the top.
var latcher_caps: Array[int] = [0, 0, 0, 1, 1, 9]

## The lowest level each Hostile behaviour is unlocked at.
var steal_level: int = 2
var charge_level: int = 3
## Latching from 3 since plan 2026-12-14-latch-at-level-3 (was 4: the level was rarely reached).
var latch_level: int = 3

var max_score: float = 150.0
## Added when a Zurd sees the ship launch (once per launch). 1.5 until plan 2026-12-14-scent, which
## also counts joins: launches fired close together fuse, so most launches count twice.
var launch_score: float = 1.0
## Added each time one of the players' objects joins a sculpture (plan 2026-12-14-scent): building
## always smells, seen or not.
var join_score: float = 1.0
## Added when a swat or the ship ramming stuns a Zurd.
var stun_score: float = 5.0
## Added when a swat dispatches a Zurd (plan 2026-12-05-dispatch-and-respawn): a little, so fighting
## back isn't punished much.
var dispatch_score: float = 3.0
## Seconds without provocation before the score starts to fall (10 until plan 2026-12-14-scent: pauses
## to line up a shot wiped the score).
var quiet_time: float = 30.0
## How fast the score falls once it does, per second (2 until plan 2026-12-14-scent).
var decay_rate: float = 1.0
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
## The lowest level the score drains to (plan 2026-12-14-difficulty-floor): the director raises it with
## the clouds made. A reset (a cloud's blast) still goes to 0; the next update brings it back up.
var floor_level: int = 0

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
	var lowest := get_floor_score()
	if _quiet >= quiet_time:
		score = maxf(score - decay_rate * delta, lowest)
	if score < lowest:
		score = lowest
	var reached := get_level_for(score)
	if reached > level:
		level = reached
		_below = 0.0
		return
	if reached >= level:
		_below = 0.0
		return
	_below += delta
	if _below >= drop_hold:
		level = reached
		_below = 0.0


## The score of [member floor_level]: the score never drains below it. The difficulty's top level
## ([member max_level]) still caps the level it reaches.
func get_floor_score() -> float:
	return level_scores[clampi(floor_level, 0, MAX_LEVEL)]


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


func get_latcher_cap() -> int:
	return latcher_caps[level]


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
