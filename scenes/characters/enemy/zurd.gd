class_name Zurd
extends CharacterBody3D

## A Zurd (Zurd Core Design Doc §5, §6, §12). Its role ([ZurdRole]) gives it a home and what angers
## it most; its temperament ([ZurdTemperament]) makes it an individual. It has its own anger
## ([ZurdAnger]), raised by what it perceives itself, and turns Hostile from it.
## Passive, it grazes every loose object it sees that has been loose a while, going after them at an
## easy pace and eating them slowly. Otherwise it keeps to its
## home: a Shadow to its spot around the ship in the players' view (swooping back when it has been
## out of view), a Grazer to its pack, a Sentinel circling the landmark or sculpture it watches.
## Hostile, it hunts by role: a Shadow the loose objects nearest the ship, a Grazer around its pack
## (sculptures included), a Sentinel its sculpture. One calming down finishes the target it has
## first. It keeps out of the space around the ship, except to fetch food there.
## A timid Zurd flees and calms after one swat; a bolder one is stunned by the first swats and gets
## angrier with each, until the last drives it away from the ship for a while. A launched object
## flying into it is food: it snatches it, eats it quickly and calms a little (§12.7).
## It grows with every part it eats, up to a cap, and stays big: bigger is slower and takes more
## swats (§12.4). A new cloud it sees sets it chasing the cloud, bouncing off it, until it gives up
## (§12.5).

const GROUP := &"zurds"
## Testing anger bar: seconds between redraws, how many redraws back its rising or falling arrow
## compares with, and its length.
const ANGER_BAR_INTERVAL := 0.25
const ANGER_BAR_TREND_STEPS := 3
const ANGER_BAR_CELLS := 8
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
## A Hostile Zurd with nothing to eat that can see the ship may go for it (plan
## 2026-11-28-tougher-zurds-variants, Blend 1): every this many seconds it tries, with a chance of the
## Threat factor.
@export var ship_attack_roll_interval: float = 2.0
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

@export_group("Flanking")
## A Hostile Zurd heading for a sculpture on screen may flank it (plan
## 2026-11-28-tougher-zurds-variants, Blend 2), with a chance of the Threat factor per approach: it
## flies to a point just outside the camera's view beside the sculpture, then dives straight in once
## it's within this distance of its target (or reaches the point).
@export var flank_dive_distance: float = 40.0
## Farthest the flank point may be from the sculpture; with no point out of view that close, it
## flies straight in.
@export var flank_reach: float = 300.0
## How far outside the view's edge the flank point is.
@export var flank_margin: float = 15.0
## Seconds between updates of the flank point as the view moves.
@export var flank_refresh: float = 1.0

@export_group("Ship Charge")
## A Hostile Zurd with nothing to eat that can see the ship may charge it (plan
## 2026-11-28-tougher-zurds-variants, Blend 3): every this many seconds it tries, with a chance of the
## Threat factor, while the director allows another charger. The bump is the Ship Attack group's.
@export var charge_roll_interval: float = 2.0
## It bumps the ship once it's this close (plus its own body radius).
@export var charge_reach: float = 15.0
## After a bump it bounces back this far from the ship, then may charge again after the cooldown.
@export var bounce_back_distance: float = 60.0
@export var charge_cooldown: float = 8.0

@export_group("Dodging")
## A Zurd that isn't timid may dodge a swat volley heading at it (plan
## 2026-11-28-tougher-zurds-variants, Blend 3), with a chance per volley of its boldness times the
## Threat factor: once a projectile is this close and on course to hit it...
@export var dodge_trigger: float = 60.0
## ...it darts this far plus its own body radius across the volley's path, taking this long.
## (Built as 60 m / 0.2 s, not the planned 25 m / 0.3 s: a volley reaches a Zurd 50 m away in about a
## quarter of a second and is some 12 m wide, so the slower, later dart was always hit.)
@export var dodge_distance: float = 12.0
@export var dodge_time: float = 0.2
## Seconds after a dodge before it can dodge again, so a quick second volley can catch it.
@export var dodge_cooldown: float = 2.0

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
## Seconds it chases a new cloud before it gives up and goes home.
@export var chase_time: float = 15.0
## Speed it chases the cloud at.
@export var chase_speed: float = 50.0
## Seconds a bounce off the cloud lasts.
@export var bounce_time: float = 0.8
## Speed it bounces off at, easing to a stop over the bounce.
@export var bounce_speed: float = 25.0
## How fast it spins while it bounces off (radians per second).
@export var bounce_spin: float = 12.0

