class_name Zurd
extends CharacterBody3D

## A Zurd (Zurd Core Design Doc §5, §6, §12). Its role ([ZurdRole]) gives it a home; its temperament
## ([ZurdTemperament]) its pace, size and, for a Shadow, how close it sits.
## Its mood is the world's wanted level (the director's Threat Level; plan
## 2026-12-12-zurd-wanted-level): every Zurd is calm at level 0 and Hostile from level 1, and the level
## unlocks what Hostile Zurds do ([ZurdThreat]). A Pursuit Zurd is always Hostile.
## Calm, it grazes every loose object it sees that has been loose a while, going after them at an easy
## pace and eating them slowly. Otherwise it keeps to its home: a Shadow to its spot around the ship in
## the players' view (swooping back when it has been out of view), a Grazer to its pack, a Pursuit Zurd
## sweeping across the view.
## Hostile, every Zurd goes for the nearest object it sees, loose or in a sculpture alike. It keeps out
## of the space around the ship, except to fetch food there.
## Every Zurd takes [member dispatch_swats] swats (plan 2026-12-05-dispatch-and-respawn): the ones
## before the last stun it, the last dispatches it: dazed, it drifts off and despawns like a Zurd a
## cloud's blast threw, and the director sends a replacement later. A launched object flying into it is
## food: it snatches it and eats it quickly (§12.7).
## It grows with every part it eats, up to a cap, and stays big: bigger is slower (§12.4). A new
## cloud's blast knocks it away from the ship ([method expel], [method knock_away]).

const GROUP := &"zurds"
## How many spots latched Zurds have around the middle of the view: the edges and corners
## ([method get_latch_spot]).
const LATCH_EDGE_SPOTS := 8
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

@export_group("Passive")
## Seconds a Passive Zurd takes to eat a bite (a Hostile one takes the mouth's eat_duration).
@export var passive_eat_time: float = 3.0
## A Passive Zurd grazes every loose object it sees once the object has been loose this long (plan
## 2026-11-28-detach-grazing-markers-strafe), so fresh launches have time to join a sculpture.
@export var graze_delay: float = 20.0
## How often a Zurd picking food goes for a large object (grown from copies of one asset) over a
## single one, when one is near enough (plan 2026-12-12-zurd-feeding-large-objects;
## [member ZurdSightComponent.large_reach]). Rolled for each new meal.
@export_range(0.0, 1.0) var large_first_chance: float = 0.8

@export_group("Feeding")
## Least speed a launched object needs, flying into the Zurd, to count as thrown to it. Food the Zurd
## flies into itself is slow.
@export var object_hit_speed: float = 8.0
## How much faster than a Hostile bite it eats an object thrown to it.
@export var catch_eat_speed: float = 4.0
## How much longer each bite of a combined object takes (grown from copies of one asset; plans
## 2026-12-07-tough-big-objects, 2026-12-12-shrink-while-chewed): bite time × its copies left ^ this.
## Each bite takes one copy off, so the object shrinks a step every bite; 0.5 makes a bite of a 4-copy
## object twice as long as a normal one, 0 makes every bite the same. Up to the director's max_chewers
## Zurds may chew on one at once. Applies to grazing, Hostile bites and caught food alike.
@export_range(0.0, 3.0, 0.01) var big_bite_exponent: float = 0.5

@export_group("Threat")
## Seconds a Hostile bite takes at Threat 5; at Threat 0 it takes the mouth's eat_duration (plan
## 2026-11-28-tougher-zurds-variants, Blend 1).
@export var full_threat_bite_time: float = 1.75
## A swat's stun at Threat 5 (plan 2026-11-28-tougher-zurds-variants, Blend 3); it moves there from
## [member stun_time] as the Threat Level rises.
@export var full_threat_stun_time: float = 1.2

@export_group("Ship Attack")
## A Hostile Zurd with nothing to eat that can see the ship may attack it once the wanted level allows
## (plan 2026-12-12-zurd-wanted-level: charges from level 3, latching from 4): every this many seconds
## it tries, with [member ship_attack_chance].
@export var ship_attack_roll_interval: float = 2.0
@export_range(0.0, 1.0) var ship_attack_chance: float = 0.5
## Seconds it keeps going for the ship, to latch on or charge, before it gives up; it gives up at once
## when it loses sight of the ship. Then it waits its cooldown. Without it a Zurd slower than the ship
## could chase it across the map (plan 2026-12-01-pre-merge-prune).
@export var ship_attack_give_up_time: float = 8.0
## Once latching is unlocked, the chance an attack is a latch rather than a charge (0.5 until plan
## 2026-12-14-more-latches).
@export_range(0.0, 1.0) var latch_chance: float = 0.65
## It latches on once it's this close to the ship (plus its own body radius).
@export var latch_distance: float = 15.0
## Launch stamina it adds to the ship's meter per second while latched, at Threat 5 (scaled by the
## Threat factor).
@export var latch_strain: float = 8.0
## Latched, it holds on until it is dodged off, dispatched by a dash, blasted by a cloud, or the wanted level
## drains to 0 (plans 2026-12-12-latch-view, 2026-12-12-zurd-wanted-level): it never lets go by itself, swats and launches pass through it, and the ship
## doesn't ram it. The first Zurd latched on sits over the middle of the view, covering
## [member latch_cover] of its height; the others sit half on screen at its edges (left, right, top,
## bottom), all facing the camera.
@export_range(0.05, 1.0) var latch_cover: float = 0.6
## Seconds to slide into its place in view, when it latches on or moves up to the middle.
@export var latch_settle_time: float = 0.4
## Each latch sits a little differently, rolled as it latches on and kept while it holds on. These are
## in half the view's height: how far the middle one may sit off centre, how far an edge one may slide
## along its edge, and how much more or less of an edge one may peek in.
@export var latch_middle_shift: float = 0.15
@export var latch_edge_slide: float = 0.4
@export var latch_edge_peek: float = 0.2
## Seconds after it lets go before the ship, launches and swats hit it again.
@export var unlatch_pass_time: float = 0.75
## Seconds after it lets go (or is knocked off) before it may go for the ship again (12 until plan
## 2026-12-14-more-latches).
@export var latch_cooldown: float = 9.0
## Seconds between its bumps while latched.
@export var bump_interval: float = 1.5
## A bump at Threat 5 (scaled by the Threat factor), while latched (Blend 1) or charging (Blend 3): a
## shove (m/s) and a shake (seconds, metres).
@export var bump_speed: float = 6.0
@export var bump_shake_time: float = 0.3
@export var bump_shake_size: float = 0.15
## How fast it pushes off when it lets go (m/s).
@export var let_go_speed: float = 30.0
## How many dodges it takes to shake it off once latched: rolled in this range (inclusive) each time it
## latches on (plan 2026-12-12-dash), favouring counts other latched Zurds don't have left. Shaken off,
## it takes a swat. A dash dispatches it at once (plan 2026-12-13-tuning-batch).
@export var shake_off_dodges: Vector2i = Vector2i(1, 3)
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
## Swats that dispatch a Zurd, the same for every Zurd (plan 2026-12-05-dispatch-and-respawn). Each
## before the last stuns it.
@export_range(1, 20) var dispatch_swats: int = 5
@export var stun_time: float = 2.0
## Speed a hit throws the Zurd back at, easing to a stop over the stun.
@export var knockback_speed: float = 120.0
## How fast a hit sets it tumbling (radians per second), easing off at swat_tumble_slowdown.
@export var swat_tumble_speed: float = 14.0
@export var swat_tumble_slowdown: float = 2.5
## Least time between two hits that count, so one swat (a spread of projectiles) or one ram (contact
## over several frames) counts once.
@export var hit_cooldown: float = 0.4

@export_group("Growth")
## Size it gains per part it eats (1 is the Zurd as built). It stays big.
@export var growth_per_bite: float = 0.1
## The largest it grows.
@export var max_size: float = 4.5
## Bigger is slower: its speeds are multiplied by its size to the power of minus this (at 0.3, a
## 4.5× Zurd moves at about 64%).
@export var size_slowdown: float = 0.3

