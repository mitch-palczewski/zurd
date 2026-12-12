class_name Zurd
extends CharacterBody3D

## A Zurd (Zurd Core Design Doc §5, §6, §12). Its role ([ZurdRole]) gives it a home and what angers
## it most; its temperament ([ZurdTemperament]) makes it an individual. It has its own anger
## ([ZurdAnger]), raised by what it perceives itself, and turns Hostile from it.
## Passive, it grazes every loose object it sees that has been loose a while, going after them at an
## easy pace and eating them slowly. Otherwise it keeps to its home: a Shadow to its spot around the
## ship in the players' view (swooping back when it has been out of view), a Grazer to its pack, a
## Pursuit Zurd sweeping across the view.
## Hostile, it hunts by role: a Shadow or Pursuit Zurd the loose objects nearest the ship, a Grazer
## around its pack (sculptures included). One calming down finishes the target it has first. It
## keeps out of the space around the ship, except to fetch food there.
## A timid Zurd flees and calms after one swat; a bolder one is stunned by the first swats and gets
## angrier with each, until the last drives it away from the ship for a while. A launched object
## flying into it is food: it snatches it, eats it quickly and calms a little (§12.7).
## It grows with every part it eats, up to a cap, and stays big: bigger is slower and takes more
## swats (§12.4). A new cloud near it sets it chasing the cloud, snapping at it and bouncing off,
## tumbling, until it gives up and goes home (§12.5, plan 2026-12-12-cloud-chase-returns).

const GROUP := &"zurds"
## Seconds between checks of the ground under a Shadow or Pursuit Zurd's spot.
const CRUISE_GROUND_CHECK := 0.5

@export_group("Components")
@export var sight_component: ZurdSightComponent
@export var movement_component: ZurdMovementComponent
@export var mouth_component: ZurdMouthComponent
## Catches launched objects flying into the Zurd (objects layer). Larger than the body, so an object
## is caught before it bounces off.
@export var hit_area: Area3D
## The placeholder health bar: swats taken so far.
@export var health_label: Label3D
## Gets the placeholder role and Hostile tints.
@export var body_mesh: MeshInstance3D

@export_group("Anger")
## Anger at which it turns Hostile.
@export_range(0.0, 1.0) var hostile_threshold: float = 0.55
## A Hostile Zurd calms only once its anger is below this.
@export_range(0.0, 1.0) var calm_threshold: float = 0.3
## Seconds without anything holding or raising its anger before it starts to fall.
@export var calm_delay: float = 3.0
## How fast its anger falls, per second (times its patience).
@export var decay_rate: float = 0.05
## Least time it stays Hostile before it can calm down.
@export var hostile_cooldown: float = 10.0

@export_group("Passive")
## Seconds a Passive Zurd takes to eat a bite (a Hostile one takes the mouth's eat_duration).
@export var passive_eat_time: float = 3.0
## A Passive Zurd grazes every loose object it sees once the object has been loose this long (plan
## 2026-11-28-detach-grazing-markers-strafe), so fresh launches have time to join a sculpture.
@export var graze_delay: float = 20.0

@export_group("Feeding")
## Least speed a launched object needs, flying into the Zurd, to count as thrown to it. Food the Zurd
## flies into itself is slow.
@export var object_hit_speed: float = 8.0
## How much faster than a Hostile bite it eats an object thrown to it.
@export var catch_eat_speed: float = 4.0

@export_group("Threat")
## Seconds a Hostile bite takes at Threat 5; at Threat 0 it takes the mouth's eat_duration (plan
## 2026-11-28-tougher-zurds-variants, Blend 1).
@export var full_threat_bite_time: float = 1.75
## At Threat 5 (plan 2026-11-28-tougher-zurds-variants, Blends 2 and 3): the swats that drive off a bold
## Zurd (min, max by boldness), a swat's stun and the time a driven-off Zurd stays away. Each moves
## there from its Threat 0 value as the Threat Level rises. A timid Zurd still flees at one swat.
@export var full_threat_bold_swats: Vector2i = Vector2i(3, 5)
@export var full_threat_stun_time: float = 1.2
@export var full_threat_away_time: float = 12.0

@export_group("Ship Attack")
## A Hostile Zurd with nothing to eat that can see the ship may attack it (plan
## 2026-11-28-final-thieves-duelists): every this many seconds it tries, with a chance of the Threat factor.
@export var ship_attack_roll_interval: float = 2.0
## Seconds it keeps going for the ship, to latch on or charge, before it gives up; it gives up at once
## when it loses sight of the ship. Then it waits its cooldown. Without it a Zurd slower than the ship
## could chase it across the map (plan 2026-12-01-pre-merge-prune).
@export var ship_attack_give_up_time: float = 8.0
## The chance an attack is a latch (Thieves) rather than a charge (Duelists).
@export_range(0.0, 1.0) var latch_chance: float = 0.5
## It latches on once it's this close to the ship (plus its own body radius).
@export var latch_distance: float = 15.0
## Launch stamina it adds to the ship's meter per second while latched, at Threat 5 (scaled by the
## Threat factor).
@export var latch_strain: float = 8.0
## Seconds it holds on before letting go by itself.
@export var latch_time: float = 8.0
## Seconds after it lets go (or is knocked off) before it may go for the ship again.
@export var latch_cooldown: float = 12.0
## Seconds between its bumps while latched.
@export var bump_interval: float = 1.5
## A bump at Threat 5 (scaled by the Threat factor), while latched (Blend 1) or charging (Blend 3): a
## shove (m/s) and a shake (seconds, metres).
@export var bump_speed: float = 6.0
@export var bump_shake_time: float = 0.3
@export var bump_shake_size: float = 0.15
## How fast it pushes off when it lets go (m/s).
@export var let_go_speed: float = 30.0
## Pulses per second of its red while latched.
@export var latch_pulse_rate: float = 3.0

@export_group("Ship Charge")
## A charge (plan 2026-11-28-tougher-zurds-variants, Blend 3), one of the two ship attacks. The bump is the
## Ship Attack group's.
## It bumps the ship once it's this close (plus its own body radius).
@export var charge_reach: float = 15.0
## After a bump it bounces back this far from the ship, then may charge again after the cooldown.
@export var bounce_back_distance: float = 60.0
@export var charge_cooldown: float = 8.0

@export_group("Hits")
## Boldness below which a Zurd is timid: one swat drives it off and calms it.
@export_range(0.0, 1.0) var timid_below: float = 0.3
## Swats that drive off a Zurd that isn't timid: from just above timid to the boldest, before growth
## adds more.
@export var bold_swats: Vector2i = Vector2i(2, 4)
@export var stun_time: float = 2.0
## Speed a hit throws the Zurd back at, easing to a stop over the stun.
@export var knockback_speed: float = 120.0
## How fast a hit sets it tumbling (radians per second), easing off at swat_tumble_slowdown.
@export var swat_tumble_speed: float = 14.0
@export var swat_tumble_slowdown: float = 2.5
## Seconds the last swat throws it before it flies off.
@export var drive_off_throw_time: float = 0.7
## Least time between two hits that count, so one swat (a spread of projectiles) or one ram (contact
## over several frames) counts once.
@export var hit_cooldown: float = 0.4

@export_group("Driven Off")
## How far from the ship (on the ground plane) a driven-off Zurd flies before it stops.
@export var retreat_distance: float = 300.0
## How long it stays away before it comes back.
@export var away_time: float = 20.0

