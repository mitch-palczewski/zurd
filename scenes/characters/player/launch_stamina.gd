class_name LaunchStamina
extends Node

## The ship's launch stamina (plan 2026-11-23-launch-stamina): one bar shared by every launch button.
## Each launch spends it, it refills after a short pause, and a ship that runs out is exhausted: it
## can't launch until the bar is back to [member recover_at]. Swatting doesn't use it.

@export var max_stamina: float = 100.0
## What one launch costs.
@export var launch_cost: float = 5.0
## Seconds after a launch before it starts to refill.
@export var recharge_delay: float = 0.0
## How fast it refills, per second.
@export var recharge_rate: float = 15.0
## Once exhausted, the ship can launch again at this much stamina. At 0 there is no lockout: it can
## launch as soon as the bar has refilled enough to pay for one.
@export var recover_at: float = 0.0
## How fast the shown bar ticks down to the real value, per second.
@export var display_drain_rate: float = 40.0

var value: float = 100.0
## What the bar shows: it ticks down to [member value] after a launch and follows it up on a refill.
## Launching always goes by [member value].
var display_value: float = 100.0
## True from running out until the bar is back to [member recover_at].
var is_exhausted: bool = false

var _delay_left: float = 0.0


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
	is_exhausted = value < launch_cost
	return true


## Advances the recharge by [param delta] seconds.
func update(delta: float) -> void:
	var step := delta
	if _delay_left > 0.0:
		var waited := minf(_delay_left, delta)
		_delay_left -= waited
		delta -= waited
	value = minf(value + recharge_rate * delta, max_stamina)
	if is_exhausted and value >= recover_at:
		is_exhausted = false
	display_value = maxf(display_value - display_drain_rate * step, value)