@export_group("Shadow")
## Seconds a Shadow may be out of the camera's view before it swoops back to its spot.
@export var view_lost_time: float = 1.5
## Speed it swoops back at (the ship flies at up to 55 m/s).
@export var swoop_speed: float = 90.0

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

@export_group("Leaving")
## How steeply a Pursuit Zurd sent away climbs or dives as it leaves (min, max; 1 is 45 degrees).
## Shallow, so it stays in the players' view a little longer (plan 2026-12-01-pre-merge-prune).
@export var retreat_climb: Vector2 = Vector2(0.05, 0.15)

@export_group("Augments")
## Deflation (plan 2026-12-15-first-zurd-augments): while it runs every Zurd shrinks to this share of
## its size over [member deflate_time], moves at [member deflate_speed_scale] of its speeds, eats at
## [member deflate_eat_scale] of its speed, and one swat dispatches it. A latched one lets go.
@export_range(0.05, 1.0) var deflate_scale: float = 0.35
@export var deflate_time: float = 0.5
@export_range(0.05, 1.0) var deflate_speed_scale: float = 0.5
@export_range(0.05, 1.0) var deflate_eat_scale: float = 0.5
## Grounded Zurd: while it runs every Zurd but a latched one falls at [member grounded_gravity] (m/s²),
## bounces off anything solid keeping [member grounded_bounce] of its speed into it (and
## [member grounded_friction] of its speed along it), and once on the ground gets about by hops
## [member hop_height] high every [member hop_interval] seconds at [member hop_speed], toward food up to
## [member hop_reach] above it. It can still eat.
@export var grounded_gravity: float = 30.0
@export_range(0.0, 1.0) var grounded_bounce: float = 0.7
@export_range(0.0, 1.0) var grounded_friction: float = 0.85
@export var grounded_rest_speed: float = 3.0
@export var hop_height: float = 3.0
@export var hop_interval: float = 1.0
@export var hop_speed: float = 6.0
@export var hop_reach: float = 10.0
## A hop's landing keeps this much of its speed into the ground (the fall from the sky keeps
## [member grounded_bounce]), so each hop ends in a bounce or two (plan 2026-12-15-augment-tuning).
@export_range(0.0, 1.0) var hop_bounce: float = 0.45
## Squash and stretch while grounded (its mesh only, never its shapes): a landing squashes it up to
## [member land_squash] shorter (and half that wider), a hop stretches it [member hop_stretch] taller,
## and it springs back at [member squash_spring] wobbles a second, overshooting a little
## ([member squash_damping]). On the ground it breathes by [member idle_wobble] at
## [member idle_wobble_rate] a second, so it's never still.
@export_range(0.0, 0.9) var land_squash: float = 0.3
@export_range(0.0, 0.9) var hop_stretch: float = 0.2
@export var squash_spring: float = 5.0
@export_range(0.0, 1.0) var squash_damping: float = 0.3
@export_range(0.0, 0.5) var idle_wobble: float = 0.05
@export var idle_wobble_rate: float = 2.0
## Fly Paper: a Zurd stuck to a sticky object shows this colour.
@export var stuck_color: Color = Color(0.3, 1.0, 0.25, 0.5)

@export_group("Look")
## Its colour says what it's doing, nothing else (plan 2026-11-25-zurd-colour-only). Placeholder
## overlays over the body. Hostile:
@export var hostile_color: Color = Color(1.0, 0.1, 0.1, 0.5)
## Calm and going for food or eating it.
@export var eating_color: Color = Color(0.7, 0.4, 1.0, 0.32)
## Stunned or dazed: flashes of this colour, this many a second.
@export var stunned_color: Color = Color(1.0, 1.0, 1.0, 0.65)
@export var stun_flash_rate: float = 5.0
## Leaving, or drifting away dispatched or after a cloud blast.
@export var driven_off_color: Color = Color(0.5, 0.5, 0.55, 0.55)
## Wounds (plan 2026-12-06-wounded-zurd-lods, revision 2): the head's level of detail by swats taken
## (0, 1, 2, ..., the last also once dispatched). 0 is the whole head, n the mesh's n-th generated LOD
## (each about half the triangles of the last), shown at every distance. Past the end the last value
## holds, a level past the mesh's LODs is its coarsest; wounds never heal.
@export var wound_lods: PackedInt32Array = PackedInt32Array([0, 5, 6, 7, 8, 9])
## Wounded heads already built, by whole head and level, shared by every Zurd.
static var _wounded_heads: Dictionary = {}
## The whole head this Zurd started with.
var _whole_head: ArrayMesh

## Set by the [ZurdDirector] that directs this Zurd.
var director: ZurdDirector
## The difficulty it was spawned at, set by the director before [method setup] (plan
## 2026-12-01-difficulty-setting). Null counts as Normal: no change.
var difficulty: DifficultyLevel
## Its role (set by [method setup]); null until then, when it acts like a Grazer without a pack.
var role: ZurdRole
var temperament := ZurdTemperament.new()
## Its mood: set from the director's wanted level ([method _update_hostility]).
var is_hostile: bool = false
## Swats it has taken ([member dispatch_swats] dispatch it).
var swats: int = 0
## Its size: 1 is the Zurd as built. It starts at its temperament's body size and grows as it eats
## (see [method set_size]).
var size: float = 1.0

