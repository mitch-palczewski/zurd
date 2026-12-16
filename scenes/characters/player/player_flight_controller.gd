class_name PlayerFlightController
extends Node

## Flies the ship like a fish in water (Ship-Controls Design Doc §5.2): the joystick drives and
## turns, two buttons rise and sink, and with no input the ship slows to a hover. Left alone for a
## while it floats like a ball on still water: slowly turning and tracing its own loose orbit.
## The ship only ever turns around global Y, so the projected view never pitches or rolls.

## [param collider_shape]: the shape the ship hit (a [CollisionShape3D]), so a sculpture mass knows
## which of its objects to break off.
signal impact_occurred(collider: Object, force: float, collider_shape: Object)

## How far below the ship the ground ray reaches. Past this the ship counts as having no ground.
const GROUND_PROBE_LENGTH: float = 1000.0
## Below this speed along its facing, a ship with no input counts as hovering.
const HOVER_SPEED: float = 0.5
## The mouse swat: the one control that isn't also a controller action.
const MOUSE_SWAT := &"ship_swat"
const DASH_BLUR_SHADER := preload("res://assets/shaders/dash_blur.gdshader")

@export_group("Speed")
@export var max_forward_speed: float = 18.0
@export var max_reverse_speed: float = 6.0
## How fast the ship speeds up toward its target speed, in m/s².
@export var acceleration: float = 10.0
## Time to slow from top speed to a hover once the stick is released.
@export var coast_to_hover_time: float = 1.5

@export_group("Handling")
## Time for an on/off input to ease to full strength, so a digital arcade stick feels analog and
## turns never start or stop with a jerk.
@export var input_ramp_time: float = 0.3
## Turn speed at full input, in degrees per second.
@export_range(0.0, 180.0, 0.1, "degrees") var max_turn_rate_degrees: float = 45.0
@export var rise_speed: float = 5.0
## Sideways speed at a full strafe input (plan 2026-11-28-detach-grazing-markers-strafe). The triggers
## are analog, so a light pull strafes slower. The ship doesn't turn or roll as it strafes.
@export var max_strafe_speed: float = 50.0

@export_group("Disco-Tec")
## While Disco-Tec runs (plan 2026-12-15-first-zurd-augments; 200 m/s since plan
## 2026-12-15-augment-tuning), forward flight reaches this top speed, speeding up at
## [member disco_acceleration] (a dash adds its own speed on top, as always); reverse, strafe and rise / sink go
## [member disco_speed_scale] times as fast and turning [member disco_turn_scale] times. Ramming a Zurd
## dispatches it, and a sculpture hit above [member dash_break_speed] of [member dash_speed] breaks apart,
## as in a dash.
@export var disco_forward_speed: float = 200.0
@export var disco_acceleration: float = 130.0
@export var disco_speed_scale: float = 2.0
@export var disco_turn_scale: float = 1.5
## Degrees the view widens flying at [member disco_forward_speed], none at [member max_forward_speed], in
## proportion between; a dash's [member dash_fov_kick] adds on top.
@export_range(0.0, 40.0, 0.1, "degrees") var disco_fov_kick: float = 15.0

@export_group("Altitude")
## Closest the ship may sink toward the ground (Environment layer) below it.
@export var ground_clearance: float = 4.0
## Floor used where there is no ground under the ship.
@export var lowest_altitude: float = -50.0
## Highest the ship may rise. Keep it below the cloud zone ([member CloudSky.zone_heights]).
@export var altitude_ceiling: float = 120.0
@export_flags_3d_physics var ground_mask: int = 1

@export_group("Hover")
## Time for the bob to fade in once the ship is idle, and out again on input.
@export var hover_blend_time: float = 1.0
@export var hover_bob_height: float = 0.2
## Bobs per second.
@export var hover_bob_frequency: float = 0.15

@export_group("Idle Float")
## Seconds without any control before the ship starts to float.
@export var float_delay: float = 20.0
## Time for the float to ease in.
@export var float_blend_in: float = 3.0
## Time for the float to ease out once someone touches a control.
@export var float_blend_out: float = 0.5
## How fast the view turns while floating (degrees per second; min, max). It eases through a stop
## whenever it changes direction.
@export var float_turn_rate: Vector2 = Vector2(2.0, 5.0)
## Rough radius of the loose orbit it traces.
@export var float_orbit_radius: float = 30.0
## Top speed along the orbit. Keep it below [member min_impact_speed] so a floating ship never
## breaks objects off a mass.
@export var float_orbit_speed: float = 1.2
## Height of the cockpit's swell while floating.
@export var float_swell_height: float = 0.6