@export_group("Cloud Blast")
## After the blast's knock (a swat's throw and tumble, [member stun_time] long), the speed it drifts
## away from the ship at, dazed (plan 2026-11-24-gentle-cloud-blast).
@export var blast_drift_speed: float = 12.0
## How fast it spins while it drifts (radians per second), around a slowly wandering axis.
@export var blast_drift_spin: float = 2.0
## Seconds (min, max; rolled per Zurd) after the blast that it drifts, in view or not, like space
## trash, before it starts to shrink away (plan 2026-11-25-knockback-flash-and-space-trash).
@export var blast_drift_time: Vector2 = Vector2(8.0, 12.0)
## Seconds it takes to shrink away, then it despawns.
@export var blast_shrink_time: float = 1.5

@export_group("Pursuit")
## How fast a Pursuit Zurd with nothing to eat sweeps across the players' view (radians of its sweep
## per second).
@export var pursuit_sweep_speed: float = 0.35

@export_group("Fleeing")
## How steeply a driven-off Zurd climbs or dives as it flees (min, max; 1 is 45 degrees).
@export var retreat_climb: Vector2 = Vector2(0.25, 0.6)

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
## Stunned or dazed: flashes of this colour, this many a second.
@export var stunned_color: Color = Color(1.0, 1.0, 1.0, 0.65)
@export var stun_flash_rate: float = 5.0
## Driven off, leaving, or drifting away after a cloud blast.
@export var driven_off_color: Color = Color(0.5, 0.5, 0.55, 0.55)

## Set by the [ZurdDirector] that directs this Zurd.
var director: ZurdDirector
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
## A Sentinel's home: the landmark it watches, or the sculpture it took on (that comes first). With
## neither, it watches [member home_point].
var home_landmark: Node3D
var home_sculpture: SculptureMass
var home_point: Vector3
## A Sentinel spawned beyond the director's starting count: it becomes a Grazer when its sculpture
## goes.
var is_extra: bool = false
## A Pursuit Zurd: where it is in its sweep across the view, and how far from the ship it must be,
## out of view, before it despawns when leaving. Three times that, it despawns even in view.
var pursuit_phase: float = 0.0
var leave_distance: float = 400.0

var _target: Node3D = null
## True while a Pursuit Zurd flies away to despawn.
var _leaving: bool = false
## True once a cloud's blast has knocked it: dazed, it drifts off and despawns (plan
## 2026-11-24-gentle-cloud-blast).
var _expelled: bool = false
## Seconds since the blast, the knock left, its drift time (rolled at the blast), and the shrink so far
## (negative until it starts).
var _expel_time: float = 0.0
var _expel_knock_left: float = 0.0
var _expel_drift_time: float = 10.0
var _expel_shrink: float = -1.0
var _expel_visual_scale: Vector3 = Vector3.ONE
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
## The Threat factor it last followed (see [method _follow_threat]).
var _threat_seen: float = 0.0
## The sculpture its pack is raiding, or null.
var _raid_mass: SculptureMass = null
## Flanking: whether it's on its way to the flank point, the point, the target it decided for, and
## seconds to the point's next update.
var _flanking: bool = false
var _flank_point: Vector3 = Vector3.ZERO
var _flank_target: Node3D = null
var _flank_refresh_left: float = 0.0
## Ship charge: charging, bouncing back after a bump, seconds to its next try and before it may try
## again.
var _charging: bool = false
var _bouncing_back: bool = false
var _charge_roll_left: float = 0.0
var _charge_wait: float = 0.0
## Dodging: its dart's velocity and seconds left, seconds before it can dodge again, and the last
## volley it decided on (it decides once per volley).
var _dodge_velocity: Vector3 = Vector3.ZERO
var _dodge_left: float = 0.0
var _dodge_wait: float = 0.0
var _dodge_volley: int = -1
## Its own overlay, recoloured as its behaviour changes.
var _look_material: StandardMaterial3D
## Seconds until a hit counts again.
var _hit_cooldown_left: float = 0.0
var _reported_anger: float = 0.0
## Seconds a Shadow has been out of the camera's view, and whether it's swooping back.
var _out_of_view_time: float = 0.0
var _swooping: bool = false
## The cloud it's chasing, the cloud's radius in its body's space, the chase time left and the time
## left of a bounce off it.
var _chased_cloud: SculptureMass
var _cloud_radius: float = 1.0
var _chase_left: float = 0.0
var _bounce_left: float = 0.0
## Its parts at size 1: shape radii (the shapes are its own copies) and node positions.
var _base_radii: Dictionary[CollisionShape3D, float] = {}
var _base_positions: Dictionary[Node3D, Vector3] = {}
var _base_mesh_scale: Vector3 = Vector3.ONE
var _body_shape: CollisionShape3D
## Testing: the anger bar over it, its redraw timer and its anger at the last redraws.
var _anger_bar: Label3D
var _anger_bar_timer: float = 0.0
var _anger_history: Array[float] = []