## A Grazer's pack: its middle (world; the director moves it as the pack roams), the radius the
## members wander in, and the pack's index among the director's packs (-1 for a Zurd spawned by hand,
## whose pack stays where it spawned).
var pack_center: Vector3
var pack_radius: float = 60.0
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
## True once a cloud's blast has knocked it, or its last swat dispatched it: dazed, it drifts off and
## despawns (plan 2026-11-24-gentle-cloud-blast). [member _dispatched] tells the two apart.
var _expelled: bool = false
var _dispatched: bool = false
## Seconds since the blast, the knock left, its drift time (rolled at the blast), and the shrink so far
## (negative until it starts).
var _expel_time: float = 0.0
var _expel_knock_left: float = 0.0
var _expel_drift_time: float = 10.0
var _expel_shrink: float = -1.0
var _expel_visual_scale: Vector3 = Vector3.ONE
## Game time.
var _time: float = 0.0
var _look_timer: float = 0.0
var _stun_left: float = 0.0
## The tumble of a hit.
var _tumble_axis: Vector3 = Vector3.RIGHT
var _tumble_rate: float = 0.0
## Where it was when it was expelled or sent away, for drifting or leaving when there's no ship.
var _retreat_origin: Vector3
## How much a leaving Pursuit Zurd climbs (or, below 0, dives).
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
## Seconds it has been latched onto the ship; 0 when it isn't (plan 2026-12-13-latch-drains-arsenal).
var _latched_time: float = 0.0
## The ship's dodge and dash counts when it latched on, and the dodges it takes to shake it off.
var _latch_dodge_base: int = 0
var _latch_dash_base: int = 0
var _dodges_to_shake: int = 2
## Latched: where it is in the camera's space, where it slid in from, its place among the latched Zurds
## (0 the middle of the view) and how far it has slid (0 to 1).
var _latch_offset: Vector3 = Vector3.ZERO
var _latch_from: Vector3 = Vector3.ZERO
var _latch_slot: int = -1
var _latch_settle: float = 1.0
## This latch's roll for where it sits ([method get_latch_spot]), each part from -1 to 1. Zero sits
## exactly in the middle or on the edge.
var latch_jitter: Vector2 = Vector2.ZERO
## This meal's roll of [member large_first_chance].
var _prefers_large: bool = false
## Its collision layers while latched are off (so the ship, launches and swats pass through), kept here.
var _latch_saved_layer: int = 0
## Seconds left before its collision layers come back after it let go (-1: not waiting).
var _unlatch_pass_left: float = -1.0
var _bump_left: float = 0.0
var _ship_roll_left: float = 0.0
## Seconds left of skipping food for the ship ([member ZurdRole.ship_over_food_chance]), and until the
## next roll for it.
var _skip_food_left: float = 0.0
var _skip_roll_left: float = 0.0
var _ship_attack_wait: float = 0.0
## Seconds it has been going for the ship, to latch on or charge.
var _attack_time: float = 0.0
## Ship charge: charging, bouncing back after a bump, and seconds before it may attack again.
var _charging: bool = false
var _bouncing_back: bool = false
var _charge_wait: float = 0.0
## Its own overlay, recoloured as its behaviour changes.
var _look_material: StandardMaterial3D
## Seconds until a hit counts again.
var _hit_cooldown_left: float = 0.0
## Seconds a Shadow has been out of the camera's view, and whether it's swooping back.
var _out_of_view_time: float = 0.0
var _swooping: bool = false
## Plan 2026-12-13-dash-loses-zurds: where a Shadow or Pursuit Zurd was when the ship was lost after a
## dash (it wanders there; INF while the ship isn't lost), and true on its way back once the ship is
## found, at the director's searching speed until it reaches its spot.
var _lost_at: Vector3 = Vector3.INF
var _searching: bool = false
## Its parts at size 1: shape radii (the shapes are its own copies) and node positions.
var _base_radii: Dictionary[CollisionShape3D, float] = {}
var _base_positions: Dictionary[Node3D, Vector3] = {}
var _base_mesh_scale: Vector3 = Vector3.ONE
var _body_shape: CollisionShape3D
## Deflation: its shrink now (1: none), easing to [member deflate_scale] while Deflation runs.
var _deflation: float = 1.0
## Grounded Zurd: whether it's falling and bouncing, whether it's on the ground now, and seconds to its
## next hop.
var _grounded: bool = false
var _on_ground: bool = false
var _hop_left: float = 0.0
## True after it has hopped (its landings bounce by [member hop_bounce]); false while it falls from a swat or
## from the sky.
var _hopping: bool = false
## True once it has touched the ground since its latest hop (or fall).
var _landed: bool = false
## Its squash (positive: shorter and wider; negative: taller), the squash's speed, and its wobble's phase.
var _squash: float = 0.0
var _squash_speed: float = 0.0
var _wobble_phase: float = randf() * TAU
## Fly Paper: the sticky object it's stuck to (null: none), where it sits in that object's space, true
## until that's worked out again (it just stuck, or its object became another node), the body it
## ignores collisions with meanwhile, and whether it's trapped (still stuck once Fly Paper ended: the
## director counts it as gone).
var _stuck_to: Node3D = null
var _stuck_offset: Transform3D = Transform3D.IDENTITY
var _stuck_dirty: bool = false
var _stuck_body: PhysicsBody3D = null
var _trapped: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_look_material = _make_tint(Color(1.0, 1.0, 1.0, 0.0))
	_capture_parts()
	if hit_area:
		hit_area.body_entered.connect(_on_hit_area_body_entered)
	if mouth_component:
		mouth_component.touched_sticky.connect(_on_touched_sticky)
	EventBus.object_eaten.connect(_on_object_eaten)
	set_size(temperament.body)
	_update_look()
	_update_health_bar()
	_update_wounds()


## Gives the Zurd [param new_role] and rolls its temperament with [param rng]: its sight, its speeds and
## its size. Called once, by the director, before it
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


## Switches the Zurd to [param new_role], keeping its temperament.
func set_role(new_role: ZurdRole) -> void:
	role = new_role
	if sight_component:
		sight_component.sight_radius = role.sight_radius
	_look_timer = 0.0
	if is_inside_tree():
		_update_look()


func get_role_name() -> String:
	return role.role_name if role else "Zurd"



## True when [param point] is in its sight.
func can_see(point: Vector3) -> bool:
	return sight_component != null and sight_component.can_see(global_position, point)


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
	return 3.0 * get_shown_size()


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


## How many times longer a bite of [param target] takes than a bite of a single object: its parts ^
## [member big_bite_exponent], so an object grown from copies of one asset is tougher to chew (plan
## 2026-12-07-tough-big-objects). 1 for a single object, or anything that isn't a launched object.
func get_toughness(target: Node3D) -> float:
	var parts: ObjectParts = null
	if target is MassPiece:
		parts = (target as MassPiece).parts
	elif target is RigidBody3D and target.has_meta(ObjectParts.META):
		parts = target.get_meta(ObjectParts.META) as ObjectParts
	if parts == null or parts.count() <= 1:
		return 1.0
	return pow(float(parts.count()), big_bite_exponent)


## The difficulty's scale on a Hostile Zurd's hunting and bites: 1 at Normal.
func _get_hostile_speed_scale() -> float:
	return difficulty.hostile_speed_scale if difficulty else 1.0


## How long a swat stuns it: [member stun_time] at Threat 0, falling to
## [member full_threat_stun_time] at Threat 5.
func get_stun_time() -> float:
	return lerpf(stun_time, full_threat_stun_time, get_threat_factor())


## Makes it [param new_size] (1 is the Zurd as built), at most [member max_size] (Zurd Core Design Doc
## §12.4). Its mesh, body, mouth, hit area and labels scale together and its speeds fall with size.
## The body node itself stays unscaled: Godot advises against scaling physics bodies.
func set_size(new_size: float) -> void:
	var old := size
	size = clampf(new_size, 0.1, maxf(max_size, 0.1))
	if not is_equal_approx(size, old):
		_apply_size(old)


func _physics_process(delta: float) -> void:
	if not sight_component or not movement_component or not mouth_component:
		return
	_time += delta
	_hit_cooldown_left -= delta
	_ship_attack_wait = maxf(_ship_attack_wait - delta, 0.0)
	_charge_wait = maxf(_charge_wait - delta, 0.0)
	if _unlatch_pass_left >= 0.0:
		_unlatch_pass_left -= delta
		if _unlatch_pass_left < 0.0 and not _latched:
			collision_layer = _latch_saved_layer
	_update_hostility()
	_update_lost()
	_update_view(delta)
	_update_look()
	_update_deflation(delta)
	_update_squash(delta)

	if _expelled:
		_process_expelled(delta)
		return
	if is_stuck():
		_process_stuck(delta)
		return
	if is_grounded_now():
		_process_grounded(delta)
		return
	elif _grounded:
		_end_grounded()
	if _stun_left > 0.0:
		_stun_left -= delta
		_tumble(delta)
		movement_component.process_stunned(self, delta)
		return
	if _leaving:
		_process_leaving(delta)
		return
	if _latched:
		_process_latched(delta)
		return

	_update_food_skip(delta)
	_look_timer -= delta
	if _look_timer <= 0.0 or not ObjectTracker.is_trackable(_target):
		_look_timer = sight_component.look_interval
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
	eat_speed /= get_toughness(_target)
	if is_deflated():
		eat_speed *= deflate_eat_scale
	mouth_component.set_target(_target, eat_speed)
	if _stealing and (not caught or mouth_component.is_eating()):
		_stealing = false
	if _target and mouth_component.is_eating():
		movement_component.process_eating(self, _target, mouth_component.get_mouth_position(), delta, mouth_component.get_hold_point())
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


## Turns the Zurd Hostile or calms it, at once. A Zurd on its way out can't turn Hostile. With a
## director the wanted level sets this every frame ([method _update_hostility]); without one (tests),
## it stays as set.
func set_hostile(hostile: bool) -> void:
	if hostile and is_driven_off():
		return
	_set_state(hostile)


func is_stunned() -> bool:
	return _stun_left > 0.0


## Whether a swat or ram now would be ignored: on its way out, within the hit cooldown, or stunned
## (its invincibility while it flashes and is knocked back).
func is_swat_immune() -> bool:
	return is_driven_off() or _hit_cooldown_left > 0.0 or is_stunned()


## True while it's on its way out of the world: dispatched, thrown by a cloud's blast, or a Pursuit
## Zurd leaving. It ignores swats, food and provocation meanwhile.
func is_driven_off() -> bool:
	return _expelled or _leaving


## True once a cloud's blast has thrown it, or its last swat dispatched it.
func is_expelled() -> bool:
	return _expelled


## True once its last swat dispatched it (plan 2026-12-05-dispatch-and-respawn).
func is_dispatched() -> bool:
	return _dispatched