@export_group("View")
## Fixed downward tilt of the camera, its resting angle.
@export_range(-30.0, 30.0, 0.1, "degrees") var camera_tilt_degrees: float = 0.0
## How far the camera looks up while rising, and down while sinking, at full input, eased like the
## bank (eben/tinker experiment, 2026-12-04: helps follow objects that leave the view upward or
## downward). It never rolls. 0 keeps the view level, as the Ship-Controls Design Doc asks.
@export_range(0.0, 30.0, 0.1, "degrees") var max_camera_pitch_degrees: float = 8.0
## Time for the camera's pitch to ease most of the way to where the rise or sink input puts it:
## slower than the cockpit's lean, so the view shifts gradually.
@export var camera_pitch_ease_time: float = 3.0

@export_group("Bank")
## How far the cockpit interior (the ship's bottom and the pedestal) leans into a turn at full turn
## input. Only the interior banks; the camera stays level (plan 2026-11-26-compass-cloud-marker-and-bank).
@export_range(0.0, 90.0, 0.1, "degrees") var max_bank_degrees: float = 5.0
## Time for the bank to ease most of the way to where the turn input puts it.
@export var bank_ease_time: float = 0.6
## How far the cockpit interior's nose tilts up while rising, and down while sinking, at full input:
## a slight response, well under the turn bank. Eased like the bank; the camera stays level.
@export_range(0.0, 45.0, 0.1, "degrees") var max_pitch_degrees: float = 3.0
## How far the cockpit interior leans into a strafe at full input: right while strafing right, left
## while strafing left. Slight, like the nose tilt; it adds to the turn bank. The camera stays level.
@export_range(0.0, 45.0, 0.1, "degrees") var max_strafe_bank_degrees: float = 3.0

@export_group("Dodge")
## Two taps of one strafe, rise or sink control this close together dodge that way (plans
## 2026-12-10-dodge, 2026-12-10-vertical-dodge): strafe right dodges right, strafe left left, rise
## up and sink down. Dodges can be chained; each costs [member LaunchStamina.dodge_cost], and an
## exhausted ship can't dodge.
@export var dodge_tap_window: float = 0.3
## How far a dodge carries the ship sideways, on top of any strafe.
@export var dodge_distance: float = 63.0
## How far a dodge carries the ship up or down, on top of any rise or sink. It stops at the altitude
## ceiling and the ground clearance.
@export var vertical_dodge_distance: float = 35.0
## How far the cockpit interior's nose tilts into a vertical dodge: up dodging up, down dodging down.
@export_range(0.0, 45.0, 0.1, "degrees") var vertical_dodge_tilt_degrees: float = 12.0
## How much further the camera pitches during a vertical dodge, on top of its rise and sink pitch.
@export_range(0.0, 30.0, 0.1, "degrees") var vertical_dodge_camera_degrees: float = 4.0
## How long a dodge takes. It holds its speed for most of the way and eases out at the end.
@export var dodge_time: float = 0.75
## How far the cockpit interior leans into a sideways dodge. The camera never rolls.
@export_range(0.0, 90.0, 0.1, "degrees") var dodge_bank_degrees: float = 18.0
## Time for the interior (and the camera's extra pitch) to level out again after a dodge.
@export var dodge_bank_return: float = 0.4
## How much the camera's field of view widens at a dodge's peak, a quick punch that sells its speed.
@export_range(0.0, 40.0, 0.1, "degrees") var dodge_fov_kick: float = 8.0
## How long the punch lasts, out and back.
@export var dodge_fov_time: float = 0.8
## Using a Zurd Augment's token punches the view out this much (plan 2026-12-16-punchier-augment-use),
## easing back over [member augment_fov_time], the world's 1 s super-saturated hold.
@export_range(0.0, 40.0, 0.1, "degrees") var augment_fov_kick: float = 8.0
@export var augment_fov_time: float = 1.0