func _ready() -> void:
	add_to_group(GROUP)
	_look_material = _make_tint(Color(1.0, 1.0, 1.0, 0.0))
	_capture_parts()
	_make_anger_bar()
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
		movement_component.watch_pause *= temperament.curiosity
		if new_role.home == ZurdRole.Home.PURSUIT:
			movement_component.hunting_speed = new_role.travel_speed * temperament.pace
	set_role(new_role)


## Switches the Zurd to [param new_role], keeping its temperament and its anger (an extra Sentinel
## becoming a Grazer).
func set_role(new_role: ZurdRole) -> void:
	role = new_role
	if sight_component:
		_apply_threat_sight()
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


## What a Sentinel watches now: its sculpture's middle, else its landmark, else its home point.
func get_watch_center() -> Vector3:
	if is_instance_valid(home_sculpture) and not home_sculpture.pieces.is_empty():
		return home_sculpture.get_global_center_of_mass()
	if is_instance_valid(home_landmark):
		return home_landmark.global_position
	return home_point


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


## The Threat factor for an option of [param blend] (plan 2026-11-28-blend-menu-buttons): 0 unless that
## blend is on, so an option of another blend behaves as it did before the blends.
func get_blend_factor(blend: ZurdBlends.Blend) -> float:
	return get_threat_factor() if Blends.is_on(blend) else 0.0


## Harder to drive off is in both Raiders and Duelists.
func _get_drive_off_factor() -> float:
	return get_threat_factor() if Blends.is_on(ZurdBlends.Blend.RAIDERS) or Blends.is_on(ZurdBlends.Blend.DUELISTS) else 0.0


## How fast it hunts while Hostile: its own hunting speed, rising with the Threat Level to its role's
## [member ZurdRole.full_threat_hunt_boost] times that at Threat 5.
func get_hunting_speed() -> float:
	var boost := role.full_threat_hunt_boost if role else 1.0
	return movement_component.hunting_speed * lerpf(1.0, boost, get_blend_factor(ZurdBlends.Blend.THIEVES))


## How fast its Hostile bites go, as a multiple of the mouth's own [member ZurdMouthComponent.eat_duration]:
## 1 at Threat 0, rising with the Threat Level until a bite takes [member full_threat_bite_time] at
## Threat 5. Passive bites and caught food are unchanged.
func get_hostile_eat_speed() -> float:
	var own := mouth_component.eat_duration
	var bite := lerpf(own, minf(full_threat_bite_time, own), get_blend_factor(ZurdBlends.Blend.THIEVES))
	return own / maxf(bite, 0.01)


## When the Threat Level changes, the swats that drive it off, its sight and a Grazer's hunt radius
## follow it.
func _follow_threat() -> void:
	var factor := get_threat_factor()
	if factor == _threat_seen:
		return
	_threat_seen = factor
	_update_drive_off_swats()
	_update_health_bar()
	_apply_threat_sight()
	if director and pack_index >= 0:
		hunt_radius = lerpf(director.pack_hunt_radius, director.full_threat_pack_hunt_radius, get_blend_factor(ZurdBlends.Blend.RAIDERS))