## A cloud's blast (plan 2026-11-24-gentle-cloud-blast): it drops everything, calms, and is knocked
## away from [param from] like a swat, tumbling. Then it drifts off, dazed and spinning, like space
## trash, and after [member blast_drift_time] shrinks away and despawns, in view or not. True if this
## drove it off, false if it was already on its way out.
func expel(from: Vector3) -> bool:
	if _expelled:
		return false
	# Stuck to a sticky object, a cloud's blast dispatches it (plan 2026-12-15-first-zurd-augments).
	if is_stuck():
		dispatch(global_position - from)
		EventBus.zurd_dispatched.emit(self)
		return true
	var away := global_position - from
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_start_drift(from, away.normalized() + Vector3.UP * 0.2)
	return true


## Its last swat (plan 2026-12-05-dispatch-and-respawn): the same knock, dazed drift and shrinking
## away as a cloud's blast, thrown along [param push] (the swat's direction).
func dispatch(push: Vector3) -> void:
	if _expelled:
		return
	_unstick()
	_dispatched = true
	_update_wounds()
	var ship := _get_ship()
	var from := ship.global_position if ship else global_position - push
	if push.is_zero_approx():
		push = global_position - from
	if push.is_zero_approx():
		push = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_start_drift(from, push.normalized() + Vector3.UP * 0.2)


## Drops everything, calms and is thrown along [param push], tumbling, then drifts off away from
## [param from] (the ship's position when there's no ship), dazed, and shrinks away.
func _start_drift(from: Vector3, push: Vector3) -> void:
	_drop_target()
	_caught = null
	_set_state(false)
	_leaving = false
	_stun_left = 0.0
	_swooping = false
	_expelled = true
	_expel_time = 0.0
	_expel_knock_left = stun_time
	_expel_drift_time = randf_range(blast_drift_time.x, blast_drift_time.y)
	_expel_shrink = -1.0
	_retreat_origin = from
	_knock_back(push)
	if hit_area:
		hit_area.set_deferred(&"monitoring", false)


## A cloud's blast on a calm Grazer (plan 2026-11-24-never-alone-grazers): it drops what it's doing
## and is knocked away from [param from] and stunned like a swat, tumbling, then goes back to grazing.
## It stays.
func knock_away(from: Vector3) -> void:
	if _expelled:
		return
	if is_stuck():
		expel(from)
		return
	_drop_target()
	_caught = null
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
	# A latched one lets go first (plan 2026-12-12-zurd-wanted-level).
	if not is_pursuit() or _leaving:
		return
	_drop_target()
	_caught = null
	_set_state(false)
	_roll_retreat_tilt()
	_leaving = true


## True while a Shadow swoops back into the players' view.
func is_swooping() -> bool:
	return _swooping


## The object the Zurd is going after, or null.
func get_target() -> Node3D:
	return _target


## A swat, or the ship ramming the Zurd ([param swat_velocity]: the hit's direction and speed). The
## last of its [member dispatch_swats] dispatches it ([method dispatch]); the ones before stun it (each
## raises the wanted level, through the director). A Zurd on its way out ignores swats, and a hit within the hit cooldown of the last one
## doesn't count. A stunned Zurd is immune too ([method is_swat_immune]): while it flashes and is
## thrown back, swats don't count, so spamming swats can't dispatch it (2026-12-06 playtest).
func take_swat(swat_velocity: Vector3) -> void:
	# Swats and the ship's ramming pass through a latched Zurd (plan 2026-12-12-latch-view).
	if is_swat_immune() or _latched:
		return
	_hit_cooldown_left = hit_cooldown
	swats += 1
	_drop_target()
	# Deflated, one swat dispatches it (plan 2026-12-15-first-zurd-augments).
	if swats >= dispatch_swats or is_deflated():
		dispatch(swat_velocity)
		EventBus.zurd_dispatched.emit(self)
	else:
		_stun(swat_velocity)
		EventBus.zurd_stunned.emit(self)
	_update_health_bar()
	_update_wounds()


## The ship dashed into it, or dashed while it was latched on (plan 2026-12-13-tuning-batch): the dash
## is the ultimate, so it's dispatched at once, thrown along [param push], stunned, immune or latched
## alike. Only a Zurd already on its way out of the world (dispatched or blasted) ignores it.
func take_dash_hit(push: Vector3) -> void:
	if _expelled:
		return
	_end_ship_attack()
	swats = maxi(swats, dispatch_swats)
	dispatch(push)
	EventBus.zurd_dispatched.emit(self)
	_update_health_bar()


## A launched object [param obj] flew into the Zurd: food thrown to it (Zurd Core Design Doc §12.7).
## It snatches it out of the air, turns onto it and eats it quickly, then carries on. No stun, and not
## a swat. A driven-off Zurd and one still eating a thrown
## object ignore it.
func catch_object(obj: RigidBody3D) -> void:
	# A sticky object (Fly Paper) sticks it instead.
	if FlyPaper.is_sticky(obj):
		_on_touched_sticky(obj)
		return
	# Launches pass through a latched Zurd (plan 2026-12-12-latch-view).
	if is_driven_off() or ObjectTracker.is_trackable(_caught) or _latched:
		return
	_drop_target()
	_caught = obj
	_target = obj
	# Snatched: it stops flying on past the Zurd.
	obj.linear_velocity = velocity
	if director:
		director.claim(self, obj, true)


## True when it may steal a launch: Hostile, not on its way out, stunned or latched onto the ship, and not
## already eating something thrown to it.
func can_steal() -> bool:
	return (is_hostile and not is_driven_off() and not is_stunned() and not _latched and not is_stuck()
			and not ObjectTracker.is_trackable(_caught))


## Steals the freshly launched [param obj] (plan 2026-11-28-tougher-zurds-variants, Blend 1): it
## claims it, flies at it at [member swoop_speed] and eats it like food thrown to it.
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


## Seconds it has been latched onto the ship, 0 when it isn't. A latched Zurd eats the pedestal's object
## every [member ArsenalDrain.drain_time] of it (plan 2026-12-13-latch-drains-arsenal).
func get_latched_time() -> float:
	return _latched_time


## Ship attacks (plan 2026-11-28-final-thieves-duelists): a Hostile Zurd with nothing to eat that can see
## the ship tries every [member ship_attack_roll_interval], with a chance of the Threat factor, while the
## director allows another attacker. Then a coin flip ([member latch_chance]) picks the attack: latching
## on (it strains the ship's launch stamina and bumps it) or charging (one bump, then it bounces back).
func _update_ship_attack(delta: float) -> void:
	if not is_hostile:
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
	if randf() >= ship_attack_chance:
		return
	if director.may_latch() and randf() < latch_chance and not is_deflated():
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
	movement_component.process_fly_to(self, ship.global_position, get_hunting_speed(), delta, _get_ship_carry(ship))


func _latch(ship: PlayerShip) -> void:
	_ship_attack = false
	_latched = true
	_latched_time = 0.0
	var camera := ship.camera
	_latch_offset = camera.global_transform.affine_inverse() * global_position if camera else Vector3.ZERO
	_latch_from = _latch_offset
	_latch_slot = -1
	latch_jitter = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	_latch_settle = 1.0
	# Latching on again while still passed-through keeps the layers saved the first time.
	if _unlatch_pass_left < 0.0:
		_latch_saved_layer = collision_layer
	_unlatch_pass_left = -1.0
	collision_layer = 0
	if director:
		director.on_latched(self)
	_bump_left = 0.0
	velocity = Vector3.ZERO
	_latch_dodge_base = ship.flight_controller.dodge_count
	_latch_dash_base = ship.flight_controller.dash_count
	_dodges_to_shake = _roll_dodges_to_shake(ship)