@export_group("Dash")
## A double tap of forward (within [member dodge_tap_window]) dashes (plan 2026-12-12-dash): a costly,
## rare burst straight ahead, following the nose, to escape the Zurds or catch a drifting sculpture.
## It needs [member LaunchStamina.dash_cost] of room on the meter. It throws off every latched Zurd.
## How far a dash carries the ship in all, on top of its own flying.
@export var dash_distance: float = 270.0
## The dash's top speed. It surges up to it, holds it as long as the distance needs, then eases off.
@export var dash_speed: float = 110.0
## How long the surge up to [member dash_speed] takes.
@export var dash_ramp_time: float = 0.15
## How long the dash takes to ease back into normal flight.
@export var dash_ease_time: float = 1.0
## How much the field of view widens at full dash speed.
@export_range(0.0, 40.0, 0.1, "degrees") var dash_fov_kick: float = 15.0
## How far the cockpit interior's nose dips at full dash speed.
@export_range(0.0, 30.0, 0.1, "degrees") var dash_tilt_degrees: float = 4.0
## How strongly the screen's edges blur at full dash speed (0: not at all).
@export_range(0.0, 1.0) var dash_blur_strength: float = 1.0
## Above this share of [member dash_speed], hitting a sculpture breaks it apart: the object hit and
## the [member dash_break_share] of its other objects nearest to it.
@export_range(0.0, 1.0) var dash_break_speed: float = 0.8
@export_range(0.0, 1.0) var dash_break_share: float = 0.5

@export_group("Knocks")
## How fast a knock's push fades (per second). A Zurd latched onto the ship (Blend 1) or charging it
## (Blend 3) knocks it (plan 2026-11-28-tougher-zurds-variants).
@export var knock_slowdown: float = 4.0

@export_group("Collision Interaction")
@export var push_force: float = 12.0
@export var min_impact_speed: float = 2.0

var ship: CharacterBody3D
var cockpit: Node3D
var camera: Camera3D
## The cockpit's `Interior` node, which banks in turns. Null if the cockpit has none.
var interior: Node3D
## The interior's current bank, in degrees. Positive leans left (turning left).
var bank_degrees: float = 0.0
## The eased bank from turning and strafing, before a dodge's lean is added.
var _steer_bank: float = 0.0
## The eased nose tilt from rising and sinking, before a vertical dodge's tilt is added.
var _steer_pitch: float = 0.0
## The interior's current pitch, in degrees. Positive tilts the nose up (rising).
var pitch_degrees: float = 0.0
## The camera's current pitch on top of its resting tilt, in degrees. Positive looks up (rising).
var camera_pitch_degrees: float = 0.0

## Speed along the ship's facing; negative in reverse.
var forward_speed: float = 0.0
var vertical_speed: float = 0.0
## 0 while the pilot flies, 1 once the ship hovers. Scales the bob.
var hover_amount: float = 0.0
## 0 until the ship has been left alone, 1 once it floats fully. Scales the turn, orbit and swell.
var float_amount: float = 0.0

var _thrust: float = 0.0
var _turn: float = 0.0
var _lift: float = 0.0
## Eased strafe input: positive is right.
var _strafe: float = 0.0
var _hover_time: float = 0.0
## Seconds since any control was last used.
var _idle_time: float = 0.0
## The controls that end the idle float ([method get_controls]).
var _controls: Array[StringName] = get_controls()
## Seconds into this float, and its random start, so each float takes a different path.
var _float_time: float = 0.0
var _float_seed: float = 0.0
var _base_cockpit_position: Vector3 = Vector3.ZERO
## A knock's push, fading, and its shake: time left, length and size.
var _knock_velocity: Vector3 = Vector3.ZERO
var _shake_left: float = 0.0
var _shake_time: float = 0.0
var _shake_size: float = 0.0
## The launch stamina meter a dodge pays into. Null: dodges are free.
var stamina: LaunchStamina
## The last strafe tap waiting for its pair, and when it came (seconds of flight).
var _tap_action: StringName = &""
var _tap_time: float = 0.0
var _flight_time: float = 0.0
## The dodge under way: its sideways direction (fixed when it starts) and seconds into it.
var _dodge_direction: Vector3 = Vector3.ZERO
var _dodge_elapsed: float = INF
## The dodge's lean, -1 (left) to 1 (right), and seconds since the field-of-view punch started.
var _dodge_lean: float = 0.0
## A vertical dodge's tilt, -1 (down) to 1 (up).
var _dodge_tilt: float = 0.0
## The distance of the dodge under way: [member dodge_distance] sideways, else
## [member vertical_dodge_distance].
var _dodge_length: float = 0.0
var _fov_elapsed: float = INF
var _augment_fov_elapsed: float = INF
var _base_fov: float = 75.0
## How many dodges and dashes have started, so a latched Zurd can count those since it latched on.
var dodge_count: int = 0
var dash_count: int = 0
## Seconds into the dash under way (INF: none), and its speed now as a share of [member dash_speed].
var _dash_elapsed: float = INF
var _dash_amount: float = 0.0
## This frame's dash, as a velocity (zero with none).
var _dash_velocity: Vector3 = Vector3.ZERO
## The ship's speed going into its latest move, for a Disco-Tec hit.
var _impact_speed: float = 0.0
## The full-screen rect that blurs the screen's edges during a dash.
var _dash_blur: ColorRect