@export_group("Growth")
## Size it gains per part it eats (1 is the Zurd as built). It stays big.
@export var growth_per_bite: float = 0.1
## The largest it grows.
@export var max_size: float = 4.5
## Bigger is slower: its speeds are multiplied by its size to the power of minus this (at 0.3, a
## 4.5× Zurd moves at about 64%).
@export var size_slowdown: float = 0.3
## Growth that adds one swat to drive it off. A timid Zurd still flees at the first.
@export var growth_per_swat: float = 1.0

@export_group("Shadow")
## Seconds a Shadow may be out of the camera's view before it swoops back to its spot.
@export var view_lost_time: float = 1.5
## Speed it swoops back at (the ship flies at up to 55 m/s).
@export var swoop_speed: float = 90.0

@export_group("Cloud Chase")
## Seconds it chases a cloud before it gives up and goes home (min, max; rolled each time it starts a
## chase).
@export var chase_time: Vector2 = Vector2(14.0, 18.0)
## Speed it chases the cloud at.
@export var chase_speed: float = 50.0
## Within this distance of the cloud's edge it lunges at it, this many times faster, to snap.
@export var snap_lunge_distance: float = 15.0
@export var snap_lunge_boost: float = 2.0
## How far (metres) its mouth gets into the cloud itself before it snaps and bounces off, so it
## visibly bites into the cloud rather than the air around it.
@export var bite_depth: float = 1.5
## Seconds a snap lasts: its body squashes flat, then stretches long, then springs back.
@export var snap_time: float = 0.25
## How far the snap squashes and stretches its body (0.4: down to 60% and up to 140%).
@export_range(0.0, 0.9) var snap_squash: float = 0.4
## Seconds a bounce off the cloud lasts.
@export var bounce_time: float = 0.8
## Speed it bounces off at, easing to a stop over the bounce.
@export var bounce_speed: float = 25.0
## How fast it tumbles while it bounces off (radians per second), around a random axis.
@export var bounce_spin: float = 12.0
## Seconds after it gives up on a cloud before it may chase that cloud again, should the cloud pass
## it while still rising (plan 2026-12-12-cloud-chase-returns).
@export var chase_rest: float = 10.0

@export_group("Pursuit")
## How fast a Pursuit Zurd with nothing to eat sweeps across the players' view (radians of its sweep
## per second).
@export var pursuit_sweep_speed: float = 0.35

@export_group("Fleeing")
## How steeply a driven-off Zurd climbs or dives as it flees (min, max; 1 is 45 degrees). Shallow,
## so it stays in the players' view a little longer (plan 2026-12-01-pre-merge-prune).
@export var retreat_climb: Vector2 = Vector2(0.05, 0.15)

@export_group("Look")
## Its colour says what it's doing, nothing else (plan 2026-11-25-zurd-colour-only). Placeholder
## overlays over the body. Hostile:
@export var hostile_color: Color = Color(1.0, 0.1, 0.1, 0.5)
## Calm, anger building: the first bit of anger, then just below the hostile point.
@export var warming_color: Color = Color(1.0, 0.6, 0.1, 0.05)
@export var warmed_color: Color = Color(1.0, 0.25, 0.1, 0.32)
## Calm and going for food or eating it.
@export var eating_color: Color = Color(0.7, 0.4, 1.0, 0.32)
## Anger shows over eating once it's past this share of the hostile point.
@export_range(0.0, 1.0) var anger_over_eating: float = 0.5
## Stunned: flashes of this colour, this many a second.
@export var stunned_color: Color = Color(1.0, 1.0, 1.0, 0.65)
@export var stun_flash_rate: float = 5.0
## Driven off or leaving.
@export var driven_off_color: Color = Color(0.5, 0.5, 0.55, 0.55)

## Set by the [ZurdDirector] that directs this Zurd.
var director: ZurdDirector
## The difficulty it was spawned at, set by the director before [method setup] (plan
## 2026-12-01-difficulty-setting). Null counts as Normal: no change.
var difficulty: DifficultyLevel
## Its role (set by [method setup]); null until then, when it acts like a Grazer without a pack.
var role: ZurdRole
var temperament := ZurdTemperament.new()
var anger := ZurdAnger.new()
var is_hostile: bool = false
## True while a Hostile Zurd calming down finishes the target it has; then it turns Passive.
var is_calming: bool = false
## Seconds since the Zurd turned Hostile.
var hostile_time: float = 0.0
## Swats since it last came back from being driven off.
var swats: int = 0
## Swats that drive it off, from its boldness and growth.
var drive_off_swats: int = 3
## Its size: 1 is the Zurd as built. It starts at its temperament's body size and grows as it eats
## (see [method set_size]).
var size: float = 1.0
## How often it has bounced off a cloud.
var cloud_bounces: int = 0

## A Grazer's pack: its middle (world; the director moves it as the pack roams), the radius the
## members wander in, the radius a Hostile member hunts in, and the pack's index among the director's
## packs (-1 for a Zurd spawned by hand, whose pack stays where it spawned).
var pack_center: Vector3
var pack_radius: float = 60.0
var hunt_radius: float = 250.0
var pack_index: int = -1
## A Shadow's spot: its bearing from the ship's heading (radians), distance and height from the ship.
var ship_bearing: float = 0.0
var ship_distance: float = 200.0
var ship_height: float = 0.0
## A Shadow or Pursuit Zurd's own height (world Y), the height it's heading for, how fast it gets
## there and the seconds until it picks another. The ship's height doesn't move it directly.
var cruise_y: float = 0.0
var cruise_goal: float = 0.0
var cruise_speed: float = 6.0
var cruise_left: float = 0.0
## A Pursuit Zurd: where it is in its sweep across the view, and how far from the ship it must be,
## out of view, before it despawns when leaving. Three times that, it despawns even in view.
var pursuit_phase: float = 0.0
var leave_distance: float = 400.0

var _target: Node3D = null
## True while a Pursuit Zurd flies away to despawn.
var _leaving: bool = false
## The cloud it's chasing, the cloud's radius in its body's space, the chase time left, the time left
## of a bounce off it and of a snap at it.
var _chased_cloud: SculptureMass
var _cloud_radius: float = 1.0
var _chase_left: float = 0.0
var _bounce_left: float = 0.0
var _snap_left: float = 0.0
## How long its latest chase lasts, rolled from [member chase_time].
var _chase_length: float = 0.0
## The chased cloud's object meshes, whose boxes are the cloud it bites into.
var _cloud_meshes: Array[MeshInstance3D] = []
## Where its mouth was last frame while chasing (INF for none), and where it last bit the cloud.
var _last_mouth: Vector3 = Vector3.INF
var _last_bite: Vector3 = Vector3.ZERO
## How fast the chased cloud moves, measured from where it was last frame (INF before the first).
var _cloud_velocity: Vector3 = Vector3.ZERO
var _cloud_last_position: Vector3 = Vector3.INF
## When (game time) it last gave up on each cloud it chased. Untyped keys: a cloud may be freed.
var _chase_ended: Dictionary = {}
## Game time.
var _time: float = 0.0
## Mess it has noticed (loose objects and sculptures), so each angers it once. Untyped keys.
var _noticed: Dictionary = {}
## Mess in view at its last look.
var _mess_in_view: int = 0
var _look_timer: float = 0.0
var _stun_left: float = 0.0
## Seconds left of the throw from the swat that drove it off, and the tumble of a hit.
var _throw_left: float = 0.0
var _tumble_axis: Vector3 = Vector3.RIGHT
var _tumble_rate: float = 0.0
var _retreating: bool = false
var _away_left: float = 0.0
var _away_spot: Vector3
## Where the Zurd was driven off, for retreating when there's no ship to flee from.
var _retreat_origin: Vector3
## How much it climbs (or, below 0, dives) as it flees.
var _retreat_tilt: float = 0.0
var _has_cruise: bool = false
var _cruise_ground_left: float = 0.0
## A launched object thrown to it, which it eats before anything else.
var _caught: Node3D = null
## True while the caught object is a launch it's stealing and hasn't reached yet.
var _stealing: bool = false
## Ship attack: going for the ship, latched on (its spot in the ship's space), seconds left to hold
## on, to the next bump, to its next try, and before it may try again.
var _ship_attack: bool = false
var _latched: bool = false
var _latch_offset: Vector3 = Vector3.ZERO
var _latch_left: float = 0.0
var _bump_left: float = 0.0
var _ship_roll_left: float = 0.0
var _ship_attack_wait: float = 0.0
## Seconds it has been going for the ship, to latch on or charge.
var _attack_time: float = 0.0
## The Threat factor it last followed (see [method _follow_threat]).
var _threat_seen: float = 0.0
## Ship charge: charging, bouncing back after a bump, and seconds before it may attack again.
var _charging: bool = false
var _bouncing_back: bool = false
var _charge_wait: float = 0.0
## Its own overlay, recoloured as its behaviour changes.
var _look_material: StandardMaterial3D
## Seconds until a hit counts again.
var _hit_cooldown_left: float = 0.0
var _reported_anger: float = 0.0
## Seconds a Shadow has been out of the camera's view, and whether it's swooping back.
var _out_of_view_time: float = 0.0
var _swooping: bool = false
## Its parts at size 1: shape radii (the shapes are its own copies) and node positions.
var _base_radii: Dictionary[CollisionShape3D, float] = {}
var _base_positions: Dictionary[Node3D, Vector3] = {}
var _base_mesh_scale: Vector3 = Vector3.ONE
var _body_shape: CollisionShape3D