## How many dodges will shake it off, from [member shake_off_dodges]. Among the counts in that range it
## picks one that the fewest other latched Zurds have left, so they tend to fall off one dodge at a time
## rather than all at once.
func _roll_dodges_to_shake(ship: PlayerShip) -> int:
	var low := shake_off_dodges.x
	var high := maxi(low, shake_off_dodges.y)
	var dodges := ship.flight_controller.dodge_count
	var taken := {}
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as Zurd
		if other == null or other == self or not other.is_latched():
			continue
		var left := other._dodges_to_shake - (dodges - other._latch_dodge_base)
		taken[left] = int(taken.get(left, 0)) + 1
	var fewest := -1
	var picks: Array[int] = []
	for count in range(low, high + 1):
		var used := int(taken.get(count, 0))
		if fewest < 0 or used < fewest:
			fewest = used
			picks = [count]
		elif used == fewest:
			picks.append(count)
	return picks.pick_random()


## Latched: it rides along at its place in the players' view ([method _ride_in_view]), fills the
## ship's launch stamina meter and bumps it, until dodges or a dash shake it off (or a cloud's blast
## clears it). Calming down doesn't free the ship (plan 2026-12-12-latch-view).
func _process_latched(delta: float) -> void:
	var ship := _get_ship() as PlayerShip
	if ship == null:
		_end_ship_attack()
		return
	_latched_time += delta
	var flight := ship.flight_controller
	if flight.dash_count != _latch_dash_base:
		# A dash dispatches it at once (plans 2026-12-12-dash, 2026-12-13-tuning-batch), thrown off
		# behind the ship.
		take_dash_hit(ship.global_basis.z * let_go_speed)
		return
	if flight.dodge_count - _latch_dodge_base >= _dodges_to_shake:
		# Its last dodge shakes it off (plans 2026-12-10-dodge, 2026-12-12-dash): left behind as the
		# ship darts away, and it takes a swat.
		_end_ship_attack()
		take_swat(-flight.get_dodge_direction() * let_go_speed)
		return
	_ride_in_view(ship, delta)
	velocity = ship.velocity
	var factor := get_threat_factor()
	if ship.stamina:
		ship.stamina.add_strain(latch_strain * factor * delta)
	_bump_left -= delta
	if _bump_left <= 0.0:
		_bump_left = bump_interval
		var side := ship.global_basis.x * (1.0 if randf() < 0.5 else -1.0)
		ship.flight_controller.knock(side * bump_speed * factor, bump_shake_time, bump_shake_size * factor)


## Holds it at its place in the players' view, facing the camera, sliding there over
## [member latch_settle_time] when it latches on or moves up to the middle.
func _ride_in_view(ship: PlayerShip, delta: float) -> void:
	var camera := ship.camera
	if camera == null:
		return
	var slot := director.get_latch_slot(self) if director else 0
	if slot != _latch_slot:
		_latch_slot = slot
		_latch_from = _latch_offset
		_latch_settle = 0.0
	_latch_settle = minf(_latch_settle + delta / maxf(latch_settle_time, 0.001), 1.0)
	_latch_offset = _latch_from.lerp(get_latch_spot(camera, maxi(slot, 0)), smoothstep(0.0, 1.0, _latch_settle))
	global_position = camera.global_transform * _latch_offset
	var to_camera := camera.global_position - global_position
	if to_camera.length_squared() > 0.0001 and absf(to_camera.normalized().dot(Vector3.UP)) < 0.99:
		look_at(camera.global_position, Vector3.UP)


## Where a latched Zurd in [param slot] sits, in [param camera]'s space: slot 0 straight ahead, close
## enough that its head covers [member latch_cover] of the view's height; slots 1 to 8 as far ahead,
## their middles on the view's edges and corners (left, right, the top corners, top, bottom, the bottom
## corners), so part of each shows. Past 8 the spots are used again.
func get_latch_spot(camera: Camera3D, slot: int) -> Vector3:
	var half_tan := tan(deg_to_rad(camera.fov) * 0.5)
	var distance := get_body_radius() / (maxf(latch_cover, 0.01) * half_tan)
	var half_height := distance * half_tan
	if slot <= 0:
		var shift := latch_jitter * latch_middle_shift * half_height
		return Vector3(shift.x, shift.y, -distance)
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(viewport_size.y, 1.0)
	# Left and right first, then the top corners, top, bottom and the bottom corners.
	var edges := [
		Vector2(-aspect, 0.0), Vector2(aspect, 0.0),
		Vector2(-aspect, 1.0), Vector2(aspect, 1.0),
		Vector2(0.0, 1.0), Vector2(0.0, -1.0),
		Vector2(-aspect, -1.0), Vector2(aspect, -1.0),
	]
	var edge: Vector2 = edges[(slot - 1) % edges.size()]
	var outward := edge.normalized()
	var along := Vector2(-outward.y, outward.x)
	var spot := edge + along * latch_jitter.x * latch_edge_slide - outward * latch_jitter.y * latch_edge_peek
	return Vector3(spot.x * half_height, spot.y * half_height, -distance)


## Its place among the latched Zurds (0: the middle of the view), or -1 when not latched.
func get_latch_slot() -> int:
	return _latch_slot if _latched else -1


## The swat straight ahead knocks it off the ship (plan 2026-12-12-latch-view, addendum): it lets go and
## takes a swat, pushed along [param swat_velocity]. Does nothing unless it is latched on.
func swat_off_ship(swat_velocity: Vector3) -> void:
	if not _latched:
		return
	_end_ship_attack()
	take_swat(swat_velocity)


## How many Zurds in [param tree] are latched onto the ship.
static func count_latched(tree: SceneTree) -> int:
	var count := 0
	for node in tree.get_nodes_in_group(GROUP):
		if node is Zurd and (node as Zurd).is_latched():
			count += 1
	return count


## The latched Zurd holding the middle of the view (slot 0), or null when the middle is empty. The
## director's slot is asked, so a Zurd that has only just latched on counts too.
static func get_middle_latched(tree: SceneTree) -> Zurd:
	for node in tree.get_nodes_in_group(GROUP):
		var zurd := node as Zurd
		if zurd == null or not zurd.is_latched():
			continue
		var slot := zurd.director.get_latch_slot(zurd) if zurd.director else zurd.get_latch_slot()
		if slot == 0:
			return zurd
	return null


## Stops going for the ship, or lets go of it, and waits [member latch_cooldown] before trying again.
func _end_ship_attack() -> void:
	if not _ship_attack and not _latched:
		return
	if _latched:
		# It stays something the ship passes through a moment longer, so the ship darting off doesn't
		# ram the Zurd it just shook off, right in front of it.
		_unlatch_pass_left = unlatch_pass_time
		if director:
			director.on_unlatched(self)
	_ship_attack = false
	_latched = false
	_latched_time = 0.0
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
		movement_component.process_fly_to(self, ship.global_position + away * (bounce_back_distance + 10.0), get_hunting_speed(), delta, _get_ship_carry(ship))
		return
	if distance <= charge_reach + get_body_radius():
		# A dodging ship makes the bump miss (plan 2026-12-10-dodge); the Zurd still bounces back.
		if not ship.flight_controller.is_dodging():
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
	movement_component.process_fly_to(self, ship.global_position, get_hunting_speed(), delta, _get_ship_carry(ship))


## True when it should give up going for [param ship]: it has lost sight of the ship, or has been at it
## for [member ship_attack_give_up_time].
func _gives_up_on(ship: Node3D, delta: float) -> bool:
	_attack_time += delta
	# A dash loses it too (plan 2026-12-13-dash-loses-zurds).
	var lost := director != null and director.is_ship_lost()
	return lost or _attack_time >= ship_attack_give_up_time or not can_see(ship.global_position)


## Stops a charge or a bounce back; a stopped charge still waits its cooldown.
func _end_charge() -> void:
	if _charging:
		_charge_wait = charge_cooldown
	_charging = false
	_bouncing_back = false


## Its mood follows the director's wanted level (plan 2026-12-12-zurd-wanted-level): Hostile from level
## 1, calm at 0. A Pursuit Zurd is always Hostile. Not while it's on its way out. Without a director it
## keeps what [method set_hostile] set.
func _update_hostility() -> void:
	if is_driven_off():
		return
	if is_pursuit():
		if not is_hostile:
			set_hostile(true)
		return
	if director:
		var hostile := director.get_threat_level() > 0
		if hostile != is_hostile:
			set_hostile(hostile)