## Its sight radius: its role's, widening to the role's full_threat_sight_radius at Threat 5.
func _apply_threat_sight() -> void:
	if not sight_component or not role:
		return
	var widest := role.full_threat_sight_radius if role.full_threat_sight_radius > 0.0 else role.sight_radius
	sight_component.sight_radius = lerpf(role.sight_radius, widest, get_blend_factor(ZurdBlends.Blend.RAIDERS))


## How long a swat stuns it: [member stun_time] at Threat 0, falling to
## [member full_threat_stun_time] at Threat 5.
func get_stun_time() -> float:
	return lerpf(stun_time, full_threat_stun_time, _get_drive_off_factor())


## How long it stays away once driven off: [member away_time] at Threat 0, falling to
## [member full_threat_away_time] at Threat 5.
func get_away_time() -> float:
	return lerpf(away_time, full_threat_away_time, _get_drive_off_factor())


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
	_dodge_wait = maxf(_dodge_wait - delta, 0.0)
	_follow_threat()
	anger.update(delta)
	_update_hostility()
	_report_anger()
	_update_anger_bar(delta)
	_update_view(delta)
	_update_look()

	if _expelled:
		_process_expelled(delta)
		return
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
	if _dodge_left > 0.0 or _check_dodge():
		_dodge_left -= delta
		velocity = _dodge_velocity
		move_and_slide()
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
		_update_charge(delta)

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
	elif _target and _update_flank(delta, caught):
		movement_component.process_fly_to(self, _flank_point, movement_component.hunting_speed, delta)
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


## True from the drive-off swat until the Zurd has stayed away for its away time, and for a Zurd a
## cloud's blast has thrown.
func is_driven_off() -> bool:
	return _expelled or _leaving or _retreating or _away_left > 0.0


## True once a cloud's blast has thrown it.
func is_expelled() -> bool:
	return _expelled


## A cloud's blast (plan 2026-11-24-gentle-cloud-blast): it drops everything, calms, and is knocked
## away from [param from] like a swat, tumbling. Then it drifts off, dazed and spinning, like space
## trash, and after [member blast_drift_time] shrinks away and despawns, in view or not.
func expel(from: Vector3) -> void:
	if _expelled:
		return
	_drop_target()
	_caught = null
	_set_state(false)
	anger.calm_down()
	_end_cloud_chase()
	_leaving = false
	_retreating = false
	_away_left = 0.0
	_stun_left = 0.0
	_throw_left = 0.0
	_swooping = false
	_expelled = true
	_expel_time = 0.0
	_expel_knock_left = stun_time
	_expel_drift_time = randf_range(blast_drift_time.x, blast_drift_time.y)
	_expel_shrink = -1.0
	_retreat_origin = from
	var away := global_position - from
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_knock_back(away.normalized() + Vector3.UP * 0.2)
	if hit_area:
		hit_area.set_deferred(&"monitoring", false)


## A cloud's blast on a calm Grazer (plan 2026-11-24-never-alone-grazers): it drops what it's doing
## and is knocked away from [param from] and stunned like a swat, tumbling, then goes back to grazing.
## It doesn't anger it, and it stays.
func knock_away(from: Vector3) -> void:
	if _expelled:
		return
	_drop_target()
	_caught = null
	_end_cloud_chase()
	anger.calm_down()
	var away := global_position - from
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_stun(away.normalized() + Vector3.UP * 0.2)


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


## True while it chases a new cloud.
func is_chasing_cloud() -> bool:
	return _chase_left > 0.0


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


## True when it may steal a launch: Hostile, not driven off or chasing a cloud, and not already
## eating something thrown to it.
func can_steal() -> bool:
	return is_hostile and not is_driven_off() and not is_chasing_cloud() and not _latched and not ObjectTracker.is_trackable(_caught)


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


## Ship attack (plan 2026-11-28-tougher-zurds-variants, Blend 1): a Hostile Zurd with nothing to eat
## that can see the ship tries every [member ship_attack_roll_interval], with a chance of the Threat
## factor, while the director allows another latched Zurd.
func _update_ship_attack(delta: float) -> void:
	if not is_hostile or is_calming:
		_ship_attack = false
		return
	if _ship_attack:
		return
	_ship_roll_left -= delta
	if _ship_roll_left > 0.0 or _ship_attack_wait > 0.0:
		return
	_ship_roll_left = ship_attack_roll_interval
	var ship := _get_ship()
	if ship == null or director == null or not director.may_attack_ship() or not can_see(ship.global_position):
		return
	_ship_attack = randf() < get_blend_factor(ZurdBlends.Blend.THIEVES)


