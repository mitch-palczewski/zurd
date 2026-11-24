class_name LaunchStamina
extends Node

## The ship's launch stamina (plan 2026-11-23-launch-stamina): one bar shared by every launch button.
## Each launch spends it and it refills steadily. A ship that runs out is exhausted: it can't launch
## for [member exhaust_time] seconds, while the bar keeps refilling. Swatting doesn't use it.

@export var max_stamina: float = 100.0
## What one launch costs.
@export var launch_cost: float = 5.0
## Seconds after a launch before it starts to refill.
@export var recharge_delay: float = 0.0
## How fast it refills, per second.
@export var recharge_rate: float = 15.0
## Seconds the ship can't launch after a launch leaves too little for another.
@export var exhaust_time: float = 5.0
## How fast the shown bar ticks down to the real value, per second.
@export var display_drain_rate: float = 40.0

var value: float = 100.0
## What the bar shows: it ticks down to [member value] after a launch and follows it up on a refill.
## Launching always goes by [member value].
var display_value: float = 100.0
## True for [member exhaust_time] seconds after running out.
var is_exhausted: bool = false

var _delay_left: float = 0.0
var _exhaust_left: float = 0.0


func _ready() -> void:
	value = max_stamina
	display_value = max_stamina


func _process(delta: float) -> void:
	update(delta)


## True when a launch can be paid for now.
func can_launch() -> bool:
	return not is_exhausted and value >= launch_cost


## Pays for one launch. Returns false, changing nothing, when it can't be paid for, so a blocked press
## doesn't delay the recharge.
func spend() -> bool:
	if not can_launch():
		return false
	value -= launch_cost
	_delay_left = recharge_delay
	if value < launch_cost:
		is_exhausted = true
		_exhaust_left = exhaust_time
	return true


## Advances the recharge by [param delta] seconds.
func update(delta: float) -> void:
	var step := delta
	if is_exhausted:
		_exhaust_left -= step
		is_exhausted = _exhaust_left > 0.0
	if _delay_left > 0.0:
		var waited := minf(_delay_left, delta)
		_delay_left -= waited
		delta -= waited
	value = minf(value + recharge_rate * delta, max_stamina)
	display_value = maxf(display_value - display_drain_rate * step, value)