## Calms it at once: the wanted level is back at 0, or a cloud's blast reset it. A Pursuit Zurd stays
## Hostile until it leaves.
func calm_down() -> void:
	if is_driven_off() or is_pursuit():
		return
	set_hostile(false)


## Once latching is unlocked, a Zurd whose role has a [member ZurdRole.ship_over_food_chance] rolls it
## every [member ship_attack_roll_interval] (plan 2026-12-14-more-latches). A win skips food for that
## long and rolls a ship attack at once; an attack it starts keeps food skipped until it ends. Never
## mid-bite, and only while the ship is in sight and the director allows another attacker.
func _update_food_skip(delta: float) -> void:
	_skip_food_left = maxf(_skip_food_left - delta, 0.0)
	if _skip_food_left > 0.0 and (_ship_attack or _charging):
		_skip_food_left = maxf(_skip_food_left, delta + 0.001)
		return
	_skip_roll_left -= delta
	if _skip_roll_left > 0.0:
		return
	_skip_roll_left = ship_attack_roll_interval
	if _may_skip_food() and randf() < role.ship_over_food_chance:
		_skip_food_left = ship_attack_roll_interval
		_ship_roll_left = 0.0


func _may_skip_food() -> bool:
	if not is_hostile or role == null or role.ship_over_food_chance <= 0.0:
		return false
	if director == null or director.threat == null or not director.threat.can_latch() or not director.may_attack_ship():
		return false
	if mouth_component.is_eating() or ObjectTracker.is_trackable(_caught) or _stealing:
		return false
	var ship := _get_ship()
	return ship != null and can_see(ship.global_position)


## The target to go after now, claimed so no other Zurd goes after it too. An object thrown to it
## comes first. Hostile, the nearest object it sees, loose or in a sculpture; calm, the nearest loose
## object it sees that has been loose a while.
func _choose_target() -> Node3D:
	if ObjectTracker.is_trackable(_caught):
		return _caught
	_caught = null
	# Skipping food for the ship (plan 2026-12-14-more-latches): nothing to eat, so it may attack.
	if _skip_food_left > 0.0:
		if director:
			director.release(self)
		return null
	# Each new meal rolls whether it goes for a large object first, kept until that target is gone.
	if not ObjectTracker.is_trackable(_target):
		_prefers_large = randf() < large_first_chance
	var is_free := func(obj: Node3D) -> bool: return director == null or not director.is_claimed_by_other(obj, self)
	var target: Node3D
	if is_hostile:
		target = sight_component.find_target(global_position, is_free, _prefers_large)
	else:
		var appealing := func(obj: Node3D) -> bool: return is_free.call(obj) and wants_to_eat(obj)
		target = sight_component.find_loose_target(global_position, appealing, _prefers_large)
	if director:
		if target:
			director.claim(self, target)
		else:
			director.release(self)
	return target


## With nothing to eat: a Shadow keeps to its spot by the ship (moving along with the ship, and
## swooping back when it has been out of view), a Grazer wanders around its pack's middle, a Pursuit
## Zurd sweeps across the view.
func _process_home(delta: float) -> void:
	var home := role.home if role else ZurdRole.Home.PACK
	var travel := (role.travel_speed if role else 0.0) * get_speed_factor()
	if home == ZurdRole.Home.SHIP or home == ZurdRole.Home.PURSUIT:
		# The ship is lost after a dash: it wanders where it was, at its own pace, not carried along
		# (plan 2026-12-13-dash-loses-zurds).
		if _lost_at.is_finite():
			movement_component.process_wander(self, _lost_at, role.home_radius, delta, travel)
			return
		_update_cruise(delta)
	match home:
		ZurdRole.Home.SHIP:
			var spot := get_ship_spot()
			var carry := _get_ship_flat_velocity()
			if _searching:
				if global_position.distance_to(spot) > role.home_radius:
					movement_component.process_fly_to(self, spot, _get_search_speed(), delta, carry)
					return
				_searching = false
				_swooping = false
				_out_of_view_time = 0.0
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
		# Searching its way back after losing the ship, it's slower (plan 2026-12-13-dash-loses-zurds).
		movement_component.process_fly_to(self, spot, minf(travel, _get_search_speed()) if _searching else travel, delta)
		return
	_searching = false
	movement_component.process_wander(self, spot, role.home_radius, delta, travel, _get_ship_flat_velocity())


## The ship's velocity across the map, without its rising or sinking, and without its dash.
func _get_ship_flat_velocity() -> Vector3:
	var ship := _get_ship() as CharacterBody3D
	if ship == null:
		return Vector3.ZERO
	var carry := _get_ship_carry(ship)
	return Vector3(carry.x, 0.0, carry.z)


## How fast [param ship] moves, for a Zurd moving along with it: its velocity without its dash, so a
## dash leaves every Zurd behind (2026-12-12 playtest).
func _get_ship_carry(ship: Node3D) -> Vector3:
	var player := ship as PlayerShip
	if player:
		return player.flight_controller.get_velocity_without_dash()
	var body := ship as CharacterBody3D
	return body.velocity if body else Vector3.ZERO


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
	# A lost ship isn't swooped back to (plan 2026-12-13-dash-loses-zurds).
	if _lost_at.is_finite():
		_out_of_view_time = 0.0
		_swooping = false
		return
	if _is_in_view():
		_out_of_view_time = 0.0
		_swooping = false
		return
	_out_of_view_time += delta
	if _out_of_view_time >= view_lost_time:
		_swooping = true


## True for a Zurd whose home is the ship: a Shadow or a Pursuit Zurd.
func follows_ship() -> bool:
	return role != null and (role.home == ZurdRole.Home.SHIP or role.home == ZurdRole.Home.PURSUIT)


## True while it has lost the ship after a dash and wanders where it was (plan
## 2026-12-13-dash-loses-zurds).
func is_ship_lost() -> bool:
	return _lost_at.is_finite()


## True on its way back to its spot by the ship after losing it, at the searching speed.
func is_searching() -> bool:
	return _searching


## A Shadow or Pursuit Zurd loses the ship while the director says it's lost, keeping the spot it was
## at; when the ship is found again it starts searching its way back.
func _update_lost() -> void:
	var lost := director != null and director.is_ship_lost() and follows_ship()
	if lost:
		if not _lost_at.is_finite():
			_lost_at = global_position
		_searching = false
	elif _lost_at.is_finite():
		_lost_at = Vector3.INF
		_searching = true


## The speed it searches its way back to the ship at (scaled for its size).
func _get_search_speed() -> float:
	var speed := director.lost_return_speed if director else 40.0
	return speed * get_speed_factor()


## True when the players can see it: inside the current camera's view. Without a camera it counts as
## seen. (With the three-wall rig, any wall's camera will count.)
func _is_in_view() -> bool:
	var camera := get_viewport().get_camera_3d()
	return camera == null or camera.is_position_in_frustum(global_position)


func _stun(push: Vector3) -> void:
	_hopping = false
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
	if hostile == is_hostile:
		return
	# Calming lets go of the ship too (plan 2026-12-12-zurd-wanted-level), and drops a Hostile target:
	# it picks again by the calm rules.
	if not hostile:
		_end_ship_attack()
		_end_charge()
		if _target != null and _target != _caught:
			_target = null
			if director:
				director.release(self)
			mouth_component.cancel_eating()
			mouth_component.set_target(null)
	is_hostile = hostile
	_look_timer = 0.0
	_update_look()
	EventBus.zurd_state_changed.emit(self, hostile)


## Decides whether a leaving Pursuit Zurd climbs or dives, and how steeply.
func _roll_retreat_tilt() -> void:
	_retreat_tilt = randf_range(retreat_climb.x, retreat_climb.y) * (1.0 if randf() < 0.5 else -1.0)


func _get_ship() -> Node3D:
	return get_tree().get_first_node_in_group(PlayerShip.GROUP) as Node3D


## Every bite it takes grows it.
func _on_object_eaten(actor: Node3D, _obj: Node3D, _mass: SculptureMass) -> void:
	if actor != self:
		return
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


