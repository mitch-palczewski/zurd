class_name ArsenalDrain
extends Node

## Latched Zurds eat the players' arsenal (plan 2026-12-13-latch-drains-arsenal): every Zurd latched onto
## the ship eats the object shown on the launch station's pedestal each [member drain_time] it stays on,
## counting from when it latched. Swatting it off, shaking it off with dodges, a dash, a cloud's blast or
## the wanted level falling to 0 end the latch and its count. Meanwhile the pedestal shows the threat of
## the Zurd closest to eating: the object jiggles harder and pulses red as the count runs out.

## Seconds a Zurd must stay latched to eat one object at the top wanted level; it eats another every
## this long it stays on.
@export var drain_time: float = 3.0
## The same below the top wanted level (plan 2026-12-14-difficulty-floor): the level that unlocks
## latching drains slower, so a first latch is a warning, not the end of the run.
@export var slow_drain_time: float = 5.0
## The station whose shown object is eaten.
@export var station: LaunchStation

## Each latched Zurd -> how many objects it has eaten this latch. Untyped keys: one may have been freed.
var _eaten: Dictionary = {}
## Each latched Zurd -> how far it is toward eating its next object, 0 to 1.
var _progress: Dictionary = {}


func _process(delta: float) -> void:
	if station == null:
		return
	var threat := 0.0
	var latched: Array[Zurd] = []
	for node in get_tree().get_nodes_in_group(&"zurds"):
		var zurd := node as Zurd
		if zurd and zurd.is_latched():
			latched.append(zurd)
	for key: Variant in _eaten.keys():
		if not latched.has(key):
			_eaten.erase(key)
	for key: Variant in _progress.keys():
		if not latched.has(key):
			_progress.erase(key)
	for zurd in latched:
		var progress: float = _progress.get(zurd, 0.0) + delta / maxf(get_drain_time(zurd), 0.01)
		if progress >= 1.0:
			_eaten[zurd] = _eaten.get(zurd, 0) + 1
			station.drain_shown(zurd)
			progress = 0.0 # Its next count starts now.
		_progress[zurd] = progress
		threat = maxf(threat, progress)
	if station.preview:
		station.preview.set_threat(threat)


## Seconds [param zurd] takes to eat an object at the wanted level now: [member drain_time] at the top
## level, [member slow_drain_time] below it.
func get_drain_time(zurd: Zurd) -> float:
	if zurd.director and zurd.director.get_threat_level() < ZurdThreat.MAX_LEVEL:
		return slow_drain_time
	return drain_time


## How many objects [param zurd] has eaten since it latched on (tests).
func get_eaten_by(zurd: Zurd) -> int:
	return _eaten.get(zurd, 0)
