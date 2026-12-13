class_name ArsenalDrain
extends Node

## Latched Zurds eat the players' arsenal (plan 2026-12-13-latch-drains-arsenal): every Zurd latched onto
## the ship eats the object shown on the launch station's pedestal each [member drain_time] it stays on,
## counting from when it latched. Swatting it off, shaking it off with dodges, a dash, a cloud's blast or
## the wanted level falling to 0 end the latch and its count. Meanwhile the pedestal shows the threat of
## the Zurd closest to eating: the object jiggles harder and pulses red as the count runs out.

## Seconds a Zurd must stay latched to eat one object; it eats another every this long it stays on.
@export var drain_time: float = 3.0
## The station whose shown object is eaten.
@export var station: LaunchStation

## Each latched Zurd -> how many objects it has eaten this latch. Untyped keys: one may have been freed.
var _eaten: Dictionary = {}


func _process(_delta: float) -> void:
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
	for zurd in latched:
		var eaten: int = _eaten.get(zurd, 0)
		var held := zurd.get_latched_time()
		if held >= drain_time * (eaten + 1):
			_eaten[zurd] = eaten + 1
			station.drain_shown(zurd)
			held = 0.0 # Its next count starts now.
		else:
			held -= drain_time * eaten
		threat = maxf(threat, held / maxf(drain_time, 0.01))
	if station.preview:
		station.preview.set_threat(threat)


## How many objects [param zurd] has eaten since it latched on (tests).
func get_eaten_by(zurd: Zurd) -> int:
	return _eaten.get(zurd, 0)