func setup(player_ship: CharacterBody3D, player_cockpit: Node3D, player_camera: Camera3D) -> void:
	ship = player_ship
	cockpit = player_cockpit
	camera = player_camera

	# The view never pitches or rolls, even if the ship was placed tilted.
	ship.global_basis = Basis(Vector3.UP, ship.global_rotation.y)
	if cockpit:
		cockpit.rotation = Vector3.ZERO
		_base_cockpit_position = cockpit.position
		interior = cockpit.get_node_or_null(^"Interior") as Node3D
	if camera:
		camera.rotation = Vector3(-deg_to_rad(camera_tilt_degrees), 0.0, 0.0)
		_base_fov = camera.fov
	stamina = ship.get_node_or_null(^"LaunchStamina") as LaunchStamina
	_add_dash_blur()
	if not EventBus.augment_used.is_connected(_on_augment_used):
		EventBus.augment_used.connect(_on_augment_used)


func _on_augment_used(_id: StringName) -> void:
	_augment_fov_elapsed = 0.0


## The view's widening from using an augment's token now, 0 to 1 (a quick punch out, easing back).
func get_augment_punch() -> float:
	var u := _augment_fov_elapsed / maxf(augment_fov_time, 0.001)
	if u < 0.12:
		return u / 0.12
	return 1.0 - smoothstep(0.12, 1.0, u)


## Puts the dash's edge blur on the ship: a full-screen rect on a canvas layer below the HUDs, hidden
## until a dash.
func _add_dash_blur() -> void:
	var layer := CanvasLayer.new()
	layer.name = "DashBlur"
	layer.layer = -1
	ship.add_child.call_deferred(layer)
	_dash_blur = ColorRect.new()
	_dash_blur.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dash_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = DASH_BLUR_SHADER
	_dash_blur.material = material
	_dash_blur.visible = false
	layer.add_child(_dash_blur)


func _physics_process(delta: float) -> void:
	if not ship or not cockpit:
		return
	_process_flight(delta)


func _process_flight(delta: float) -> void:
	var thrust_input := Input.get_axis(&"ship_reverse", &"ship_forward")
	var turn_input := Input.get_axis(&"ship_turn_right", &"ship_turn_left")
	var lift_input := Input.get_axis(&"ship_sink", &"ship_rise")
	var strafe_input := Input.get_axis(&"ship_strafe_left", &"ship_strafe_right")
	var has_input := thrust_input != 0.0 or turn_input != 0.0 or lift_input != 0.0 or strafe_input != 0.0

	_ease_inputs(thrust_input, turn_input, lift_input, delta)
	_strafe = move_toward(_strafe, strafe_input, delta / maxf(input_ramp_time, 0.001))
	_flight_time += delta
	_read_dodge_taps()
	_apply_thrust(delta)
	_apply_turn(delta)
	_update_bank(delta)
	_update_hover(has_input, delta)
	_update_float(delta)
	ship.global_rotate(Vector3.UP, deg_to_rad(_get_float_turn_rate()) * delta)

	# A vertical dodge goes through the altitude limits with the rise and sink, so it stops at them.
	var dodge_velocity := _get_dodge_velocity(delta)
	_update_dodge_look(delta)
	vertical_speed = _limit_vertical_speed(_lift * _get_rise_speed() + dodge_velocity.y, delta)
	ship.velocity = -ship.global_basis.z * forward_speed + Vector3.UP * vertical_speed + _get_float_velocity(delta)
	ship.velocity += ship.global_basis.x * _strafe * max_strafe_speed * _get_disco_scale()
	ship.velocity += Vector3(dodge_velocity.x, 0.0, dodge_velocity.z)
	# A dash follows the nose: straight ahead, wherever the ship now faces.
	_dash_velocity = -ship.global_basis.z * _get_dash_speed(delta)
	ship.velocity += _dash_velocity
	ship.velocity += _knock_velocity
	_knock_velocity *= exp(-knock_slowdown * delta)
	_shake_left = maxf(_shake_left - delta, 0.0)
	var pre_slide_velocity := ship.velocity
	_impact_speed = pre_slide_velocity.length()
	ship.move_and_slide()

	_update_bob()
	_handle_collisions(pre_slide_velocity, delta)