func _ready() -> void:
	add_to_group(GROUP)
	_look_material = _make_tint(Color(1.0, 1.0, 1.0, 0.0))
	_capture_parts()
	if hit_area:
		hit_area.body_entered.connect(_on_hit_area_body_entered)
	EventBus.object_eaten.connect(_on_object_eaten)
	if role == null:
		_apply_anger_settings()
	set_size(temperament.body)
	_update_look()
	_update_health_bar()


## Gives the Zurd [param new_role] and rolls its temperament with [param rng]: its sight, what angers
## it, its speeds, its size and how many swats drive it off. Called once, by the director, before it
## spawns.
func setup(new_role: ZurdRole, rng: RandomNumberGenerator) -> void:
	temperament = ZurdTemperament.roll(new_role, rng)
	if movement_component:
		movement_component.wander_speed *= temperament.pace
		movement_component.hunting_speed *= temperament.pace
		movement_component.feeding_speed *= temperament.pace
		if new_role.home == ZurdRole.Home.PURSUIT:
			movement_component.hunting_speed = new_role.travel_speed * temperament.pace
	set_role(new_role)


## Switches the Zurd to [param new_role], keeping its temperament and its anger.
func set_role(new_role: ZurdRole) -> void:
	role = new_role
	if sight_component:
		sight_component.sight_radius = role.sight_radius
	_apply_anger_settings()
	_look_timer = 0.0
	if is_inside_tree():
		_update_look()


func get_role_name() -> String:
	return role.role_name if role else "Zurd"



## True when [param point] is in its sight.
func can_see(point: Vector3) -> bool:
	return sight_component != null and sight_component.can_see(global_position, point)


## The director saw the ship launch while the ship was in this Zurd's sight.
func on_launch_seen() -> void:
	anger.on_launch_seen(_mess_in_view)


## Starts a Shadow or Pursuit Zurd's own height at [param height], with its own climbing speed.
func start_cruise(height: float) -> void:
	_has_cruise = true
	cruise_y = height
	cruise_goal = height
	cruise_left = randf_range(role.height_interval.x, role.height_interval.y)
	cruise_speed = randf_range(role.height_speed.x, role.height_speed.y)
	_cruise_ground_left = 0.0


## Where a Shadow's spot is now: its bearing from the ship's heading, at its distance, at the Zurd's
## own height.
func get_ship_spot() -> Vector3:
	var ship := _get_ship()
	if ship == null:
		return global_position
	var forward := -ship.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	forward = forward.normalized().rotated(Vector3.UP, ship_bearing)
	var spot := ship.global_position + forward * ship_distance
	spot.y = cruise_y if _has_cruise else ship.global_position.y + ship_height
	return spot


## Its body's radius (metres), which grows with it.
func get_body_radius() -> float:
	if _body_shape and _body_shape.shape is SphereShape3D:
		return (_body_shape.shape as SphereShape3D).radius
	return 3.0 * size


## What its size does to its speeds: 1 at size 1, less when bigger.
func get_speed_factor() -> float:
	return pow(size, -size_slowdown)


## The director's Threat factor: 0 at Threat 0 (and with no director), 1 at Threat 5.
func get_threat_factor() -> float:
	return director.get_threat_factor() if director else 0.0


## How fast it hunts while Hostile: its own hunting speed, rising with the Threat Level to its role's
## [member ZurdRole.full_threat_hunt_boost] times that at Threat 5, times the difficulty's
## [member DifficultyLevel.hostile_speed_scale].
func get_hunting_speed() -> float:
	var boost := role.full_threat_hunt_boost if role else 1.0
	return movement_component.hunting_speed * lerpf(1.0, boost, get_threat_factor()) * _get_hostile_speed_scale()


## How fast its Hostile bites go, as a multiple of the mouth's own [member ZurdMouthComponent.eat_duration]:
## 1 at Threat 0, rising with the Threat Level until a bite takes [member full_threat_bite_time] at
## Threat 5. Passive bites and caught food are unchanged.
func get_hostile_eat_speed() -> float:
	var own := mouth_component.eat_duration
	var bite := lerpf(own, minf(full_threat_bite_time, own), get_threat_factor())
	return own / maxf(bite, 0.01) * _get_hostile_speed_scale()


## The difficulty's scale on a Hostile Zurd's hunting and bites: 1 at Normal.
func _get_hostile_speed_scale() -> float:
	return difficulty.hostile_speed_scale if difficulty else 1.0


## When the Threat Level changes, the swats that drive it off follow it.
func _follow_threat() -> void:
	var factor := get_threat_factor()
	if factor == _threat_seen:
		return
	_threat_seen = factor
	_update_drive_off_swats()
	_update_health_bar()


## How long a swat stuns it: [member stun_time] at Threat 0, falling to
## [member full_threat_stun_time] at Threat 5.
func get_stun_time() -> float:
	return lerpf(stun_time, full_threat_stun_time, get_threat_factor())


## How long it stays away once driven off: [member away_time] at Threat 0, falling to
## [member full_threat_away_time] at Threat 5.
func get_away_time() -> float:
	return lerpf(away_time, full_threat_away_time, get_threat_factor())


## Makes it [param new_size] (1 is the Zurd as built), at most [member max_size] (Zurd Core Design Doc
## §12.4). Its mesh, body, mouth, hit area and labels scale together, its speeds fall with size and
## the swats that drive it off rise. The body node itself stays unscaled: Godot advises against
## scaling physics bodies.
func set_size(new_size: float) -> void:
	var old := size
	size = clampf(new_size, 0.1, maxf(max_size, 0.1))
	if not is_equal_approx(size, old):
		_apply_size(old)


