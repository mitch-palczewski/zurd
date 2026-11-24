class_name LaunchStamina
extends Node

## The ship's launch stamina (plan 2026-11-23-launch-stamina): one meter shared by every launch button.
## It starts at 0, each launch fills it, and it falls steadily. A launch that fills it to the maximum
## exhausts the ship: it can't launch for [member exhaust_time] seconds, while the meter keeps falling.
## Swatting doesn't use it.

@export var max_stamina: float = 100.0
## How much one launch adds.
@export var launch_cost: float = 10.0
## Seconds after a launch before the meter starts to fall.
@export var recover_delay: float = 0.0
## How fast the meter falls, per second.
@export var recover_rate: float = 15.0
## Seconds the ship can't launch after filling the meter.
@export var exhaust_time: float = 5.0
## How fast the shown bar ticks up to the real value, per second.
@export var display_rise_rate: float = 80.0

var value: float = 0.0
## What the bar shows: it ticks up to [member value] after a launch and follows it down as it falls.
## Launching always goes by [member value].
var display_value: float = 0.0
## True for [member exhaust_time] seconds after filling the meter.
var is_exhausted: bool = false

var _delay_left: float = 0.0
var _exhaust_left: float = 0.0


func _process(delta: float) -> void:
	update(delta)


## True when the ship may launch now.
func can_launch() -> bool:
	return not is_exhausted


## Adds one launch to the meter. Returns false, changing nothing, while exhausted, so a blocked press
## doesn't delay the recovery.
func spend() -> bool:
	if not can_launch():
		return false
	value = minf(value + launch_cost, max_stamina)
	_delay_left = recover_delay
	if value >= max_stamina:
		is_exhausted = true
		_exhaust_left = exhaust_time
	return true


## Advances the recovery by [param delta] seconds.
func update(delta: float) -> void:
	var step := delta
	if is_exhausted:
		_exhaust_left -= step
		is_exhausted = _exhaust_left > 0.0
	if _delay_left > 0.0:
		var waited := minf(_delay_left, delta)
		_delay_left -= waited
		delta -= waited
	value = maxf(value - recover_rate * delta, 0.0)
	display_value = minf(display_value + display_rise_rate * step, value)