func _ease_inputs(thrust_input: float, turn_input: float, lift_input: float, delta: float) -> void:
	var step := delta / maxf(input_ramp_time, 0.001)
	_thrust = move_toward(_thrust, thrust_input, step)
	_turn = move_toward(_turn, turn_input, step)
	_lift = move_toward(_lift, lift_input, step)


func _apply_thrust(delta: float) -> void:
	var disco := is_disco()
	var forward_top := disco_forward_speed if disco else max_forward_speed
	var top_speed := forward_top if _thrust >= 0.0 else max_reverse_speed * _get_disco_scale()
	var target_speed := _thrust * top_speed
	var speeding_up := absf(target_speed) > absf(forward_speed) and target_speed * forward_speed >= 0.0
	var rate := (disco_acceleration if disco else acceleration) if speeding_up \
			else maxf(forward_top, absf(forward_speed)) / maxf(coast_to_hover_time, 0.01)
	forward_speed = move_toward(forward_speed, target_speed, rate * delta)


func _apply_turn(delta: float) -> void:
	# Positive turns left. Left always turns the view left, also in reverse.
	var turn_scale := disco_turn_scale if is_disco() else 1.0
	ship.global_rotate(Vector3.UP, deg_to_rad(max_turn_rate_degrees) * turn_scale * _turn * delta)


## Leans the cockpit interior into the pilot's turn and, slightly, into a strafe, tilts its nose
## slightly up while rising and down while sinking, and pitches the camera the same way, all eased.
## The idle float's turns don't bank it.
func _update_bank(delta: float) -> void:
	var blend := 1.0 - exp(-3.0 * delta / maxf(bank_ease_time, 0.001))
	# Positive bank leans left: a left turn adds to it, a right strafe takes from it.
	_steer_bank = lerpf(_steer_bank, _turn * max_bank_degrees - _strafe * max_strafe_bank_degrees, blend)
	# A dodge's lean comes on top, unslowed by the bank's easing.
	bank_degrees = _steer_bank - _dodge_lean * dodge_bank_degrees
	_steer_pitch = lerpf(_steer_pitch, _lift * max_pitch_degrees, blend)
	pitch_degrees = _steer_pitch + _dodge_tilt * vertical_dodge_tilt_degrees - _dash_amount * dash_tilt_degrees
	var camera_blend := 1.0 - exp(-3.0 * delta / maxf(camera_pitch_ease_time, 0.001))
	camera_pitch_degrees = lerpf(camera_pitch_degrees, _lift * max_camera_pitch_degrees, camera_blend)
	if camera:
		var camera_pitch := camera_pitch_degrees + _dodge_tilt * vertical_dodge_camera_degrees
		camera.rotation = Vector3(deg_to_rad(camera_pitch - camera_tilt_degrees), 0.0, 0.0)
	if interior:
		# A positive roll around Z raises the right side and lowers the left, as seen from the cockpit;
		# a positive turn around X lifts the nose (the -Z end).
		interior.rotation = Vector3(deg_to_rad(pitch_degrees), 0.0, deg_to_rad(bank_degrees))


## Starts a dodge when one strafe, rise or sink control is tapped twice within
## [member dodge_tap_window]. A tap of another of them replaces the waiting one, and a dodge uses up
## its pair, so four quick taps make two dodges.
func _read_dodge_taps() -> void:
	for action: StringName in [&"ship_strafe_left", &"ship_strafe_right", &"ship_rise", &"ship_sink", &"ship_forward"]:
		if not Input.is_action_just_pressed(action):
			continue
		if action == _tap_action and _flight_time - _tap_time <= dodge_tap_window:
			_tap_action = &""
			match action:
				&"ship_strafe_right": dodge(1.0)
				&"ship_strafe_left": dodge(-1.0)
				&"ship_rise": dodge_vertical(1.0)
				&"ship_sink": dodge_vertical(-1.0)
				&"ship_forward": dash()
		else:
			_tap_action = action
			_tap_time = _flight_time


## Dodges the ship sideways: [param side] 1 to its right, -1 to its left. Returns false, doing
## nothing, while the ship is exhausted ([member stamina]).
func dodge(side: float) -> bool:
	return _start_dodge(ship.global_basis.x * signf(side), dodge_distance)


## Dodges the ship up ([param way] 1) or down (-1), [member vertical_dodge_distance] at most: it
## stops at the altitude ceiling and the ground clearance. Returns false, doing nothing, while the
## ship is exhausted.
func dodge_vertical(way: float) -> bool:
	return _start_dodge(Vector3.UP * signf(way), vertical_dodge_distance)