func _physics_process(delta: float) -> void:
	if not sight_component or not movement_component or not mouth_component:
		return
	_time += delta
	if is_hostile:
		hostile_time += delta
	_hit_cooldown_left -= delta
	_ship_attack_wait = maxf(_ship_attack_wait - delta, 0.0)
	_charge_wait = maxf(_charge_wait - delta, 0.0)
	_follow_threat()
	anger.update(delta)
	_update_hostility()
	_report_anger()
	_update_view(delta)
	_update_look()
	_update_snap(delta)

	if _throw_left > 0.0:
		_throw_left -= delta
		_tumble(delta)
		movement_component.process_stunned(self, delta)
		return
	if _stun_left > 0.0:
		_stun_left -= delta
		_tumble(delta)
		movement_component.process_stunned(self, delta)
		return
	if _leaving:
		_process_leaving(delta)
		return
	if _retreating:
		_process_retreat(delta)
		return
	if _away_left > 0.0:
		_away_left -= delta
		if _away_left <= 0.0:
			_come_back()
		# It stays around where it retreated to until it comes back.
		movement_component.process_wander(self, _away_spot, retreat_distance * 0.2, delta)
		return
	if _chase_left > 0.0:
		_process_cloud_chase(delta)
		return
	if _latched:
		_process_latched(delta)
		return

	_look_timer -= delta
	if _look_timer <= 0.0 or not ObjectTracker.is_trackable(_target):
		_look_timer = sight_component.look_interval
		_notice_mess()
		_target = _choose_target()
	if _target:
		_ship_attack = false
		_charging = false
		_bouncing_back = false
	else:
		_update_ship_attack(delta)

	var caught := _target != null and _target == _caught
	var eat_speed := mouth_component.eat_duration / maxf(passive_eat_time, 0.01)
	if caught:
		eat_speed = catch_eat_speed
	elif is_hostile:
		eat_speed = get_hostile_eat_speed()
	mouth_component.set_target(_target, eat_speed)
	if _stealing and (not caught or mouth_component.is_eating()):
		_stealing = false
	if _target and mouth_component.is_eating():
		movement_component.process_eating(self, _target, mouth_component.get_mouth_position(), delta)
	elif _target:
		var hunt_speed := movement_component.feeding_speed
		if _stealing:
			hunt_speed = swoop_speed * get_speed_factor()
		elif is_hostile:
			hunt_speed = get_hunting_speed()
		elif caught:
			hunt_speed = -1.0
		movement_component.process_hunt(self, _target, delta, hunt_speed)
	elif _ship_attack:
		_process_ship_attack(delta)
	elif _charging or _bouncing_back:
		_process_charge(delta)
	else:
		_process_home(delta)


## Whether this Zurd, while Passive, wants to eat [param obj]: every loose object it sees, once it has
## been loose for [member graze_delay], so calm Zurds keep grazing the world clean and fresh launches
## still have time to join a sculpture (plan 2026-11-28-detach-grazing-markers-strafe).
func wants_to_eat(obj: Node3D) -> bool:
	return ObjectTracker.get_loose_age(obj) >= graze_delay


## Turns the Zurd Hostile or calms it. A driven-off Zurd can't turn Hostile until it's back. A Hostile
## Zurd calming down while it has a target finishes it first ([member is_calming]).
func set_hostile(hostile: bool) -> void:
	if hostile and ((difficulty and not difficulty.zurds_turn_hostile) or is_chasing_cloud()):
		return
	if hostile:
		is_calming = false
		if not is_hostile and not is_driven_off():
			_set_state(true)
	elif is_hostile:
		if ObjectTracker.is_trackable(_target):
			is_calming = true
		else:
			_set_state(false)


func is_stunned() -> bool:
	return _stun_left > 0.0


## True from the drive-off swat until the Zurd has stayed away for its away time.
func is_driven_off() -> bool:
	return _leaving or _retreating or _away_left > 0.0


## A cloud formed near it (Zurd Core Design Doc §12.5, plan 2026-12-12-cloud-chase-returns): it drops
## its target, any attack on the ship and its hostility (its anger falls to the calm threshold), and
## chases the cloud for a time rolled from [member chase_time], snapping at it and bouncing off, then
## gives up and goes home. [param body_radius] is the cloud's radius in its cloud body's space, before
## it grows. A driven-off Zurd ignores it.
func start_cloud_chase(cloud: SculptureMass, body_radius: float) -> void:
	if is_driven_off():
		return
	_drop_target()
	_caught = null
	_stealing = false
	_set_state(false)
	anger.value = minf(anger.value, anger.calm_threshold)
	_chased_cloud = cloud
	_cloud_radius = body_radius
	_chase_length = randf_range(chase_time.x, maxf(chase_time.x, chase_time.y))
	_chase_left = _chase_length
	_bounce_left = 0.0
	_cloud_meshes.clear()
	_last_mouth = Vector3.INF
	for piece in cloud.pieces:
		if not is_instance_valid(piece):
			continue
		for mesh_instance in piece.get_meshes():
			# The cloud's ridge lines hang under the object meshes: same shape, no need to test twice.
			if not mesh_instance.get_parent() is MeshInstance3D:
				_cloud_meshes.append(mesh_instance)
	_cloud_velocity = Vector3.ZERO
	_cloud_last_position = Vector3.INF


## How long (seconds) its latest chase lasts, as rolled from [member chase_time] when it started.
func get_chase_length() -> float:
	return _chase_length


## True while it chases a new cloud.
func is_chasing_cloud() -> bool:
	return _chase_left > 0.0


## True while its body squashes and stretches in a snap at a cloud.
func is_snapping() -> bool:
	return _snap_left > 0.0


## True when a rising [param cloud] passing it may set it chasing: it isn't driven off or chasing a
## cloud already, and it hasn't given up on this one within the last [member chase_rest] seconds.
func may_chase(cloud: SculptureMass) -> bool:
	if is_driven_off() or is_chasing_cloud():
		return false
	return not _chase_ended.has(cloud) or _time - float(_chase_ended[cloud]) >= chase_rest


## True for a reinforcement sent by the Threat Level.
func is_pursuit() -> bool:
	return role != null and role.home == ZurdRole.Home.PURSUIT


## True while a Pursuit Zurd flies away to despawn.
func is_leaving() -> bool:
	return _leaving


## Sends a Pursuit Zurd away for good: it drops what it's doing, calms, flies off and despawns.
func start_leaving() -> void:
	if not is_pursuit() or _leaving:
		return
	_drop_target()
	_caught = null
	_set_state(false)
	anger.calm_down()
	_end_cloud_chase()
	_roll_retreat_tilt()
	_leaving = true


## True while a Shadow swoops back into the players' view.
func is_swooping() -> bool:
	return _swooping


## The object the Zurd is going after, or null.
func get_target() -> Node3D:
	return _target


## A swat, or the ship ramming the Zurd ([param swat_velocity]: the hit's direction and speed). The
## last of its [member drive_off_swats] drives it off (a timid Zurd's first); the ones before stun it
## and anger it. A Zurd that's been driven off ignores swats, and a hit within the hit cooldown of the
## last one doesn't count.
func take_swat(swat_velocity: Vector3) -> void:
	if is_driven_off() or _hit_cooldown_left > 0.0:
		return
	_hit_cooldown_left = hit_cooldown
	swats += 1
	_drop_target()
	if swats >= drive_off_swats:
		_drive_off(swat_velocity)
		EventBus.zurd_driven_off.emit(self)
	else:
		anger.on_attacked()
		_stun(swat_velocity)
		EventBus.zurd_stunned.emit(self)
	_update_health_bar()