## Flies at the ship at its hunting speed, carried along with it, and latches on once close.
func _process_ship_attack(delta: float) -> void:
	var ship := _get_ship() as PlayerShip
	if ship == null:
		_ship_attack = false
		_process_home(delta)
		return
	if global_position.distance_to(ship.global_position) <= latch_distance + get_body_radius():
		if director and not director.may_attack_ship():
			_end_ship_attack()
			_process_home(delta)
			return
		_latch(ship)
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


## Joins its pack's raid on [param mass] (plan 2026-11-28-tougher-zurds-variants, Blend 2): it turns
## Hostile and goes for a piece of the sculpture, ignoring loose objects until the raid ends. A
## driven-off Zurd or one chasing a cloud stays out of it.
func join_raid(mass: SculptureMass) -> void:
	if is_driven_off() or is_chasing_cloud():
		return
	_raid_mass = mass
	anger.value = maxf(anger.value, anger.hostile_threshold)
	set_hostile(true)
	_look_timer = 0.0


func leave_raid() -> void:
	_raid_mass = null
	_look_timer = 0.0


## True while it's in its pack's raid.
func is_raiding() -> bool:
	return is_instance_valid(_raid_mass)


## The sculpture it's raiding, or null.
func get_raid() -> SculptureMass:
	return _raid_mass if is_raiding() else null


## True while it flies to a flank point before diving at its target.
func is_flanking() -> bool:
	return _flanking


## Where it's flanking to (meaningful while [method is_flanking]).
func get_flank_point() -> Vector3:
	return _flank_point


## Decides, once per new target, whether to flank it, and keeps the flank going until it's time to
## dive. Returns true while it should fly to the flank point.
func _update_flank(delta: float, caught: bool) -> bool:
	if _target != _flank_target:
		_flank_target = _target
		_flanking = false
		var camera := get_viewport().get_camera_3d()
		if is_hostile and not caught and _target is MassPiece and camera and camera.is_position_in_frustum(_target.global_position) \
				and global_position.distance_to(_target.global_position) > flank_dive_distance and randf() < get_blend_factor(ZurdBlends.Blend.RAIDERS):
			_flank_point = _find_flank_point(camera, _target.global_position)
			_flanking = _flank_point.is_finite()
			_flank_refresh_left = flank_refresh
	if not _flanking:
		return false
	var camera := get_viewport().get_camera_3d()
	var to_target := global_position.distance_to(_target.global_position)
	if not is_hostile or camera == null or not camera.is_position_in_frustum(_target.global_position) \
			or to_target <= flank_dive_distance or global_position.distance_to(_flank_point) <= flank_margin:
		_flanking = false
		return false
	_flank_refresh_left -= delta
	if _flank_refresh_left <= 0.0:
		_flank_refresh_left = flank_refresh
		var point := _find_flank_point(camera, _target.global_position)
		if point.is_finite():
			_flank_point = point
	return true


## A point beside [param at], on the side of the view it's nearer, just outside [param camera]'s view;
## or INF when there's none within [member flank_reach].
func _find_flank_point(camera: Camera3D, at: Vector3) -> Vector3:
	var right := camera.global_basis.x
	right.y = 0.0
	if right.length_squared() < 0.0001:
		return Vector3.INF
	right = right.normalized()
	var side := 1.0 if (at - camera.global_position).dot(right) >= 0.0 else -1.0
	var step := 10.0
	var distance := step
	while distance <= flank_reach:
		var point := at + right * side * distance + Vector3.UP * 10.0
		if not _is_near_view(camera, point, flank_margin):
			return point
		distance += step
	return Vector3.INF


## True when [param at] is inside [param camera]'s view or within [param margin] of it.
static func _is_near_view(camera: Camera3D, at: Vector3, margin: float) -> bool:
	for plane in camera.get_frustum():
		if plane.distance_to(at) > margin:
			return false
	return true


## True while it darts aside from a swat volley.
func is_dodging() -> bool:
	return _dodge_left > 0.0


