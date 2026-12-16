class_name LaunchStamina
extends Node

## The ship's launch stamina (plan 2026-11-23-launch-stamina): one meter shared by every launch button.
## It starts at 0, each launch fills it, and it falls steadily. A launch that fills it to the maximum
## exhausts the ship: it can't launch, dodge or dash until the meter has fallen all the way back to 0
## (2026-12-12; it used to be a fixed 5 s). Swatting fills it too, by less, and is only slowed while
## exhausted (see [method spend_swat]). Ramming doesn't use it.

@export var max_stamina: float = 100.0
## How much one launch adds.
@export var launch_cost: float = 13.0
## How fast the meter falls, per second. From full, an exhaustion lasts max_stamina / recover_rate.
@export var recover_rate: float = 15.0
## How fast the shown bar ticks up to the real value, per second.
@export var display_rise_rate: float = 80.0

@export_group("Swatting")
## How much one swat volley adds (plan 2026-11-25-swat-stamina). A swat that fills the meter exhausts
## the ship like a launch does.
@export var swat_cost: float = 6.0
## While exhausted, swatting still works but at most once this often, and costs nothing.
@export var exhausted_swat_interval: float = 0.75

@export_group("Dodging")
## How much one dodge adds (plan 2026-12-10-dodge). A dodge that fills the meter exhausts the ship;
## an exhausted ship can't dodge.
@export var dodge_cost: float = 10.0
## How much one dash adds (plan 2026-12-12-dash). A dash needs this much room left on the meter.
@export var dash_cost: float = 45.0

@export_group("Lockout Glow")
## While the ship can't launch, this mesh pulses slowly between its own colour and
## [member lockout_color], back and forth, and is back to its own colour when launching returns (plan
## 2026-11-25-zurd-colour-only).
@export var lockout_mesh: MeshInstance3D
@export var lockout_color: Color = Color(1.0, 0.08, 0.05)
## How far toward [member lockout_color] the mesh goes at the peak of a pulse (1: fully), and how
## strongly it glows then.
@export_range(0.0, 1.0) var lockout_strength: float = 0.55
@export_range(0.0, 2.0) var lockout_glow: float = 0.3
## How long one pulse (normal to red and back) takes. The pulses fade out as the meter nears 0, so
## the lockout ends at its own colour.
@export var lockout_pulse_time: float = 1.25

var value: float = 0.0
## What the bar shows: it ticks up to [member value] after a launch and follows it down as it falls.
## Launching always goes by [member value].
var display_value: float = 0.0
## True from filling the meter until it has fallen back to 0.
var is_exhausted: bool = false

## Seconds since the ship was exhausted, for the lockout's pulse.
var _exhausted_time: float = 0.0
var _swat_wait_left: float = 0.0
var _glow_material: StandardMaterial3D
var _glow_base: Color = Color.WHITE


func _ready() -> void:
	EventBus.augment_started.connect(_on_augment_started)
	if lockout_mesh == null:
		return
	var source := lockout_mesh.get_active_material(0) as StandardMaterial3D
	_glow_material = source.duplicate() if source else StandardMaterial3D.new()
	_glow_base = _glow_material.albedo_color
	_glow_material.emission_enabled = true
	_glow_material.emission = Color.BLACK
	lockout_mesh.material_override = _glow_material


func _process(delta: float) -> void:
	update(delta)
	_update_glow()


## Hurried Zurd (plan 2026-12-15-first-zurd-augments) starts with the meter empty: an exhaustion ends at once,
## so it can rapid fire straight away.
func _on_augment_started(id: StringName) -> void:
	if id == Toolbox.HURRIED_ZURD:
		value = 0.0
		is_exhausted = false
	_update_glow()


## How red the lockout glow is now: 0 (its own colour) to 1 (fully red). 0 while launching is allowed.
func get_lockout_pulse() -> float:
	if not is_exhausted:
		return 0.0
	var pulse := 0.5 - 0.5 * cos(TAU * _exhausted_time / maxf(lockout_pulse_time, 0.01))
	# Fades over the last half pulse of the meter's fall, so it ends at the mesh's own colour.
	var fade_room := maxf(recover_rate * lockout_pulse_time * 0.5, 0.001)
	return pulse * clampf(value / fade_room, 0.0, 1.0)


func _update_glow() -> void:
	if _glow_material == null:
		return
	var pulse := get_lockout_pulse()
	_glow_material.albedo_color = _glow_base.lerp(lockout_color, pulse * lockout_strength)
	_glow_material.emission = lockout_color * pulse * lockout_glow


## True when the ship may launch now.
func can_launch() -> bool:
	return not is_exhausted


## Adds one launch to the meter. Returns false, changing nothing, while exhausted.
func spend() -> bool:
	if not can_launch():
		return false
	_add(launch_cost, false)
	return true


## Asks to swat. Returns true if the volley may fire. Normally it adds [member swat_cost], and a swat
## that fills the meter exhausts the ship. While exhausted, it allows one volley every
## [member exhausted_swat_interval] seconds, for free.
func spend_swat() -> bool:
	if is_exhausted:
		if _swat_wait_left > 0.0:
			return false
		_swat_wait_left = exhausted_swat_interval
		return true
	_add(swat_cost)
	return true


## Asks to dodge. Returns false, changing nothing, while exhausted; otherwise adds
## [member dodge_cost], and a dodge that fills the meter exhausts the ship.
func spend_dodge() -> bool:
	if is_exhausted:
		return false
	_add(dodge_cost)
	return true


## True when the ship may dash: not exhausted, and with at least [member dash_cost] of room left on
## the meter.
func can_dash() -> bool:
	return not is_exhausted and value + dash_cost <= max_stamina + 0.001


## Asks to dash. Returns false, changing nothing, unless [method can_dash]; otherwise adds
## [member dash_cost], and a dash that fills the meter exhausts the ship.
func spend_dash() -> bool:
	if not can_dash():
		return false
	_add(dash_cost)
	return true


## Fills the meter by [param amount] from outside the ship: a Zurd latched onto it (plan
## 2026-11-28-tougher-zurds-variants, Blend 1). Filling it exhausts the ship, as a launch would.
func add_strain(amount: float) -> void:
	if amount <= 0.0 or is_exhausted:
		return
	_add(amount)


## Adds [param amount] to the meter; filling it exhausts the ship. [param swat_wait]: the first free
## swat of the exhaustion waits [member exhausted_swat_interval] (not after a launch, as before).
func _add(amount: float, swat_wait: bool = true) -> void:
	value = minf(value + amount, max_stamina)
	if value >= max_stamina - 0.001:
		value = max_stamina
		is_exhausted = true
		_exhausted_time = 0.0
		if swat_wait:
			_swat_wait_left = exhausted_swat_interval


## Advances the recovery by [param delta] seconds. The exhaustion ends once the meter is back at 0.
func update(delta: float) -> void:
	_swat_wait_left = maxf(_swat_wait_left - delta, 0.0)
	value = maxf(value - recover_rate * delta, 0.0)
	if is_exhausted:
		_exhausted_time += delta
		is_exhausted = value > 0.0
	display_value = minf(display_value + display_rise_rate * delta, value)