## A launched object [param obj] flew into the Zurd: food thrown to it (Zurd Core Design Doc §12.7).
## It snatches it out of the air, turns onto it and eats it quickly, then carries on; each part of it
## calms the Zurd a little. No stun, and not a swat. A driven-off Zurd, one chasing a cloud and one
## still eating a thrown object ignore it.
func catch_object(obj: RigidBody3D) -> void:
	if is_driven_off() or is_chasing_cloud() or ObjectTracker.is_trackable(_caught):
		return
	_drop_target()
	_caught = obj
	_target = obj
	# Snatched: it stops flying on past the Zurd.
	obj.linear_velocity = velocity
	if director:
		director.claim(self, obj, true)


## True when it may steal a launch: Hostile, not driven off, stunned, chasing a cloud or latched onto
## the ship, and not already eating something thrown to it.
func can_steal() -> bool:
	return (is_hostile and not is_driven_off() and not is_stunned() and not is_chasing_cloud() and not _latched
			and not ObjectTracker.is_trackable(_caught))


## Steals the freshly launched [param obj] (plan 2026-11-28-tougher-zurds-variants, Blend 1): it
## claims it, flies at it at [member swoop_speed] and eats it like food thrown to it, which calms it a
## little.
func steal_object(obj: RigidBody3D) -> void:
	if not can_steal() or not ObjectTracker.is_trackable(obj):
		return
	_drop_target()
	_caught = obj
	_target = obj
	_stealing = true
	if director:
		director.claim(self, obj, true)


## True while it flies at a launch it's stealing, until it starts eating it.
func is_stealing() -> bool:
	return _stealing and ObjectTracker.is_trackable(_caught)


## True while it flies at the ship to latch on.
func is_attacking_ship() -> bool:
	return _ship_attack


## True while it's latched onto the ship.
func is_latched() -> bool:
	return _latched


## Ship attacks (plan 2026-11-28-final-thieves-duelists): a Hostile Zurd with nothing to eat that can see
## the ship tries every [member ship_attack_roll_interval], with a chance of the Threat factor, while the
## director allows another attacker. Then a coin flip ([member latch_chance]) picks the attack: latching
## on (it strains the ship's launch stamina and bumps it) or charging (one bump, then it bounces back).
func _update_ship_attack(delta: float) -> void:
	if not is_hostile or is_calming:
		_ship_attack = false
		_charging = false
		return
	if _ship_attack or _charging or _bouncing_back:
		return
	_ship_roll_left -= delta
	if _ship_roll_left > 0.0 or _ship_attack_wait > 0.0 or _charge_wait > 0.0:
		return
	_ship_roll_left = ship_attack_roll_interval
	var ship := _get_ship()
	if ship == null or director == null or not director.may_attack_ship() or not can_see(ship.global_position):
		return
	if randf() >= get_threat_factor():
		return
	if randf() < latch_chance:
		_ship_attack = true
	else:
		_charging = true
	_attack_time = 0.0


## Flies at the ship at its hunting speed, carried along with it, and latches on once close.
func _process_ship_attack(delta: float) -> void:
	var ship := _get_ship() as PlayerShip
	if ship == null:
		_ship_attack = false
		_process_home(delta)
		return
	if global_position.distance_to(ship.global_position) <= latch_distance + get_body_radius():
		_latch(ship)
		return
	if _gives_up_on(ship, delta):
		_end_ship_attack()
		_process_home(delta)
		return
	movement_component.process_fly_to(self, ship.global_position, get_hunting_speed(), delta, ship.velocity)


func _latch(ship: PlayerShip) -> void:
	_ship_attack = false
	_latched = true
	_latch_offset = ship.global_transform.affine_inverse() * global_position
	_latch_left = latch_time
	_bump_left = 0.0
	velocity = Vector3.ZERO


## Latched: it rides along at its spot on the ship, fills its launch stamina meter and bumps it, until
## it lets go after [member latch_time], or a swat knocks it off.
func _process_latched(delta: float) -> void:
	var ship := _get_ship() as PlayerShip
	if ship == null or not is_hostile:
		_end_ship_attack()
		return
	global_position = ship.global_transform * _latch_offset
	velocity = ship.velocity
	var to_ship := ship.global_position - global_position
	if to_ship.length_squared() > 0.01 and absf(to_ship.normalized().dot(Vector3.UP)) < 0.99:
		look_at(ship.global_position, Vector3.UP)
	var factor := get_threat_factor()
	if ship.stamina:
		ship.stamina.add_strain(latch_strain * factor * delta)
	_bump_left -= delta
	if _bump_left <= 0.0:
		_bump_left = bump_interval
		var side := ship.global_basis.x * (1.0 if randf() < 0.5 else -1.0)
		ship.flight_controller.knock(side * bump_speed * factor, bump_shake_time, bump_shake_size * factor)
	_latch_left -= delta
	if _latch_left <= 0.0:
		_end_ship_attack()
		velocity = -to_ship.normalized() * let_go_speed if to_ship.length_squared() > 0.01 else Vector3.UP * let_go_speed


## Stops going for the ship, or lets go of it, and waits [member latch_cooldown] before trying again.
func _end_ship_attack() -> void:
	if not _ship_attack and not _latched:
		return
	_ship_attack = false
	_latched = false
	_ship_attack_wait = latch_cooldown


## True while it charges the ship.
func is_charging() -> bool:
	return _charging


## True while it bounces back from the ship after a bump.
func is_bouncing_back() -> bool:
	return _bouncing_back


## Flies at the ship at its hunting speed (rising with the Threat Level, [method get_hunting_speed])
## and bumps it once close, then bounces back [member bounce_back_distance] from it.
func _process_charge(delta: float) -> void:
	var ship := _get_ship() as PlayerShip
	if ship == null:
		_end_charge()
		_process_home(delta)
		return
	var away := global_position - ship.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	away = away.normalized()
	var distance := global_position.distance_to(ship.global_position)
	if _bouncing_back:
		if distance >= bounce_back_distance:
			_bouncing_back = false
			return
		movement_component.process_fly_to(self, ship.global_position + away * (bounce_back_distance + 10.0), get_hunting_speed(), delta, ship.velocity)
		return
	if distance <= charge_reach + get_body_radius():
		var factor := get_threat_factor()
		ship.flight_controller.knock(-away * bump_speed * factor, bump_shake_time, bump_shake_size * factor)
		_charging = false
		_bouncing_back = true
		_charge_wait = charge_cooldown
		return
	if _gives_up_on(ship, delta):
		_end_charge()
		_process_home(delta)
		return
	movement_component.process_fly_to(self, ship.global_position, get_hunting_speed(), delta, ship.velocity)


## True when it should give up going for [param ship]: it has lost sight of the ship, or has been at it
## for [member ship_attack_give_up_time].
func _gives_up_on(ship: Node3D, delta: float) -> bool:
	_attack_time += delta
	return _attack_time >= ship_attack_give_up_time or not can_see(ship.global_position)


## Stops a charge or a bounce back; a stopped charge still waits its cooldown.
func _end_charge() -> void:
	if _charging:
		_charge_wait = charge_cooldown
	_charging = false
	_bouncing_back = false


## Swaps the level it runs at (plan 2026-12-05-progression-mode: a round steps the Zurds up as it
## goes): its temper takes the new level's anger gain in place of the old one, and its swats to drive
## off follow the new bonus. Its anger so far is kept. The rest is read from [member difficulty] as
## it's used.
func set_difficulty(settings: DifficultyLevel) -> void:
	difficulty = settings
	_apply_anger_settings()
	if is_hostile and difficulty and not difficulty.zurds_turn_hostile:
		set_hostile(false)


func _apply_anger_settings() -> void:
	if role:
		anger.configure(role, temperament)
		if difficulty:
			anger.temper *= difficulty.anger_gain
	anger.hostile_threshold = hostile_threshold
	anger.calm_threshold = calm_threshold
	anger.calm_delay = calm_delay
	anger.decay_rate = decay_rate
	_update_drive_off_swats()