## Its speeds fall from size [param old] to [member size], and its parts scale with it ([method _apply_body_scale]).
func _apply_size(old: float) -> void:
	var speed_ratio := pow(size / old, -size_slowdown)
	if movement_component:
		movement_component.wander_speed *= speed_ratio
		movement_component.hunting_speed *= speed_ratio
		movement_component.feeding_speed *= speed_ratio
		movement_component.retreat_speed *= speed_ratio
	_apply_body_scale(old * _deflation)


## The size it shows: [member size], times Deflation's shrink while that runs (plan
## 2026-12-15-first-zurd-augments). Its mesh and shapes are this big.
func get_shown_size() -> float:
	return size * _deflation


## Scales its parts from shown size [param old_shown] to [method get_shown_size], and the distances it
## keeps with them.
func _apply_body_scale(old_shown: float) -> void:
	var shown := get_shown_size()
	var ratio := shown / maxf(old_shown, 0.001)
	for shape_node in _base_radii:
		(shape_node.shape as SphereShape3D).radius = _base_radii[shape_node] * shown
	for node in _base_positions:
		node.position = _base_positions[node] * shown
	if body_mesh:
		body_mesh.scale = _base_mesh_scale * shown * get_squash_scale()
	if movement_component:
		movement_component.ground_clearance *= ratio
		movement_component.avoidance_distance *= ratio
		movement_component.bob_height *= ratio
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


## The colour its behaviour shows, the first that applies: stunned or dazed (flashing), leaving or
## drifting, latched (pulsing red), Hostile (red), calm and eating, calm (transparent).
func get_look_color() -> Color:
	if is_stuck() and _stun_left <= 0.0:
		return stuck_color
	if _stun_left > 0.0 or (_expelled and _expel_knock_left > 0.0):
		var flash := 0.5 + 0.5 * cos(TAU * stun_flash_rate * _time)
		return Color(stunned_color, stunned_color.a * flash)
	if is_driven_off():
		return driven_off_color
	if _latched:
		var pulse := 0.5 + 0.5 * cos(TAU * latch_pulse_rate * _time)
		return Color(hostile_color, clampf(hostile_color.a * lerpf(0.4, 1.5, pulse), 0.0, 1.0))
	if is_hostile:
		return hostile_color
	if _target != null:
		return eating_color
	return Color(eating_color, 0.0)


func _make_tint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


## The head's detail for its wounds: [member wound_lods] at the swats taken, at its last value once
## dispatched.
func _update_wounds() -> void:
	if body_mesh == null or wound_lods.is_empty():
		return
	if _whole_head == null:
		_whole_head = body_mesh.mesh as ArrayMesh
		if _whole_head == null:
			return
	var step := wound_lods.size() - 1 if _dispatched else mini(swats, wound_lods.size() - 1)
	body_mesh.mesh = get_wounded_head(_whole_head, wound_lods[step])


## [param mesh] at its [param lod]-th generated level of detail, as a plain mesh with no LODs of its own
## (so distance doesn't change it), built once and shared by every Zurd. 0, or a mesh with no LODs,
## gives [param mesh] itself; a level past its LODs gives its coarsest.
static func get_wounded_head(mesh: ArrayMesh, lod: int) -> ArrayMesh:
	if mesh == null or lod <= 0:
		return mesh
	var key := "%d:%d" % [mesh.get_instance_id(), lod]
	if _wounded_heads.has(key):
		return _wounded_heads[key]
	var surfaces: Array = mesh.get(&"_surfaces")
	var built: Array = []
	var any_lods := false
	for surface: Dictionary in surfaces:
		var copy := surface.duplicate()
		var lods: Array = surface.get("lods", [])
		# Stored as pairs: a screen-size threshold, then that level's index bytes.
		var levels := lods.size() / 2
		var index_count: int = surface.get("index_count", 0)
		var index_data: PackedByteArray = surface.get("index_data", PackedByteArray())
		if levels > 0 and index_count > 0:
			any_lods = true
			var lod_data: PackedByteArray = lods[mini(lod, levels) * 2 - 1]
			var index_bytes := index_data.size() / index_count
			copy["index_data"] = lod_data
			copy["index_count"] = lod_data.size() / index_bytes
		copy["lods"] = []
		built.append(copy)
	if not any_lods:
		push_warning("Zurd: the head mesh has no LODs, so wounds can't cost it detail")
		_wounded_heads[key] = mesh
		return mesh
	var wounded := ArrayMesh.new()
	wounded.set(&"_surfaces", built)
	wounded.resource_name = "%s_wound_%d" % [mesh.resource_name, lod]
	_wounded_heads[key] = wounded
	return wounded


## The number of triangles in [param mesh] (for the tests).
static func count_triangles(mesh: Mesh) -> int:
	var count := 0
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		count += indices.size() / 3 if not indices.is_empty() else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return count


func _update_health_bar() -> void:
	if health_label:
		health_label.text = "■".repeat(swats) + "□".repeat(maxi(dispatch_swats - swats, 0))


## Only a fast object counts as thrown to it: food the Zurd flies into is slow.
func _on_hit_area_body_entered(body: Node3D) -> void:
	var obj := body as RigidBody3D
	if obj == null or obj is SculptureMass or not ObjectTracker.is_trackable(obj):
		return
	# Any touch of a sticky object sticks it, however slow (Fly Paper).
	if FlyPaper.is_sticky(obj):
		_on_touched_sticky(obj)
		return
	if obj.linear_velocity.length() >= object_hit_speed:
		catch_object(obj)


# ==============================================================================
# ZURD AUGMENTS (plan 2026-12-15-first-zurd-augments)
# ==============================================================================

## True while Deflation runs: it's small, slow, eats slowly and one swat dispatches it.
func is_deflated() -> bool:
	return ZurdAugments.is_on(Toolbox.DEFLATION)


## Deflation's shrink now: 1 none, [member deflate_scale] fully deflated (tests).
func get_deflation() -> float:
	return _deflation


## Eases its shrink toward Deflation's (or back), slows its movement and makes a latched one let go. A
## Zurd on its way out keeps the size it has.
func _update_deflation(delta: float) -> void:
	if _expelled:
		if movement_component:
			movement_component.speed_scale = 1.0
		return
	var deflated := is_deflated()
	var target := deflate_scale if deflated else 1.0
	if not is_equal_approx(_deflation, target):
		var old_shown := get_shown_size()
		var rate := absf(1.0 - deflate_scale) / maxf(deflate_time, 0.01)
		_deflation = move_toward(_deflation, target, rate * delta)
		_apply_body_scale(old_shown)
	if movement_component:
		movement_component.speed_scale = deflate_speed_scale if deflated else 1.0
	if deflated and _latched:
		_end_ship_attack()


## True while Grounded Zurd has it: falling, bouncing and hopping. A latched Zurd stays latched until
## shaken or swatted off, then falls too.
func is_grounded_now() -> bool:
	return ZurdAugments.is_on(Toolbox.GROUNDED_ZURD) and not _latched


## True while it's on the ground (not in the air) during Grounded Zurd (tests).
func is_on_ground() -> bool:
	return _grounded and _on_ground


func _start_grounded() -> void:
	_grounded = true
	_on_ground = false
	_hopping = false
	_landed = false
	_hop_left = randf() * hop_interval
	_ship_attack = false
	_charging = false
	_bouncing_back = false
	_stealing = false
	_swooping = false


## Grounded Zurd is over: it flies again and goes back to what it was doing.
func _end_grounded() -> void:
	_grounded = false
	_on_ground = false
	_look_timer = 0.0