func _start_dodge(direction: Vector3, distance: float) -> bool:
	if stamina and not stamina.spend_dodge():
		return false
	_dodge_direction = direction
	_dodge_length = distance
	_dodge_elapsed = 0.0
	_fov_elapsed = 0.0
	dodge_count += 1
	return true


## Dashes straight ahead ([member dash_distance] in all). Returns false, doing nothing, unless the
## launch stamina meter has [member LaunchStamina.dash_cost] of room ([method LaunchStamina.can_dash]).
## A new dash restarts one under way.
func dash() -> bool:
	if stamina and not stamina.spend_dash():
		return false
	_dash_elapsed = 0.0
	dash_count += 1
	return true


## True while a dash carries the ship.
func is_dashing() -> bool:
	return _dash_elapsed < _get_dash_total_time()


## The dash's speed now as a share of [member dash_speed]: 0 with no dash, 1 at full speed.
func get_dash_amount() -> float:
	return _dash_amount


## The ship's velocity without its dash: what Zurds that move along with the ship carry, so a dash
## leaves them behind (2026-12-12 playtest).
func get_velocity_without_dash() -> Vector3:
	return ship.velocity - _dash_velocity if ship else Vector3.ZERO


## True while a dash is fast enough to break a sculpture apart ([member dash_break_speed]).
func is_dash_breaking() -> bool:
	return is_dashing() and _dash_amount >= dash_break_speed


## True while Disco-Tec runs (plan 2026-12-15-first-zurd-augments).
func is_disco() -> bool:
	return ZurdAugments.is_on(Toolbox.DISCO_TEC)


## True while a hit breaks a sculpture apart: a dash near full speed, or Disco-Tec flight as fast.
func is_breaking() -> bool:
	return is_dash_breaking() or (is_disco() and _impact_speed >= dash_break_speed * dash_speed)


## True while ramming a Zurd dispatches it: in a dash, or while Disco-Tec runs.
func is_ramming() -> bool:
	return is_dashing() or is_disco()


## Reverse, strafe and rise / sink speed scale: [member disco_speed_scale] while Disco-Tec runs, else 1.
func _get_disco_scale() -> float:
	return disco_speed_scale if is_disco() else 1.0


func _get_rise_speed() -> float:
	return rise_speed * _get_disco_scale()


## How long the dash holds full speed, so the whole dash covers [member dash_distance]: the surge and
## the ease-out each cover half their time at full speed.
func _get_dash_hold_time() -> float:
	var speed := maxf(dash_speed, 0.001)
	return maxf(dash_distance / speed - dash_ramp_time * 0.5 - dash_ease_time * 0.5, 0.0)


func _get_dash_total_time() -> float:
	return dash_ramp_time + _get_dash_hold_time() + dash_ease_time


## How far the dash has carried the ship [param time] seconds in: a straight surge, a hold, and a
## cosine ease-out.
func _get_dash_travel(time: float) -> float:
	var ramp := maxf(dash_ramp_time, 0.001)
	var hold := _get_dash_hold_time()
	var easing := maxf(dash_ease_time, 0.001)
	if time <= ramp:
		return dash_speed * time * time / (2.0 * ramp)
	var travel := dash_speed * ramp * 0.5
	if time <= ramp + hold:
		return travel + dash_speed * (time - ramp)
	travel += dash_speed * hold
	var u := minf((time - ramp - hold) / easing, 1.0)
	return travel + dash_speed * easing * (0.5 * u + sin(PI * u) / (2.0 * PI))


## This frame's dash speed (along the nose): exactly the travel covered this frame, so the whole dash
## covers [member dash_distance]. Also keeps [member _dash_amount] for the look.
func _get_dash_speed(delta: float) -> float:
	if not is_dashing() or delta <= 0.0:
		_dash_amount = 0.0
		return 0.0
	var from := _dash_elapsed
	_dash_elapsed += delta
	var to := minf(_dash_elapsed, _get_dash_total_time())
	var speed := (_get_dash_travel(to) - _get_dash_travel(from)) / delta
	_dash_amount = clampf(speed / maxf(dash_speed, 0.001), 0.0, 1.0)
	return speed


## True while a dodge carries the ship.
func is_dodging() -> bool:
	return _dodge_elapsed < dodge_time


## The direction of the latest dodge, in world space (zero before the first).
func get_dodge_direction() -> Vector3:
	return _dodge_direction