## Looks for a swat projectile about to hit it, from a volley it hasn't decided on yet, and decides
## once for that volley whether to dodge it: a chance of its boldness times the Threat factor; never
## for a timid Zurd. Returns true when it starts a dodge.
func _check_dodge() -> bool:
	if _dodge_wait > 0.0 or temperament.is_timid(timid_below):
		return false
	var reach := get_body_radius() + 2.0
	for node in get_tree().get_nodes_in_group(SwatProjectile.GROUP):
		var projectile := node as SwatProjectile
		if projectile == null or projectile.volley == _dodge_volley:
			continue
		var course := projectile.get_velocity()
		var offset := global_position - projectile.global_position
		if course.length_squared() < 0.01 or offset.length() > dodge_trigger or course.dot(offset) <= 0.0:
			continue
		var along := course.normalized()
		var miss := offset - along * offset.dot(along)
		if miss.length() > reach:
			continue
		_dodge_volley = projectile.volley
		if randf() >= temperament.boldness * get_blend_factor(ZurdBlends.Blend.DUELISTS):
			return false
		# Away from the volley's middle, across its path.
		var middle := Vector3.ZERO
		var count := 0
		for other in get_tree().get_nodes_in_group(SwatProjectile.GROUP):
			if other is SwatProjectile and (other as SwatProjectile).volley == projectile.volley:
				middle += (other as SwatProjectile).global_position
				count += 1
		var from_middle := global_position - middle / maxf(count, 1)
		var side := from_middle - along * from_middle.dot(along)
		if side.length_squared() < 0.01:
			side = along.cross(Vector3.UP)
			if side.length_squared() < 0.01:
				side = Vector3.RIGHT
			side *= 1.0 if randf() < 0.5 else -1.0
		_dodge_velocity = side.normalized() * (dodge_distance + get_body_radius()) / maxf(dodge_time, 0.01)
		_dodge_left = dodge_time
		_dodge_wait = dodge_cooldown
		return true
	return false


## True while it charges the ship.
func is_charging() -> bool:
	return _charging


## True while it bounces back from the ship after a bump.
func is_bouncing_back() -> bool:
	return _bouncing_back


## Ship charge (plan 2026-11-28-tougher-zurds-variants, Blend 3): a Hostile Zurd with nothing to eat
## that can see the ship tries every [member charge_roll_interval], with a chance of the Threat factor,
## while the director allows another charger.
func _update_charge(delta: float) -> void:
	if not is_hostile or is_calming:
		_charging = false
		return
	if _charging or _bouncing_back:
		return
	_charge_roll_left -= delta
	if _charge_roll_left > 0.0 or _charge_wait > 0.0:
		return
	_charge_roll_left = charge_roll_interval
	var ship := _get_ship()
	if ship == null or director == null or not director.may_charge_ship() or not can_see(ship.global_position):
		return
	_charging = randf() < get_blend_factor(ZurdBlends.Blend.DUELISTS)


## Flies at the ship and bumps it once close, then bounces back [member bounce_back_distance] from it.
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
		movement_component.process_fly_to(self, ship.global_position + away * (bounce_back_distance + 10.0), movement_component.hunting_speed, delta, ship.velocity)
		return
	if distance <= charge_reach + get_body_radius():
		var factor := get_threat_factor()
		ship.flight_controller.knock(-away * bump_speed * factor, bump_shake_time, bump_shake_size * factor)
		_charging = false
		_bouncing_back = true
		_charge_wait = charge_cooldown
		return
	movement_component.process_fly_to(self, ship.global_position, movement_component.hunting_speed, delta, ship.velocity)


## Stops a charge or a bounce back; a stopped charge still waits its cooldown.
func _end_charge() -> void:
	if _charging:
		_charge_wait = charge_cooldown
	_charging = false
	_bouncing_back = false


## A cloud formed where it can see it (Zurd Core Design Doc §12.5): it drops its target and its
## hostility (its anger falls to the calm threshold) and chases the cloud for [member chase_time],
## bouncing off it, then gives up and goes home. [param body_radius] is the cloud's radius in its
## cloud body's space, before it grows. A driven-off Zurd ignores it.
func start_cloud_chase(cloud: SculptureMass, body_radius: float) -> void:
	if is_driven_off():
		return
	_drop_target()
	_caught = null
	_set_state(false)
	anger.value = minf(anger.value, anger.calm_threshold)
	_chased_cloud = cloud
	_cloud_radius = body_radius
	_chase_left = chase_time
	_bounce_left = 0.0