## Swats that drive it off: by boldness, plus one per [member growth_per_swat] it has grown since it
## spawned. A timid Zurd still flees at the first.
func _update_drive_off_swats() -> void:
	var factor := get_threat_factor()
	var bonus := difficulty.bold_swats_bonus if difficulty else 0
	var swat_range := Vector2i(roundi(lerpf(bold_swats.x, full_threat_bold_swats.x, factor)), roundi(lerpf(bold_swats.y, full_threat_bold_swats.y, factor)))
	swat_range = Vector2i(maxi(swat_range.x + bonus, 1), maxi(swat_range.y + bonus, 1))
	drive_off_swats = temperament.get_drive_off_swats(timid_below, swat_range)
	if growth_per_swat > 0.0 and not temperament.is_timid(timid_below):
		drive_off_swats += floori(maxf(size - temperament.body, 0.0) / growth_per_swat + 0.0001)


## Turns Hostile when its anger calls for it, and calms (after the hostile cooldown) when it has
## fallen below the calm threshold. Not while it's away or chasing a cloud.
func _update_hostility() -> void:
	if is_driven_off() or is_chasing_cloud():
		return
	if is_pursuit():
		anger.value = 1.0
		set_hostile(true)
		return
	var calm := not is_hostile or is_calming
	var wants := anger.should_be_hostile(not calm)
	if wants and calm:
		set_hostile(true)
	elif not wants and not calm and hostile_time >= hostile_cooldown:
		set_hostile(false)


## Notices the mess in sight it hadn't seen before; what's beyond its tolerance angers it.
func _notice_mess() -> void:
	var mess := sight_component.get_mess_in_sight(global_position, role != null and role.sculptures_count_as_mess)
	_mess_in_view = mess.size()
	var new_items := 0
	for item in mess:
		if not _noticed.has(item):
			_noticed[item] = true
			new_items += 1
	if new_items > 0:
		anger.on_noticed(new_items, _mess_in_view)
	if _noticed.size() > 128:
		_forget_freed(_noticed)


## The target to go after now, claimed so no other Zurd goes after it too. An object thrown to it
## comes first. A calming Zurd keeps its target until it's eaten or gone, then turns Passive.
func _choose_target() -> Node3D:
	if ObjectTracker.is_trackable(_caught):
		return _caught
	_caught = null
	if is_calming:
		if ObjectTracker.is_trackable(_target):
			return _target
		_set_state(false)
	var is_free := func(obj: Node3D) -> bool: return director == null or not director.is_claimed_by_other(obj, self)
	var target: Node3D
	if is_hostile:
		target = _find_hostile_target(is_free)
	else:
		var appealing := func(obj: Node3D) -> bool: return is_free.call(obj) and wants_to_eat(obj)
		target = sight_component.find_loose_target(global_position, appealing)
	if director:
		if target:
			director.claim(self, target)
		else:
			director.release(self)
	return target


## What a Hostile Zurd goes after, by role (Zurd Core Design Doc §12.2).
func _find_hostile_target(is_free: Callable) -> Node3D:
	var tolerated: int = director.tolerated_sculpture_size if director else 15
	var home := role.home if role else ZurdRole.Home.PACK
	match home:
		ZurdRole.Home.SHIP, ZurdRole.Home.PURSUIT:
			var ship := _get_ship()
			var near := ship.global_position if ship else global_position
			return sight_component.find_hostile_target(global_position, tolerated, is_free, near)
		_:
			return sight_component.find_area_target(global_position, pack_center, maxf(hunt_radius, pack_radius), is_free)


## With nothing to eat: a Shadow keeps to its spot by the ship (moving along with the ship, and
## swooping back when it has been out of view), a Grazer wanders around its pack's middle, a Pursuit
## Zurd sweeps across the view.
func _process_home(delta: float) -> void:
	var home := role.home if role else ZurdRole.Home.PACK
	var travel := (role.travel_speed if role else 0.0) * get_speed_factor()
	if home == ZurdRole.Home.SHIP or home == ZurdRole.Home.PURSUIT:
		_update_cruise(delta)
	match home:
		ZurdRole.Home.SHIP:
			var spot := get_ship_spot()
			var carry := _get_ship_flat_velocity()
			if _swooping and global_position.distance_to(spot) > role.home_radius:
				movement_component.process_fly_to(self, spot, swoop_speed * get_speed_factor(), delta, carry)
				return
			if _swooping:
				# At its spot but still out of view: it waits another while before swooping again.
				_swooping = false
				_out_of_view_time = 0.0
			movement_component.process_wander(self, spot, role.home_radius, delta, travel, carry)
		ZurdRole.Home.PURSUIT:
			_process_pursuit(delta, travel)
		_:
			movement_component.process_wander(self, pack_center, pack_radius, delta, travel)


## A Pursuit Zurd with nothing to eat: its spot sweeps from side to side across the players' view. Far
## from the spot it flies there at [param travel] (faster than the ship, so it catches up); near it, it
## moves along with the ship.
func _process_pursuit(delta: float, travel: float) -> void:
	pursuit_phase += pursuit_sweep_speed * delta
	ship_bearing = deg_to_rad(role.view_arc) * sin(pursuit_phase)
	var spot := get_ship_spot()
	if global_position.distance_to(spot) > role.home_radius * 2.0:
		movement_component.process_fly_to(self, spot, travel, delta)
		return
	movement_component.process_wander(self, spot, role.home_radius, delta, travel, _get_ship_flat_velocity())


## The ship's velocity across the map, without its rising or sinking.
func _get_ship_flat_velocity() -> Vector3:
	var ship := _get_ship() as CharacterBody3D
	return Vector3(ship.velocity.x, 0.0, ship.velocity.z) if ship else Vector3.ZERO


## Moves its own height toward the one it picked. It picks a new one near the ship's every so often,
## or early when the ship has moved too far from it, and never one below its ground clearance.
func _update_cruise(delta: float) -> void:
	var ship := _get_ship()
	if ship == null or role == null:
		return
	if not _has_cruise:
		start_cruise(global_position.y)
	var ship_y := ship.global_position.y
	cruise_left -= delta
	if cruise_left <= 0.0 or absf(cruise_goal - ship_y) > role.height_limit:
		cruise_left = randf_range(role.height_interval.x, role.height_interval.y)
		cruise_goal = ship_y + randf_range(-role.height_range, role.height_range)
		_cruise_ground_left = 0.0
	cruise_y = move_toward(cruise_y, cruise_goal, cruise_speed * delta)
	_cruise_ground_left -= delta
	if _cruise_ground_left <= 0.0:
		_cruise_ground_left = CRUISE_GROUND_CHECK
		var lowest := movement_component.get_lowest_height(self, get_ship_spot())
		cruise_y = maxf(cruise_y, lowest)
		cruise_goal = maxf(cruise_goal, lowest)


## Flies away from the ship and despawns once far enough and out of the players' view, or very far
## even in view (flying straight away, it could stay in view for good).
func _process_leaving(delta: float) -> void:
	var ship := _get_ship()
	var away_from := ship.global_position if ship else _retreat_origin
	var distance := global_position.distance_to(away_from)
	if ship == null or distance >= leave_distance * 3.0 or (distance >= leave_distance and not _is_in_view()):
		queue_free()
		return
	movement_component.process_retreat(self, away_from, delta, _retreat_tilt)