## This frame's share of the dodge: the ship covers exactly its distance over
## [member dodge_time], keeping up its speed and easing out at the end (sin(t · π/2)).
func _get_dodge_velocity(delta: float) -> Vector3:
	if not is_dodging() or delta <= 0.0:
		return Vector3.ZERO
	var time := maxf(dodge_time, 0.001)
	var from := _dodge_elapsed / time
	_dodge_elapsed += delta
	var to := minf(_dodge_elapsed / time, 1.0)
	var covered := sin(to * PI * 0.5) - sin(from * PI * 0.5)
	return _dodge_direction * _dodge_length * covered / delta


## The dodge's lean or nose tilt (quick into it, easing back over [member dodge_bank_return]) and the
## field-of-view punch (a quick widening and a slower return).
func _update_dodge_look(delta: float) -> void:
	var side := signf(_dodge_direction.dot(ship.global_basis.x)) if is_dodging() else 0.0
	var way := signf(_dodge_direction.y) if is_dodging() else 0.0
	var rate := 1.0 / maxf(dodge_time * 0.3, 0.001) if is_dodging() else 1.0 / maxf(dodge_bank_return, 0.001)
	_dodge_lean = move_toward(_dodge_lean, side, rate * delta)
	_dodge_tilt = move_toward(_dodge_tilt, way, rate * delta)
	_update_dash_blur()
	if not camera:
		return
	_fov_elapsed += delta
	_augment_fov_elapsed += delta
	var u := _fov_elapsed / maxf(dodge_fov_time, 0.001)
	var punch := 0.0
	if u < 0.2:
		punch = u / 0.2
	elif u < 1.0:
		punch = 1.0 - smoothstep(0.2, 1.0, u)
	# A dash widens the view with its speed, on top of any dodge's punch and Disco-Tec's speed.
	camera.fov = _base_fov + dodge_fov_kick * punch + dash_fov_kick * _dash_amount \
			+ disco_fov_kick * get_overspeed() + augment_fov_kick * get_augment_punch()


## How far forward flight is over its normal top speed, toward Disco-Tec's: 0 at
## [member max_forward_speed] or slower, 1 at [member disco_forward_speed].
func get_overspeed() -> float:
	var span := disco_forward_speed - max_forward_speed
	if span <= 0.0:
		return 0.0
	return clampf((forward_speed - max_forward_speed) / span, 0.0, 1.0)


## Blurs the screen's edges with the dash's speed; hidden otherwise.
func _update_dash_blur() -> void:
	if _dash_blur == null:
		return
	var amount := _dash_amount * dash_blur_strength
	_dash_blur.visible = amount > 0.001
	if _dash_blur.visible:
		(_dash_blur.material as ShaderMaterial).set_shader_parameter(&"amount", amount)


## True while the dash's edge blur shows.
func is_dash_blur_showing() -> bool:
	return _dash_blur != null and _dash_blur.visible


func _update_hover(has_input: bool, delta: float) -> void:
	_hover_time += delta
	var is_idle := not has_input and absf(forward_speed) <= HOVER_SPEED
	hover_amount = move_toward(hover_amount, 1.0 if is_idle else 0.0, delta / maxf(hover_blend_time, 0.01))


## True once the ship has been left alone for [member float_delay].
func is_floating() -> bool:
	return _idle_time >= float_delay


func _update_float(delta: float) -> void:
	_idle_time = 0.0 if _is_any_control_used() else _idle_time + delta
	var floating := is_floating()
	if floating and float_amount <= 0.0:
		_float_time = 0.0
		_float_seed = randf() * TAU
	var blend := float_blend_in if floating else float_blend_out
	float_amount = move_toward(float_amount, 1.0 if floating else 0.0, delta / maxf(blend, 0.01))
	if float_amount > 0.0:
		_float_time += delta


## Every control that counts as someone playing: each action a controller can drive
## ([constant ControllerProfile.ACTIONS], from keys and buttons alike) and the mouse swat. Any of them
## ends the idle float. Built from the controller actions, so a new control can't be missed. The
## progress overlay's and the pause screen's buttons aren't: they pause the game instead (plans
## 2026-12-06-progress-screen, 2026-12-07-pause-screen).
static func get_controls() -> Array[StringName]:
	var controls: Array[StringName] = ControllerProfile.ACTIONS.duplicate()
	controls.erase(ProgressOverlay.OPEN_ACTION)
	controls.erase(PauseScreen.PAUSE_ACTION)
	controls.append(MOUSE_SWAT)
	return controls


func _is_any_control_used() -> bool:
	for action in _controls:
		if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
			return true
	return false