func _apply_anger_settings() -> void:
	if role:
		anger.configure(role, temperament)
	anger.hostile_threshold = hostile_threshold
	anger.calm_threshold = calm_threshold
	anger.calm_delay = calm_delay
	anger.decay_rate = decay_rate
	_update_drive_off_swats()


## Swats that drive it off: by boldness, plus one per [member growth_per_swat] it has grown since it
## spawned. A timid Zurd still flees at the first.
func _update_drive_off_swats() -> void:
	var factor := _get_drive_off_factor()
	var swat_range := Vector2i(roundi(lerpf(bold_swats.x, full_threat_bold_swats.x, factor)), roundi(lerpf(bold_swats.y, full_threat_bold_swats.y, factor)))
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
		ZurdRole.Home.WATCH:
			if is_instance_valid(home_sculpture):
				var piece := sight_component.find_piece_of(home_sculpture, global_position, is_free)
				if piece:
					return piece
			return sight_component.find_hostile_target(global_position, tolerated, is_free)
		_:
			if is_raiding():
				# Its own piece if one is free, else any: the whole pack swarms the sculpture.
				var raided := sight_component.find_piece_of(_raid_mass, global_position, is_free)
				return raided if raided else sight_component.find_piece_of(_raid_mass, global_position)
			return sight_component.find_area_target(global_position, pack_center, maxf(hunt_radius, pack_radius), is_free)


## With nothing to eat: a Shadow keeps to its spot by the ship (moving along with the ship, and
## swooping back when it has been out of view), a Grazer wanders around its pack's middle, a Sentinel
## circles what it watches.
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
		ZurdRole.Home.WATCH:
			movement_component.process_watch(self, get_watch_center(), delta)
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


## Knocked, then dazed: it tumbles to a stop like a swatted Zurd, then drifts away from the ship,
## spinning lazily. After its drift time it shrinks away and despawns, whether in view or not.
func _process_expelled(delta: float) -> void:
	_expel_time += delta
	if _expel_knock_left > 0.0:
		_expel_knock_left -= delta
		_tumble(delta)
		movement_component.process_stunned(self, delta)
	else:
		var ship := _get_ship()
		var from := ship.global_position if ship else _retreat_origin
		var away := global_position - from
		away.y = maxf(away.y, 0.0)
		if away.length_squared() < 0.0001:
			away = Vector3.UP
		var drift := away.normalized() * blast_drift_speed * get_speed_factor()
		velocity = velocity.lerp(drift, 1.0 - exp(-1.5 * delta))
		move_and_slide()
		# A lazy spin around an axis that wanders, so it reads as dazed.
		_tumble_axis = _tumble_axis.rotated(Vector3.UP, 0.7 * delta).normalized()
		global_rotate(_tumble_axis, blast_drift_spin * delta)
	if _expel_shrink < 0.0 and _expel_time >= _expel_drift_time:
		_expel_shrink = 0.0
		var visual := movement_component.visual_root
		_expel_visual_scale = visual.scale if visual else Vector3.ONE
	if _expel_shrink >= 0.0:
		_expel_shrink += delta
		var left := 1.0 - _expel_shrink / maxf(blast_shrink_time, 0.01)
		if left <= 0.0:
			queue_free()
			return
		if movement_component.visual_root:
			movement_component.visual_root.scale = _expel_visual_scale * left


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


## Chases the cloud: flies at its middle and bounces off with a spin whenever it reaches it, until
## the chase time is up. It can't eat the cloud.
func _process_cloud_chase(delta: float) -> void:
	_chase_left -= delta
	var body: Node3D = _chased_cloud.get_cloud_body() if is_instance_valid(_chased_cloud) else null
	if _chase_left <= 0.0 or body == null:
		_end_cloud_chase()
		return
	if _bounce_left > 0.0:
		_bounce_left -= delta
		rotate_object_local(Vector3.UP, bounce_spin * delta)
		movement_component.process_stunned(self, delta)
		return
	var center := body.global_position
	var reach := _cloud_radius * body.global_basis.get_scale().x + get_body_radius()
	if global_position.distance_to(center) <= reach:
		_bounce_off(center)
		return
	movement_component.process_fly_to(self, center, chase_speed * get_speed_factor(), delta)