## Chases the cloud: flies at the nearest of its objects, lunges the last stretch, and once its mouth
## is [member bite_depth] into the cloud itself (an object's box, as the cloud has grown and turned
## it), snaps and bounces off, tumbling, then comes back for another go, until the chase time is up.
## It can't eat the cloud. It moves along with the cloud, which climbs far faster than a Zurd flies,
## and closes in at [member chase_speed] on top of that, so it keeps up at any size; a bounce eases
## back to the cloud's motion rather than to a stop.
func _process_cloud_chase(delta: float) -> void:
	_chase_left -= delta
	var body: Node3D = _chased_cloud.get_cloud_body() if is_instance_valid(_chased_cloud) else null
	if _chase_left <= 0.0 or body == null:
		_end_cloud_chase()
		return
	var center := body.global_position
	if _cloud_last_position.is_finite() and delta > 0.0:
		_cloud_velocity = (center - _cloud_last_position) / delta
	_cloud_last_position = center
	if _bounce_left > 0.0:
		_bounce_left -= delta
		global_rotate(_tumble_axis, bounce_spin * delta)
		movement_component.process_stunned(self, delta, _cloud_velocity)
		_last_mouth = Vector3.INF
		return
	var aim := center
	var gap := 0.0
	var mouth := mouth_component.get_mouth_position()
	# Where its mouth was last frame, carried along with the cloud: the path it took into the cloud.
	var from := _last_mouth + _cloud_velocity * delta if _last_mouth.is_finite() else Vector3.INF
	_last_mouth = mouth
	var touch := get_cloud_touch(mouth, from)
	if touch.is_empty():
		# No objects to go by: the old sphere around the cloud's middle.
		var reach := _cloud_radius * body.global_basis.get_scale().x + get_body_radius()
		gap = global_position.distance_to(center) - reach
		if gap <= 0.0:
			_bounce_off(center)
			return
	else:
		aim = touch["aim"]
		gap = touch["gap"]
		if touch["bitten"]:
			_last_bite = touch["bite"]
			_bounce_off(aim)
			return
		# Its mouth, not its middle, goes for the object.
		aim -= mouth - global_position
	var speed := chase_speed * get_speed_factor()
	if gap <= snap_lunge_distance:
		speed *= snap_lunge_boost
	movement_component.process_fly_to(self, aim, speed, delta, _cloud_velocity)


## Where its mouth last bit into the cloud (world, as it was then).
func get_last_bite_point() -> Vector3:
	return _last_bite


## Where [param point] (its mouth) is against the cloud it chases, from its objects' boxes as the
## cloud has grown and turned them. [param from] is where the mouth was a frame before (INF for
## none): a fast Zurd's mouth can cross a small object between two frames, so the path counts too.
## Returns an empty dictionary without objects to go by, else [code]bitten[/code] (the mouth got
## [member bite_depth] into an object, or past the middle of a thin one), [code]bite[/code] (where),
## [code]gap[/code] (metres to the nearest object's surface; 0 inside) and [code]aim[/code] (the
## middle of that object, which the Zurd goes for).
func get_cloud_touch(point: Vector3, from: Vector3 = Vector3.INF) -> Dictionary:
	var best_gap := INF
	var aim := Vector3.ZERO
	var bitten := false
	var bite := Vector3.ZERO
	for mesh_instance in _cloud_meshes:
		if not is_instance_valid(mesh_instance) or mesh_instance.mesh == null:
			continue
		var to_world: Transform3D = mesh_instance.global_transform
		var box: AABB = mesh_instance.get_aabb()
		var local: Vector3 = to_world.affine_inverse() * point
		var closest: Vector3 = local.clamp(box.position, box.end)
		var gap := point.distance_to(to_world * closest)
		if gap < best_gap:
			best_gap = gap
			aim = to_world * box.get_center()
		if bitten:
			continue
		var mesh_scale: Vector3 = to_world.basis.get_scale()
		var inset := Vector3(
				minf(bite_depth / maxf(mesh_scale.x, 0.001), box.size.x * 0.4),
				minf(bite_depth / maxf(mesh_scale.y, 0.001), box.size.y * 0.4),
				minf(bite_depth / maxf(mesh_scale.z, 0.001), box.size.z * 0.4))
		var inner := AABB(box.position + inset, box.size - inset * 2.0)
		if inner.has_point(local):
			bitten = true
			bite = point
		elif from.is_finite():
			var hit: Variant = inner.intersects_segment(to_world.affine_inverse() * from, local)
			if hit != null:
				var hit_point: Vector3 = hit
				bitten = true
				bite = to_world * hit_point
	if best_gap == INF:
		return {}
	return {bitten = bitten, bite = bite, gap = best_gap, aim = aim}


## How fast the cloud it's chasing moves (zero when it isn't chasing one).
func get_chased_cloud_velocity() -> Vector3:
	return _cloud_velocity if is_chasing_cloud() else Vector3.ZERO


## Snap, boing: it snaps at the cloud and is knocked away from [param center] (the object it bit) and
## up a little, tumbling around a random axis.
func _bounce_off(center: Vector3) -> void:
	var away := global_position - center
	if away.length_squared() < 0.0001:
		away = Vector3.UP
	velocity = _cloud_velocity + (away.normalized() + Vector3.UP * 0.5).normalized() * bounce_speed
	_tumble_axis = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	if _tumble_axis.length_squared() < 0.0001:
		_tumble_axis = Vector3.RIGHT
	_tumble_axis = _tumble_axis.normalized()
	_bounce_left = bounce_time
	_snap_left = snap_time
	cloud_bounces += 1


func _end_cloud_chase() -> void:
	if is_instance_valid(_chased_cloud):
		_chase_ended[_chased_cloud] = _time
		if _chase_ended.size() > 16:
			_forget_freed(_chase_ended)
	_chase_left = 0.0
	_bounce_left = 0.0
	_chased_cloud = null
	_cloud_meshes.clear()
	_last_mouth = Vector3.INF
	_cloud_velocity = Vector3.ZERO
	_cloud_last_position = Vector3.INF
	_look_timer = 0.0


## The snap's squash and stretch, on top of its size: flat and wide first, then long along its
## length, then back. It plays out even when the chase ends part-way.
func _update_snap(delta: float) -> void:
	if _snap_left <= 0.0 or body_mesh == null:
		return
	_snap_left -= delta
	var rest := _base_mesh_scale * size
	if _snap_left <= 0.0:
		_snap_left = 0.0
		body_mesh.scale = rest
		return
	var t := 1.0 - _snap_left / maxf(snap_time, 0.01)
	var wave := sin(TAU * t) * snap_squash
	var shape := Vector3.ONE
	if wave >= 0.0:
		shape = Vector3(1.0 + wave * 0.5, 1.0 - wave, 1.0 + wave * 0.5)
	else:
		shape = Vector3(1.0 + wave * 0.4, 1.0 + wave * 0.4, 1.0 - wave)
	body_mesh.scale = rest * shape


## A Shadow counts how long it has been out of the camera's view; past [member view_lost_time] it
## swoops back to its spot (Zurd Core Design Doc §12.7), until it's in view again.
func _update_view(delta: float) -> void:
	if role == null or role.home != ZurdRole.Home.SHIP:
		return
	if _is_in_view():
		_out_of_view_time = 0.0
		_swooping = false
		return
	_out_of_view_time += delta
	if _out_of_view_time >= view_lost_time:
		_swooping = true


## True when the players can see it: inside the current camera's view. Without a camera it counts as
## seen. (With the three-wall rig, any wall's camera will count.)
func _is_in_view() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera == null or camera.is_position_in_frustum(global_position)


func _stun(push: Vector3) -> void:
	_stun_left = get_stun_time()
	_knock_back(push)