## Falls, bounces off anything solid and, once on the ground, hops toward food within reach (or about),
## eating what it reaches. A swat stuns it and knocks it bouncing.
func _process_grounded(delta: float) -> void:
	if not _grounded:
		_start_grounded()
	_stun_left = maxf(_stun_left - delta, 0.0)
	_look_timer -= delta
	if _look_timer <= 0.0 or not ObjectTracker.is_trackable(_target):
		_look_timer = sight_component.look_interval
		_target = _choose_target()
		if _target and _target.global_position.y - global_position.y > hop_reach:
			if director:
				director.release(self)
			_target = null
	var eat_speed := mouth_component.eat_duration / maxf(passive_eat_time, 0.01)
	if is_hostile:
		eat_speed = get_hostile_eat_speed()
	eat_speed /= get_toughness(_target)
	if is_deflated():
		eat_speed *= deflate_eat_scale
	mouth_component.set_target(_target, eat_speed)
	if mouth_component.is_eating():
		# It holds still while it bites, then drops again.
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-10.0 * delta))
		return
	velocity.y -= grounded_gravity * delta
	# The wait for the next hop runs from its first touch of the ground, through its bounces; it hops
	# from the ground.
	if _landed and _stun_left <= 0.0:
		_hop_left -= delta
		if _hop_left <= 0.0 and _on_ground:
			_hop()
	var collision := move_and_collide(velocity * delta)
	_on_ground = false
	if collision:
		var normal := collision.get_normal()
		var into := velocity.dot(normal)
		if into < 0.0:
			var along := velocity - normal * into
			# Every landing bounces (a hop's less than a fall's), until a bounce is too small to leave the ground.
			var keep := hop_bounce if _hopping else grounded_bounce
			var bounce := keep if -into > grounded_rest_speed else 0.0
			velocity = along * grounded_friction - normal * into * bounce
			if normal.y > 0.6:
				_squash_hit(-into)
		if normal.y > 0.6:
			_on_ground = true
			_landed = true
	if not _on_ground and velocity.length() > 1.0:
		# Tumbles as it flies, like a ball.
		_tumble_axis = velocity.cross(Vector3.UP).normalized() if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT
		global_rotate(_tumble_axis, -velocity.length() * 0.05 * delta)


## A hop: up [member hop_height] (higher to reach food above, up to [member hop_reach]), toward its food or
## somewhere about.
func _hop() -> void:
	_hop_left = hop_interval
	_hopping = true
	_landed = false
	_squash = -hop_stretch
	_squash_speed = 0.0
	var direction := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var height := hop_height
	if ObjectTracker.is_trackable(_target):
		var to_target := _target.global_position - global_position
		height = clampf(to_target.y + 1.0, hop_height, hop_reach)
		to_target.y = 0.0
		if to_target.length_squared() > 0.01:
			direction = to_target.normalized()
	velocity = direction * hop_speed + Vector3.UP * sqrt(2.0 * grounded_gravity * height)


## True while it's stuck to a sticky object (Fly Paper).
func is_stuck() -> bool:
	return _stuck_to != null


## The sticky object it's stuck to, or null.
func get_stuck_to() -> Node3D:
	return _stuck_to


## True once Fly Paper ended with it still stuck: the director counts it as gone (it isn't in
## [method ZurdDirector.get_zurds]) and sends a replacement.
func is_trapped() -> bool:
	return _trapped


## Sticks it to [param obj], a sticky object (Fly Paper): it drops everything, stops where it is, and rides
## along with the object from now on. Only a dispatch frees it. Does nothing on its way out, latched onto
## the ship or already stuck.
func stick_to(obj: Node3D) -> void:
	if is_stuck() or _expelled or _latched or not is_instance_valid(obj):
		return
	_drop_target()
	_caught = null
	_stealing = false
	_ship_attack = false
	_charging = false
	_bouncing_back = false
	_swooping = false
	mouth_component.set_target(null)
	if director:
		director.release(self)
	velocity = Vector3.ZERO
	_stuck_to = obj
	_stuck_dirty = true
	_set_stuck_exception()
	FlyPaper.add_stuck(obj, self)
	EventBus.zurd_stuck.emit(self, obj)


## Its object became [param obj] (fused into a sculpture, broken off, combined): it stays where it is,
## now on the new one.
func restick(obj: Node3D) -> void:
	if not is_stuck() or not is_instance_valid(obj):
		return
	_stuck_to = obj
	_stuck_dirty = true
	_set_stuck_exception()


## Fly Paper ended with it still stuck: trapped for good, until it's dispatched.
func trap() -> void:
	if _trapped or not is_stuck():
		return
	_trapped = true
	if director:
		director.on_trapped(self)


## Lets go of its object (it was dispatched).
func _unstick() -> void:
	if not is_stuck():
		return
	var obj := _stuck_to
	_stuck_to = null
	_clear_stuck_exception()
	FlyPaper.remove_stuck(obj, self)


## Rides along with its object, held where it stuck. A swat stuns it where it is; a cloud dispatches it.
func _process_stuck(delta: float) -> void:
	var obj := _stuck_to
	if not is_instance_valid(obj) or not obj.is_inside_tree():
		# Its object is gone from the world: it's free again.
		_unstick()
		return
	if obj is MassPiece and is_instance_valid((obj as MassPiece).mass) and (obj as MassPiece).mass.is_cloud:
		dispatch(global_position - obj.global_position)
		EventBus.zurd_dispatched.emit(self)
		return
	var anchor := obj.global_transform.orthonormalized()
	if _stuck_dirty:
		_stuck_offset = anchor.affine_inverse() * global_transform
		_stuck_dirty = false
	global_transform = anchor * _stuck_offset
	velocity = Vector3.ZERO
	_stun_left = maxf(_stun_left - delta, 0.0)
	mouth_component.set_target(null)


## Ignores collisions with its object's body (the object, or its whole sculpture), so it doesn't push it.
func _set_stuck_exception() -> void:
	var body: PhysicsBody3D = null
	if _stuck_to is MassPiece:
		body = (_stuck_to as MassPiece).mass
	elif _stuck_to is PhysicsBody3D:
		body = _stuck_to as PhysicsBody3D
	if body == _stuck_body:
		return
	_clear_stuck_exception()
	_stuck_body = body
	if is_instance_valid(body):
		add_collision_exception_with(body)


func _clear_stuck_exception() -> void:
	if is_instance_valid(_stuck_body):
		remove_collision_exception_with(_stuck_body)
	_stuck_body = null


## Its mouth or body touched a sticky object: while Fly Paper runs it's stuck to it; once it's over, the
## leftover sticky objects just can't be eaten, so it looks for other food.
func _on_touched_sticky(obj: Node3D) -> void:
	if ZurdAugments.is_on(Toolbox.FLY_PAPER):
		stick_to(obj)
	elif _target == obj:
		_drop_target()
		_look_timer = 0.0


## A landing at [param speed] (m/s into the ground) squashes it, harder for a harder landing.
func _squash_hit(speed: float) -> void:
	if speed < 1.0:
		return
	_squash = maxf(_squash, land_squash * clampf(speed / 15.0, 0.2, 1.0))
	_squash_speed = 0.0


## Its squash and stretch (Grounded Zurd; plan 2026-12-15-augment-tuning): a damped spring toward a gentle
## wobble on the ground, toward round in the air and once Grounded Zurd is over. Moves its mesh only.
func _update_squash(delta: float) -> void:
	var target := 0.0
	if _grounded and _on_ground:
		target = idle_wobble * sin(Time.get_ticks_msec() * 0.001 * idle_wobble_rate * TAU + _wobble_phase)
	if not _grounded and is_zero_approx(_squash) and is_zero_approx(_squash_speed):
		return
	var omega := squash_spring * TAU
	_squash_speed += (-omega * omega * (_squash - target) - 2.0 * squash_damping * omega * _squash_speed) * delta
	_squash += _squash_speed * delta
	_squash = clampf(_squash, -0.9, 0.9)
	if not _grounded and absf(_squash) < 0.001 and absf(_squash_speed) < 0.01:
		_squash = 0.0
		_squash_speed = 0.0
	if body_mesh:
		body_mesh.scale = _base_mesh_scale * get_shown_size() * get_squash_scale()


## Its mesh's squash and stretch: shorter and wider while squashed, taller and thinner while stretched.
func get_squash_scale() -> Vector3:
	var wide := 1.0 + _squash * 0.5
	return Vector3(wide, 1.0 - _squash, wide)
