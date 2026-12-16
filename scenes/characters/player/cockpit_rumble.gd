class_name CockpitRumble
extends Node
## Disco-Tec's look (plan 2026-12-15-augment-tuning, in place of its world pulse): while it runs, the
## cockpit's interior (the ship's bottom and the launch pedestal) shakes, vibrates and pops like an idling
## engine. Only the interior's position and scale move (the flight controller owns its rotation, the lean);
## the camera never shakes.

## The cockpit's `Interior` node.
@export var interior: Node3D

@export_group("Vibrate")
## The fast jitter's reach, in metres, and how quickly it changes.
@export var vibrate_amount: float = 0.025
@export var vibrate_rate: float = 25.0

@export_group("Shake")
## The slower rock on top: metres up and down, metres side to side, and rocks a second.
@export var shake_height: float = 0.04
@export var shake_width: float = 0.02
@export var shake_rate: float = 3.0

@export_group("Pop")
## Every so often (a random wait between these), a quick kick up that swells the interior slightly.
@export var pop_interval_min: float = 0.4
@export var pop_interval_max: float = 1.2
@export var pop_height: float = 0.06
@export var pop_swell: float = 0.03
@export var pop_time: float = 0.12

@export_group("Easing")
## Seconds to come on fully when Disco-Tec starts, and to settle when it ends.
@export var ease_in_time: float = 0.3
@export var ease_out_time: float = 0.5

var _strength: float = 0.0
var _time: float = 0.0
var _pop_wait: float = 0.0
var _pop_elapsed: float = INF
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	_noise.seed = randi()
	_pop_wait = randf_range(pop_interval_min, pop_interval_max)


func _process(delta: float) -> void:
	var on := ZurdAugments.is_on(Toolbox.DISCO_TEC)
	var time := ease_in_time if on else ease_out_time
	_strength = move_toward(_strength, 1.0 if on else 0.0, delta / maxf(time, 0.001))
	if not interior:
		return
	if _strength <= 0.0:
		_pop_elapsed = INF
		interior.position = Vector3.ZERO
		interior.scale = Vector3.ONE
		return
	_time += delta
	_pop_elapsed += delta
	_pop_wait -= delta
	if _pop_wait <= 0.0 and on:
		_pop_wait = randf_range(pop_interval_min, pop_interval_max)
		_pop_elapsed = 0.0
	var t := _time * vibrate_rate
	var vibrate := Vector3(_noise.get_noise_1d(t), _noise.get_noise_1d(t + 100.0), _noise.get_noise_1d(t + 200.0))
	var rock := _time * shake_rate * TAU
	var shake := Vector3(sin(rock * 0.5) * shake_width, sin(rock) * shake_height, 0.0)
	var pop := get_pop()
	interior.position = (vibrate * vibrate_amount + shake + Vector3.UP * pop * pop_height) * _strength
	interior.scale = Vector3.ONE * (1.0 + pop * pop_swell * _strength)


## The current pop's kick: 0 between pops, up to 1 just after one starts, easing back over
## [member pop_time].
func get_pop() -> float:
	var u := _pop_elapsed / maxf(pop_time, 0.001)
	if u >= 1.0:
		return 0.0
	return sin(minf(u * 4.0, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.25, 1.0, u))


## How strongly it rumbles now: 0 at rest, 1 in full Disco-Tec.
func get_strength() -> float:
	return _strength