## Throws it along [param push], tumbling.
func _knock_back(push: Vector3) -> void:
	if push.is_zero_approx():
		return
	var direction := push.normalized()
	velocity = direction * knockback_speed
	var axis := direction.cross(Vector3.UP)
	_tumble_axis = axis.normalized() if axis.length_squared() > 0.0001 else Vector3.RIGHT
	_tumble_rate = swat_tumble_speed


func _tumble(delta: float) -> void:
	global_rotate(_tumble_axis, _tumble_rate * delta)
	_tumble_rate *= exp(-swat_tumble_slowdown * delta)


func _drop_target() -> void:
	_end_ship_attack()
	_end_charge()
	_target = null
	_look_timer = 0.0
	if director:
		director.release(self)
	mouth_component.cancel_eating()
	mouth_component.set_target(null)


func _set_state(hostile: bool) -> void:
	is_calming = false
	if hostile == is_hostile:
		return
	if not hostile:
		_end_ship_attack()
		_end_charge()
	is_hostile = hostile
	hostile_time = 0.0
	_look_timer = 0.0
	_update_look()
	EventBus.zurd_state_changed.emit(self, hostile)


## A timid Zurd is calmed by being driven off at once; every driven-off Zurd comes back calm.
func _drive_off(push: Vector3 = Vector3.ZERO) -> void:
	_set_state(false)
	anger.calm_down()
	_retreat_origin = global_position
	_stun_left = 0.0
	_caught = null
	_end_cloud_chase()
	_throw_left = drive_off_throw_time
	_roll_retreat_tilt()
	_knock_back(push)
	if is_pursuit():
		# A reinforcement doesn't come back: a later wave may replace it.
		_leaving = true
		return
	_retreating = true


func _process_retreat(delta: float) -> void:
	var ship := _get_ship()
	var away_from := ship.global_position if ship else _retreat_origin
	var offset := global_position - away_from
	if Vector2(offset.x, offset.z).length() >= retreat_distance:
		_retreating = false
		_away_left = get_away_time()
		_away_spot = global_position
		return
	movement_component.process_retreat(self, away_from, delta, _retreat_tilt)


## Decides whether it climbs or dives as it flees, and how steeply.
func _roll_retreat_tilt() -> void:
	_retreat_tilt = randf_range(retreat_climb.x, retreat_climb.y) * (1.0 if randf() < 0.5 else -1.0)


func _forget_freed(memory: Dictionary) -> void:
	for obj in memory.keys():
		if not is_instance_valid(obj):
			memory.erase(obj)


## Back from being driven off. With a chance of the Threat factor it holds a grudge (plan
## 2026-11-28-tougher-zurds-variants, Blend 3): it comes back Hostile, and a Grazer turns one packmate
## Hostile with it.
func _come_back() -> void:
	swats = 0
	_update_health_bar()
	if randf() < get_threat_factor():
		provoke()
		if director and pack_index >= 0:
			director.rally_packmate(self)


## Turns it Hostile now, its anger raised to the hostile threshold. A driven-off Zurd ignores it.
func provoke() -> void:
	anger.value = maxf(anger.value, anger.hostile_threshold)
	set_hostile(true)


func _get_ship() -> Node3D:
	return get_tree().get_first_node_in_group(PlayerShip.GROUP) as Node3D


func _report_anger() -> void:
	if absf(anger.value - _reported_anger) >= 0.01 or (anger.value == 0.0 and _reported_anger != 0.0):
		_reported_anger = anger.value
		EventBus.zurd_anger_changed.emit(self, anger.value)


## Every bite it takes grows it; a bite of an object thrown to it also calms it a little.
func _on_object_eaten(actor: Node3D, obj: Node3D, _mass: SculptureMass) -> void:
	if actor != self:
		return
	if obj == _caught:
		anger.on_fed()
	set_size(size + growth_per_bite)


# ==============================================================================
# SIZE
# ==============================================================================

## Notes its parts at size 1, and gives it its own copies of their shapes: the scene shares them
## between all Zurds, and each grows on its own.
func _capture_parts() -> void:
	_body_shape = _first_shape(self)
	for shape_node: CollisionShape3D in [_body_shape, _first_shape(mouth_component), _first_shape(hit_area)]:
		if shape_node == null or not shape_node.shape is SphereShape3D:
			continue
		shape_node.shape = shape_node.shape.duplicate()
		_base_radii[shape_node] = (shape_node.shape as SphereShape3D).radius
		_base_positions[shape_node] = shape_node.position
	if health_label:
		_base_positions[health_label] = health_label.position
	if body_mesh:
		_base_mesh_scale = body_mesh.scale


## Scales its parts from size [param old] to [member size], and its speeds and the distances it keeps
## with them.
func _apply_size(old: float) -> void:
	var ratio := size / old
	var speed_ratio := pow(ratio, -size_slowdown)
	for shape_node in _base_radii:
		(shape_node.shape as SphereShape3D).radius = _base_radii[shape_node] * size
	for node in _base_positions:
		node.position = _base_positions[node] * size
	if body_mesh:
		body_mesh.scale = _base_mesh_scale * size
	if movement_component:
		movement_component.wander_speed *= speed_ratio
		movement_component.hunting_speed *= speed_ratio
		movement_component.feeding_speed *= speed_ratio
		movement_component.retreat_speed *= speed_ratio
		movement_component.ground_clearance *= ratio
		movement_component.avoidance_distance *= ratio
		movement_component.bob_height *= ratio
	_update_drive_off_swats()
	_update_health_bar()


static func _first_shape(parent: Node) -> CollisionShape3D:
	if parent == null:
		return null
	for child in parent.get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
	return null


# ==============================================================================
# LOOK (placeholders)
# ==============================================================================

## Recolours the overlay by what it's doing (plan 2026-11-25-zurd-colour-only). No overlay while calm.
func _update_look() -> void:
	if body_mesh == null or _look_material == null:
		return
	var color := get_look_color()
	if color.a <= 0.005:
		body_mesh.material_overlay = null
		return
	_look_material.albedo_color = color
	body_mesh.material_overlay = _look_material


## The colour its behaviour shows, the first that applies: stunned (flashing), driven off or
## leaving, Hostile, calming down, eating (unless anger is past [member anger_over_eating]), anger
## building, calm (transparent).
func get_look_color() -> Color:
	if _stun_left > 0.0 or _throw_left > 0.0:
		var flash := 0.5 + 0.5 * cos(TAU * stun_flash_rate * _time)
		return Color(stunned_color, stunned_color.a * flash)
	if is_driven_off():
		return driven_off_color
	var heat := clampf(anger.value / maxf(anger.hostile_threshold, 0.01), 0.0, 1.0)
	if _latched:
		var pulse := 0.5 + 0.5 * cos(TAU * latch_pulse_rate * _time)
		return Color(hostile_color, clampf(hostile_color.a * lerpf(0.4, 1.5, pulse), 0.0, 1.0))
	if is_hostile:
		if is_calming:
			return warmed_color.lerp(hostile_color, 0.5)
		return hostile_color
	if _target != null and heat <= anger_over_eating:
		return eating_color
	if heat <= 0.0:
		return Color(warming_color, 0.0)
	return warming_color.lerp(warmed_color, heat)


func _make_tint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _update_health_bar() -> void:
	if health_label:
		health_label.text = "■".repeat(swats) + "□".repeat(maxi(drive_off_swats - swats, 0))


## Only a fast object counts as thrown to it: food the Zurd flies into is slow.
func _on_hit_area_body_entered(body: Node3D) -> void:
	var obj := body as RigidBody3D
	if obj == null or obj is SculptureMass or not ObjectTracker.is_trackable(obj):
		return
	if obj.linear_velocity.length() >= object_hit_speed:
		catch_object(obj)