## Boing: knocked away from the cloud's middle and up a little.
func _bounce_off(center: Vector3) -> void:
	var away := global_position - center
	if away.length_squared() < 0.0001:
		away = Vector3.UP
	velocity = (away.normalized() + Vector3.UP * 0.5).normalized() * bounce_speed
	_bounce_left = bounce_time
	cloud_bounces += 1


func _end_cloud_chase() -> void:
	_chase_left = 0.0
	_bounce_left = 0.0
	_chased_cloud = null
	_look_timer = 0.0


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
	if randf() < get_blend_factor(ZurdBlends.Blend.DUELISTS):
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
		movement_component.watch_distance *= ratio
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


## The colour its behaviour shows, the first that applies: stunned or dazed (flashing), driven off or
## drifting, Hostile, calming down, eating (unless anger is past [member anger_over_eating]), anger
## building, calm (transparent).
func get_look_color() -> Color:
	if _stun_left > 0.0 or _throw_left > 0.0 or (_expelled and _expel_knock_left > 0.0):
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


## Testing: a bar over the Zurd showing its anger, so playtesters see which Zurds are heating up
## (Zurd Core Design Doc §12.7). Only while the director's show_anger_bars is on. It keeps its size on
## screen at any distance, and hides far away.
func _make_anger_bar() -> void:
	if director == null or not director.show_anger_bars:
		return
	_anger_bar = Label3D.new()
	_anger_bar.name = "AngerBar"
	_anger_bar.position = Vector3(0.0, 8.0, 0.0)
	_anger_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_anger_bar.fixed_size = true
	_anger_bar.pixel_size = 0.0008
	_anger_bar.font_size = 32
	_anger_bar.outline_size = 8
	_anger_bar.outline_modulate = Color(0.0, 0.0, 0.0, 0.6)
	_anger_bar.visibility_range_end = 800.0
	_anger_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_anger_bar)
	_base_positions[_anger_bar] = _anger_bar.position


## Redraws the anger bar: filled to its anger, green through yellow to red at the hostile threshold
## (red while Hostile), with arrows while it's rising or falling.
func _update_anger_bar(delta: float) -> void:
	if _anger_bar == null:
		return
	_anger_bar_timer -= delta
	if _anger_bar_timer > 0.0:
		return
	_anger_bar_timer = ANGER_BAR_INTERVAL
	_anger_history.append(anger.value)
	if _anger_history.size() > ANGER_BAR_TREND_STEPS + 1:
		_anger_history.pop_front()
	var change := anger.value - _anger_history[0]
	var filled := clampi(roundi(anger.value * ANGER_BAR_CELLS), 0, ANGER_BAR_CELLS)
	var bar := "█".repeat(filled) + "░".repeat(ANGER_BAR_CELLS - filled)
	# An arrow on each side keeps the bar centred over the Zurd.
	if change > 0.005:
		bar = "▲ %s ▲" % bar
	elif change < -0.005:
		bar = "▼ %s ▼" % bar
	_anger_bar.text = bar
	_anger_bar.modulate = _get_anger_color()


func _get_anger_color() -> Color:
	var hot := Color(1.0, 0.2, 0.15)
	if is_hostile:
		return hot
	var calm := Color(0.35, 1.0, 0.35)
	var warm := Color(1.0, 0.9, 0.25)
	var heat := clampf(anger.value / maxf(anger.hostile_threshold, 0.01), 0.0, 1.0)
	return calm.lerp(warm, heat * 2.0) if heat < 0.5 else warm.lerp(hot, heat * 2.0 - 1.0)


## Only a fast object counts as thrown to it: food the Zurd flies into is slow.
func _on_hit_area_body_entered(body: Node3D) -> void:
	var obj := body as RigidBody3D
	if obj == null or obj is SculptureMass or not ObjectTracker.is_trackable(obj):
		return
	if obj.linear_velocity.length() >= object_hit_speed:
		catch_object(obj)