## The float's turn (degrees per second, positive to the left): two slow waves, so its pace wanders
## and it eases through a stop whenever it changes direction.
func _get_float_turn_rate() -> float:
	if float_amount <= 0.0:
		return 0.0
	var wave := 0.7 * sin(0.045 * _float_time + _float_seed) + 0.3 * sin(0.13 * _float_time + _float_seed * 2.0)
	var strength := absf(wave)
	var rate := lerpf(float_turn_rate.x, float_turn_rate.y, clampf(strength, 0.0, 1.0))
	return signf(wave) * rate * smoothstep(0.0, 0.2, strength) * float_amount


## Where the orbit is at [param time], from a middle that stays put: a loop whose size and middle
## wander, so the path doesn't repeat and the ship stays in the same part of the world.
func _get_orbit_offset(time: float) -> Vector3:
	var radius := float_orbit_radius * (1.0 + 0.3 * sin(0.037 * time + _float_seed))
	var angle := _float_seed + time * 0.7 * float_orbit_speed / maxf(float_orbit_radius, 0.01) + 0.6 * sin(0.023 * time)
	var wander := Vector3(sin(0.013 * time), 0.0, cos(0.017 * time + _float_seed)) * float_orbit_radius * 0.4
	return Vector3(cos(angle), 0.0, sin(angle)) * radius + wander


func _get_float_velocity(delta: float) -> Vector3:
	if float_amount <= 0.0:
		return Vector3.ZERO
	var along_orbit := (_get_orbit_offset(_float_time + delta) - _get_orbit_offset(_float_time)) / delta
	return along_orbit.limit_length(float_orbit_speed) * float_amount


func _limit_vertical_speed(wanted_speed: float, delta: float) -> float:
	var height := ship.global_position.y
	var floor_height := _get_floor_height()
	var next_height := height + wanted_speed * delta
	if next_height < floor_height:
		# Climb back no faster than the ship can rise, so it rides up over hills without snapping.
		return minf((floor_height - height) / delta, _get_rise_speed())
	if next_height > altitude_ceiling:
		return maxf((altitude_ceiling - height) / delta, -_get_rise_speed())
	return wanted_speed


func _get_floor_height() -> float:
	var origin := ship.global_position
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * GROUND_PROBE_LENGTH, ground_mask)
	var hit := ship.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return lowest_altitude
	var ground: Vector3 = hit["position"]
	return ground.y + ground_clearance


func _update_bob() -> void:
	# The whole cockpit (camera and visible floor) bobs together, so the floor stays fixed in the view.
	var wave := sin(TAU * hover_bob_frequency * _hover_time)
	# Floating, a second slower wave makes the swell uneven, like water.
	var swell := 0.65 * wave + 0.35 * sin(TAU * hover_bob_frequency * 0.63 * _hover_time + 1.1)
	var height := lerpf(hover_bob_height, float_swell_height, float_amount)
	var bob := lerpf(wave, swell, float_amount) * height * hover_amount
	cockpit.position = _base_cockpit_position + Vector3(0.0, bob, 0.0) + _get_shake()


## Knocks the ship: [param push] is added to its velocity and fades, and the view shakes for
## [param shake_time] seconds by up to [param shake_size] metres. The shake only moves the cockpit
## sideways and up and down; the view never pitches or rolls.
func knock(push: Vector3, shake_time: float = 0.0, shake_size: float = 0.0) -> void:
	_knock_velocity += push
	if shake_time > 0.0 and shake_size > 0.0:
		_shake_time = shake_time
		_shake_left = shake_time
		_shake_size = shake_size


## True while a knock still shakes the view.
func is_shaking() -> bool:
	return _shake_left > 0.0


func _get_shake() -> Vector3:
	if _shake_left <= 0.0:
		return Vector3.ZERO
	var strength := _shake_size * _shake_left / maxf(_shake_time, 0.001)
	return Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * strength


func _handle_collisions(pre_slide_velocity: Vector3, delta: float) -> void:
	var impulse_force := pre_slide_velocity.length() * push_force * delta

	for i in ship.get_slide_collision_count():
		var collision := ship.get_slide_collision(i)
		var collider := collision.get_collider()

		if not collider:
			continue

		if collider is RigidBody3D:
			var body := collider as RigidBody3D
			var push_dir := -collision.get_normal()
			var impact_offset := collision.get_position() - body.global_position
			body.apply_impulse(push_dir * impulse_force, impact_offset)

		var incoming_speed := -pre_slide_velocity.dot(collision.get_normal())

		if incoming_speed >= min_impact_speed:
			impact_occurred.emit(collider, impulse_force, collision.get_collider_shape())
