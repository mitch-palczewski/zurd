class_name ZurdDirector
extends Node

## Runs the Zurds as a cast (Zurd Core Design Doc §12). It spawns them by role when the world starts:
## Shadows around the ship and Grazers in packs spread over the map. It moves the packs: each pack's
## middle roams the grazing disc, heads for loose objects it smells and keeps away from the other
## packs, and its Grazers wander around it, eating what they find. It keeps one Zurd per target.
## It keeps the world's Threat Level ([ZurdThreat]), the wanted level: every Zurd's mood (calm at 0,
## Hostile from 1; plan 2026-12-12-zurd-wanted-level) and what Hostile Zurds may do. It sends waves of
## Pursuit Zurds, which spawn near the ship out of the camera's view and leave when the level falls. When a cloud forms, its blast
## knocks the Zurds near the ship away. A dispatched Grazer or Shadow is replaced after
## [member respawn_delay], near the ship and out of view, and the cast grows with the clouds made
## (plan 2026-12-05-dispatch-and-respawn). One per world, in GameSystems. Every Zurd in the
## [constant Zurd.GROUP] group is directed, whoever spawned it.

## The sunflower spiral's turn between points, so they spread evenly over the disc.
const GOLDEN_ANGLE := PI * (3.0 - sqrt(5.0))
## How often (seconds) the packs sniff for loose objects and check the ground under them.
const PACK_SNIFF_INTERVAL := 0.5
## Seconds a roaming pack heads for one spot before it picks another.
const PACK_ROAM_TIME := 90.0
## How close to its spot a lured pack's middle counts as arrived.
const LURE_ARRIVE_SLACK := 20.0


## A pack of Grazers (Zurd Core Design Doc §12.7). Its middle roams; its members wander around it.
class GrazerPack:
	## Its middle (world), kept above the ground.
	var center: Vector3
	## The height it roams at, which drifts around its starting height; it rises or sinks to food it
	## smells.
	var height: float
	var base_height: float
	## The height it's drifting to, and the seconds until it picks another.
	var height_goal: float
	var height_left: float = 0.0
	## Where it's heading: the loose object it smells, else a spot it roams to.
	var goal: Vector3
	var has_goal: bool = false
	var smells_food: bool = false
	## Seconds before a roaming pack picks a new spot.
	var roam_left: float = 0.0
	## The neighbour pack: it roams around the ship instead of the disc, and catches up when left
	## behind (plan 2026-11-24-never-alone-grazers).
	var follows_ship: bool = false
	## The sculpture luring it (plan 2026-12-13-sculpture-lure), or null; the speed it travels there at, and
	## whether it has arrived.
	var lure: SculptureMass
	var lure_speed: float = 0.0
	var lure_arrived: bool = false


@export var zurd_scene: PackedScene

@export_group("Cast")
@export var shadow_role: ZurdRole = preload("res://data/zurd_roles/shadow.tres")
@export var grazer_role: ZurdRole = preload("res://data/zurd_roles/grazer.tres")
@export var shadow_count: int = 3
@export var grazer_count: int = 15
## Spawns the cast when the world starts. Tests turn it off and spawn their own Zurds.
@export var spawn_at_start: bool = true
## The cast grows with the clouds made, the way the cloud threshold does (plan
## 2026-12-05-dispatch-and-respawn): the Grazers are multiplied by 1 plus this per cloud (0.12 matches
## +3 parts on a threshold of 25), up to [member cast_growth_max] times the starting Grazers. 0 keeps
## the cast fixed. The new Grazers come when the calm after the cloud's blast ends.
@export var cast_growth_per_cloud: float = 0.0
@export var cast_growth_max: float = 2.0
## Once the cast's Grazers average more than this per pack, a new pack starts on the disc, out of view.
@export var max_pack_size: int = 5

@export_group("Dispatch and Respawn")
## Seconds after a Grazer or Shadow is dispatched (its last swat) before a replacement spawns, near the
## ship ([member pursuit_spawn_distance]) and never in the camera's view. Pursuit Zurds aren't
## replaced: the Threat's waves send them.
@export var respawn_delay: float = 45.0
## Respawned and returning Grazers join the neighbour pack until it has this many; then the nearest
## other pack.
@export var neighbour_pack_cap: int = 6

@export_group("Grazing")
## Middle (world X, Z) of the disc the Grazer packs roam.
@export var grazing_center: Vector2 = Vector2.ZERO
@export var grazing_radius: float = 1500.0
## Packs hover about the ship's starting height, give or take this.
@export var grazing_height_spread: float = 30.0
## Packs the Grazers are shared out between. Fixed: packs don't merge or split.
@export var pack_count: int = 3
## How far around its pack's middle a Grazer wanders.
@export var pack_radius: float = 60.0
## A pack smells loose objects this far from its middle and heads for the nearest. With none, it roams
## to a spot within this distance.
@export var pack_scent: float = 600.0
## Speed a pack's middle moves at.
@export var pack_speed: float = 8.0
## Packs keep about this far apart, so the map stays covered.
@export var pack_spacing: float = 400.0
## A roaming pack drifts up and down this far around its starting height.
@export var pack_height_drift: float = 45.0
## Speed of that drift (metres per second).
@export var pack_height_speed: float = 3.0
## Seconds between picking a new height to drift to (min, max).
@export var pack_height_interval: Vector2 = Vector2(8.0, 20.0)

@export_group("Danger Floor")
## The wanted level never drains below a floor that rises with the clouds made (plan
## 2026-12-14-difficulty-floor): the floor is how many of these cloud counts [member clouds_made] has
## reached, so 2 clouds keep it at 1, 4 at 2 and 6 at 3. A cloud's blast still drops the level to 0 for
## the calm after it; the floor comes back once the calm ends. Empty keeps no floor.
@export var threat_floor_clouds: PackedInt32Array = [2, 4, 6]

@export_group("Sculpture Lure")
## A sculpture far enough to a cloud (its cloud progress, [method get_lure_start]) lures the nearest free
## Grazer pack, however far: the neighbour pack and packs already lured stay put (plan
## 2026-12-13-sculpture-lure). The lure ramps up with the clouds made (plan 2026-12-13-gentler-lure-ramp):
## stage i starts once [member clouds_made] reaches [member lure_stage_clouds][i], and sets when a
## sculpture lures, how soon its pack arrives, and the score its arrival adds to the wanted level.
@export var lure_stage_clouds: PackedInt32Array = [0, 2, 4]
## Lure starts creep earlier with each stage (plan 2026-12-14-scent; were 0.8, 0.65, 0.5), so a pack heads
## for the first sculpture while it is being built.
@export var lure_start_stages: PackedFloat32Array = [0.4, 0.35, 0.3]
@export var lure_arrive_time_stages: PackedFloat32Array = [25.0, 18.0, 12.0]
@export var lure_arrival_score_stages: PackedFloat32Array = [4.0, 7.0, 12.0]
## A lured pack travels at its distance ÷ the stage's arrival time, never slower than this.
@export var lure_speed: float = 10.0
## A lured pack's middle stops this far short of the sculpture.
@export var lure_standoff: float = 60.0

@export_group("Calm Patrol")
## While the world is calm (Threat 0, no Zurd Hostile; plan 2026-11-28-strafe-and-calm-patrol), packs
## roam anywhere on the grazing disc at this speed and smell loose objects this far away.
@export var patrol_pack_speed: float = 12.0
@export var patrol_scent: float = 1200.0

@export_group("Spawning")
## Least height above the ground (Environment layer) where Zurds start.
@export var spawn_ground_clearance: float = 10.0

@export_group("Threat and Pursuit")
@export var pursuit_role: ZurdRole = preload("res://data/zurd_roles/pursuit.tres")
## Runs the Threat Level in worlds that spawn their cast at start. Tests call [method start_threat].
@export var threat_enabled: bool = true
## How far from the ship a Pursuit Zurd spawns (min, max).
@export var pursuit_spawn_distance: Vector2 = Vector2(120.0, 250.0)
## Its spawn height above the ship (min, max).
@export var pursuit_spawn_height: Vector2 = Vector2(-10.0, 30.0)
## A spawn spot must be at least this far outside the camera's view, so no part of the Zurd shows.
@export var pursuit_view_margin: float = 15.0
## Radius that must be clear of the ground and scenery at a spawn spot.
@export var pursuit_spawn_clearance: float = 12.0
## Spots tried per spawn before it gives up until the next try.
@export var pursuit_spawn_attempts: int = 16
## Seconds from the level rising to the next wave, at most.
@export var pursuit_first_wave_delay: float = 2.0
## Seconds before trying again when a wave found no safe spot.
@export var pursuit_retry_time: float = 1.0
## Seconds after a Pursuit Zurd is dispatched before the next wave may come, whatever the wave clock
## or a rising level says (plan 2026-12-07-slower-pursuit-refills). Each dispatch restarts it.
@export var pursuit_dispatch_wait: float = 18.0
## How far from the ship a leaving Pursuit Zurd must be, out of view, before it despawns.
@export var pursuit_leave_distance: float = 400.0

@export_group("Cloud Blast")
## A new cloud knocks the Zurds near the ship away and resets the Threat Level (plans
## 2026-11-23-cloud-blast, 2026-11-24-gentle-cloud-blast). Zurds within this distance of the ship are
## blasted; those farther away are left alone.
@export var blast_radius: float = 300.0
## Seconds with no new threats after a blast (30 until the 2026-12-06 playtest: the world went quiet too long).
## A world that spawns its cast at start then tops it up.
@export var blast_calm_time: float = 10.0
## Seconds after a blast before missing Grazers start to return during the calm (plan
## 2026-11-24-never-alone-grazers), near the ship ([member pursuit_spawn_distance]) and out of view,
## joining the neighbour pack (plan 2026-12-05-dispatch-and-respawn). Calm Grazers ride out the blast;
## the others leave.
@export var grazer_return_delay: float = 5.0
## Seconds between returning Grazers, and between returning Shadows.
@export var grazer_return_interval: float = 2.0
## Seconds after a blast before missing Shadows start to return during the calm, near the ship and out
## of view, each flying to its spot (plan 2026-12-06-shorter-blast-calm).
@export var shadow_return_delay: float = 5.0
## How far from the ship (min, max) the neighbour pack appears when it catches up.
@export var grazer_return_distance: Vector2 = Vector2(200.0, 350.0)

@export_group("Neighbour Pack")
## One pack grazes around the ship wherever it goes, so the players are never alone (plan
## 2026-11-24-never-alone-grazers): the pack nearest the ship when the cast spawns. Retired (off) since
## plan 2026-12-13-retire-neighbour-pack: the sculpture lure brings packs to the players instead, and
## the Shadows keep them company. The code stays, so it can be turned back on.
@export var neighbour_pack_enabled: bool = false
## How far from the ship (min, max) the neighbour pack picks its roam spots.
@export var neighbour_range: Vector2 = Vector2(150.0, 400.0)
## Left this far behind, with none of its members in view or busy, the neighbour pack moves to a
## spot just out of view, [member grazer_return_distance] from the ship.
@export var neighbour_catch_up_distance: float = 600.0

@export_group("Feeding")
## The most Zurds chewing on one object grown from copies of one asset at once, one per copy it has left
## (plan 2026-12-12-shrink-while-chewed). A single object takes one Zurd.
@export var max_chewers: int = 3

@export_group("Losing the Ship")
## A dash loses the Zurds that follow the ship (Shadows, Pursuit Zurds) for this many seconds after it
## ends (plan 2026-12-13-dash-loses-zurds): they wander where they were left, give up attacks on the
## ship, and nothing spawns near it meanwhile. Chained dashes keep it going.
@export var dash_lose_time: float = 12.0
## When the ship is found again, Shadows and Pursuit Zurds head back to their spots by it at this speed
## (m/s, before their size's slowdown) instead of swooping, so the players see them coming.
@export var lost_return_speed: float = 40.0

@export_group("Thieves")
## A Hostile Zurd this close to the ship may steal a launch (plan 2026-11-28-tougher-zurds-variants,
## Blend 1), from the wanted level that unlocks stealing (2): the nearest one always does.
@export var steal_reach: float = 150.0

@export_group("Dispatch rewards")
## Every this many Zurds dispatched (their last swat), the ship's stamina meter holds
## [member dispatch_reward_stamina] more (plan 2026-12-12-dispatch-stamina-reward), up to
## [member dispatch_reward_until] dispatched.
@export var dispatch_reward_every: int = 10
@export var dispatch_reward_stamina: float = 10.0
@export var dispatch_reward_until: int = 50

@export_group("Testing")
## Shows the testing HUD (the Zurds nearest the ship and their anger), for playtests.
@export var show_testing_hud: bool = true
@export var testing_hud_scene: PackedScene

## The difficulty this world runs at (plan 2026-12-01-difficulty-setting): taken from the `Difficulty`
## autoload when the world starts, so a running world keeps it. Tests call [method set_difficulty].
var difficulty: DifficultyLevel

var _rng := RandomNumberGenerator.new()
## Who is going after what: target (a loose object or a sculpture's piece) -> the Zurds that claimed
## it (several share a grown object; plan 2026-12-12-shrink-while-chewed). Untyped, because a target
## may have been freed.
var _claims: Dictionary = {}
## The Zurds latched onto the ship -> the slot each holds (0 the middle of the view, 1 and on its edges).
## Untyped keys: one may have been freed.
var _latch_slots: Dictionary = {}
var _packs: Array[GrazerPack] = []
var _sniff_timer: float = 0.0
## Clouds formed in this world so far, for the testing HUD.
var clouds_made: int = 0
## Zurds dispatched in this world so far (every role), for the stamina rewards and the testing HUD.
var zurds_dispatched: int = 0
## Seconds left until the followers find the ship again ([member dash_lose_time]), and the ship's dash
## count last seen.
var _lost_left: float = 0.0
var _seen_dash_count: int = 0
## The Threat Level; null until [method start_threat].
var threat: ZurdThreat
var _reported_threat: int = 0
var _wave_left: float = 0.0
## Seconds until a wave may come after a Pursuit Zurd was dispatched ([member pursuit_dispatch_wait]).
var _dispatch_wait_left: float = 0.0
var _spawn_check_shape: SphereShape3D
## Seconds left of the calm after a cloud's blast, and until the next Grazer returns during it.
var _calm_left: float = 0.0
var _grazer_return_left: float = 0.0
var _shadow_return_left: float = 0.0
## Replacements on their way for dispatched Zurds: each {"role": ZurdRole, "left": seconds}.
var _respawns: Array[Dictionary] = []


func _ready() -> void:
	_rng.randomize()
	if difficulty == null:
		difficulty = Difficulty.get_settings()
	EventBus.object_launched.connect(_on_object_launched)
	EventBus.cloud_formed.connect(_on_cloud_formed)
	EventBus.zurd_dispatched.connect(_on_zurd_dispatched)
	EventBus.launched_object_joined.connect(_on_launched_object_joined)
	if show_testing_hud and testing_hud_scene:
		add_child(testing_hud_scene.instantiate())
	if spawn_at_start and threat_enabled:
		start_threat()
	if spawn_at_start:
		# After the world is ready: it picks up spawn requests in its own _ready, which runs after ours.
		_spawn_cast.call_deferred()


func _physics_process(delta: float) -> void:
	_update_lost(delta)
	_drop_stale_claims()
	_update_packs(delta)
	_update_respawns(delta)
	if _calm_left > 0.0:
		_calm_left -= delta
		_return_missing(delta)
		if _calm_left <= 0.0:
			_end_calm()
		return
	if threat:
		_update_threat(delta)


## True while the Zurds that follow the ship have lost it after a dash (plan
## 2026-12-13-dash-loses-zurds).
func is_ship_lost() -> bool:
	return _lost_left > 0.0


## Seconds until the ship is found again; 0 when it isn't lost.
func get_ship_lost_left() -> float:
	return maxf(_lost_left, 0.0)


## A new dash, and every frame of one, sets the ship lost for [member dash_lose_time] from then, so the
## time counts from the end of the latest dash.
func _update_lost(delta: float) -> void:
	_lost_left = maxf(_lost_left - delta, 0.0)
	var ship := _get_ship() as PlayerShip
	if ship == null or ship.flight_controller == null:
		return
	var flight := ship.flight_controller
	if flight.dash_count != _seen_dash_count or flight.is_dashing():
		_seen_dash_count = flight.dash_count
		_lost_left = dash_lose_time


## A new cloud's blast (plans 2026-11-24-gentle-cloud-blast, 2026-11-24-never-alone-grazers): every
## Zurd within [member blast_radius] of the ship is knocked away, tumbling. Calm Grazers then go back
## to grazing; the rest drift off and despawn gradually out of view. The Threat Level drops to 0, which
## calms every Hostile Zurd left, and no new threats come for [member blast_calm_time], though missing
## Grazers start to return after [member grazer_return_delay]. Distant Zurds, loose objects and
## sculptures are left alone. Missing Shadows return after [member shadow_return_delay]. A blast during
## the calm restarts it.
func cloud_blast() -> void:
	var ship := _get_ship()
	var from := ship.global_position if ship else Vector3.ZERO
	for zurd in get_zurds():
		if zurd.global_position.distance_to(from) > blast_radius:
			continue
		if zurd.role == grazer_role and not zurd.is_hostile:
			zurd.knock_away(from)
		else:
			# Not a dispatch: only the players' own swats, rams and dashes count toward the stamina
			# rewards (plan 2026-12-13-tuning-batch, rolled back after playtesting).
			zurd.expel(from)
	_drop_stale_claims()
	_grazer_return_left = grazer_return_delay
	_shadow_return_left = shadow_return_delay
	if threat:
		threat.reset()
		_wave_left = pursuit_first_wave_delay
		_dispatch_wait_left = 0.0
		if _reported_threat != 0:
			_reported_threat = 0
			EventBus.threat_level_changed.emit(0)
	calm_hostiles()
	_calm_left = maxf(blast_calm_time, 0.001)
	EventBus.cloud_blast.emit(from)


## During the calm, from [member grazer_return_delay] after the blast, one missing Grazer every
## [member grazer_return_interval] returns near the ship, out of view, and joins the neighbour pack
## (or the nearest pack once that's full). Grazers already waiting to respawn count as on their way.
## Missing Shadows return the same way from [member shadow_return_delay] after it.
func _return_missing(delta: float) -> void:
	# Nothing returns near the ship while it's lost after a dash (plan 2026-12-13-dash-loses-zurds).
	if not spawn_at_start or is_ship_lost():
		return
	_return_shadows(delta)
	if _packs.is_empty():
		return
	_grazer_return_left -= delta
	if _grazer_return_left > 0.0:
		return
	_grazer_return_left = grazer_return_interval
	if get_zurds_with_role(grazer_role).size() + get_respawns_due(grazer_role) >= get_cast_grazer_count():
		return
	var at := find_pursuit_spawn()
	if not at.is_finite():
		return
	_add_packs_for_cast()
	var grazer := spawn_zurd(at, grazer_role)
	if grazer:
		_join_pack_near_ship(grazer, at)


## During the calm, one missing Shadow every [member grazer_return_interval], from
## [member shadow_return_delay] after the blast: near the ship, out of view, flying to its spot.
func _return_shadows(delta: float) -> void:
	_shadow_return_left -= delta
	if _shadow_return_left > 0.0:
		return
	_shadow_return_left = grazer_return_interval
	if get_zurds_with_role(shadow_role).size() + get_respawns_due(shadow_role) >= shadow_count:
		return
	var at := find_pursuit_spawn()
	if at.is_finite():
		spawn_zurd(at, shadow_role)


## Calms every Hostile Zurd (plan 2026-12-05-dispatch-and-respawn): the Threat Level is back at 0.
## Pursuit Zurds stay Hostile; they leave as their cap falls.
func calm_hostiles() -> void:
	for zurd in get_zurds():
		if zurd.is_hostile:
			zurd.calm_down()


## One of the players' objects joined a sculpture: building smells, seen or not (plan 2026-12-14-scent).
func _on_launched_object_joined(_mass: SculptureMass) -> void:
	if threat:
		_provoke(threat.join_score)


## A Grazer or Shadow was dispatched (its last swat): it adds to the Threat, and a replacement is
## due after [member respawn_delay]. Pursuit Zurds aren't replaced: the Threat's waves send them, and
## none comes for [member pursuit_dispatch_wait].
func _on_zurd_dispatched(zurd: Node3D) -> void:
	_count_dispatch()
	var dispatched := zurd as Zurd
	# A trapped Zurd was already out of the fight and replaced: its dispatch counts for the stamina reward
	# only (plan 2026-12-15-first-zurd-augments).
	if dispatched and dispatched.is_trapped():
		return
	if threat:
		_provoke(threat.dispatch_score)
	if dispatched and dispatched.is_pursuit():
		_dispatch_wait_left = pursuit_dispatch_wait
		return
	if dispatched == null or dispatched.role == null:
		return
	if dispatched.role.home == ZurdRole.Home.SHIP or dispatched.role.home == ZurdRole.Home.PACK:
		_respawns.append({"role": dispatched.role, "left": respawn_delay})


## [param zurd] is trapped: still stuck to a sticky object once Fly Paper ended (plan
## 2026-12-15-first-zurd-augments). It counts as gone: a Grazer or Shadow is replaced after
## [member respawn_delay], as after a dispatch; a Pursuit Zurd isn't (the waves send them).
func on_trapped(zurd: Zurd) -> void:
	release(zurd)
	if zurd.role and (zurd.role.home == ZurdRole.Home.SHIP or zurd.role.home == ZurdRole.Home.PACK):
		_respawns.append({"role": zurd.role, "left": respawn_delay})


## Counts a dispatched Zurd. Every [member dispatch_reward_every], up to
## [member dispatch_reward_until], the ship's stamina meter grows by [member dispatch_reward_stamina].
func _count_dispatch() -> void:
	zurds_dispatched += 1
	var every := maxi(dispatch_reward_every, 1)
	if zurds_dispatched % every != 0 or zurds_dispatched > dispatch_reward_until:
		return
	var ship := _get_ship() as PlayerShip
	if ship and ship.stamina:
		ship.stamina.max_stamina += dispatch_reward_stamina


## The dispatch count the next stamina reward comes at, or -1 once every reward is won.
func get_next_dispatch_reward() -> int:
	var every := maxi(dispatch_reward_every, 1)
	var next := zurds_dispatched - zurds_dispatched % every + every
	return next if next <= dispatch_reward_until else -1


## How many replacements of [param role] are on their way (all of them when null).
func get_respawns_due(role: ZurdRole = null) -> int:
	var count := 0
	for entry in _respawns:
		if role == null or entry["role"] == role:
			count += 1
	return count


## Seconds until the next replacement spawns, or INF when none is on its way.
func get_next_respawn_time() -> float:
	var soonest := INF
	for entry in _respawns:
		soonest = minf(soonest, entry["left"])
	return soonest


## Counts the replacements down. A due one spawns near the ship, out of view: a Grazer joins the
## neighbour pack (or the nearest pack once that's full), a Shadow flies to its spot by the ship. With
## no hidden spot it tries again a little later; never in view. One is dropped when its role is
## already at its cast count (a cloud's top-up got there first).
func _update_respawns(delta: float) -> void:
	for i in range(_respawns.size() - 1, -1, -1):
		var entry := _respawns[i]
		entry["left"] -= delta
		# A due replacement waits while the ship is lost after a dash (plan 2026-12-13-dash-loses-zurds).
		if entry["left"] > 0.0 or is_ship_lost():
			continue
		var role: ZurdRole = entry["role"]
		var alive := get_zurds_with_role(role).size()
		var wanted := get_cast_grazer_count() if role == grazer_role else shadow_count
		if alive >= wanted:
			_respawns.remove_at(i)
			continue
		var at := find_pursuit_spawn()
		if not at.is_finite():
			entry["left"] = pursuit_retry_time
			continue
		_respawns.remove_at(i)
		var zurd := spawn_zurd(at, role)
		if zurd and role == grazer_role:
			_join_pack_near_ship(zurd, at)


## Makes [param grazer], spawned at [param at] near the ship, a member of the neighbour pack while it
## has fewer than [member neighbour_pack_cap]; else of the other pack with the fewest members (the
## nearest to [param at] of equals), so new packs fill up. Without packs it stays on its own.
func _join_pack_near_ship(grazer: Zurd, at: Vector3) -> void:
	if _packs.is_empty():
		return
	var neighbour := get_neighbour_pack()
	if neighbour >= 0 and get_pack_members(neighbour).size() < neighbour_pack_cap:
		join_pack(grazer, neighbour)
		return
	var best := -1
	var best_size := 0
	for i in _packs.size():
		if i == neighbour:
			continue
		var members := get_pack_members(i).size()
		if best < 0 or members < best_size or (members == best_size and _flat_distance(_packs[i].center, at) < _flat_distance(_packs[best].center, at)):
			best = i
			best_size = members
	join_pack(grazer, best if best >= 0 else neighbour)


## True during the calm after a cloud's blast. Not to be confused with [method is_world_calm]: the
## Threat at 0 and no Zurd Hostile.
func is_post_blast_calm() -> bool:
	return _calm_left > 0.0


## Seconds left of the calm after a cloud's blast.
func get_post_blast_calm_left() -> float:
	return maxf(_calm_left, 0.0)


## The calm is over: a world that spawns its cast at start has it topped back up to its starting
## counts, every new Zurd out of the camera's view (one that would start in view starts near the
## ship, out of view, and flies home).
func _end_calm() -> void:
	_calm_left = 0.0
	if not spawn_at_start:
		return
	var spawned := _spawn_cast()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for zurd in spawned:
		if not _is_near_view(camera, zurd.global_position):
			continue
		var at := find_pursuit_spawn()
		if not at.is_finite():
			continue
		zurd.global_position = at
		if zurd.role.home == ZurdRole.Home.SHIP:
			zurd.start_cruise(at.y)


## Starts the Threat Level: provocations raise it from now on, and it sends Pursuit Zurds.
func start_threat() -> void:
	if threat:
		return
	threat = ZurdThreat.new()
	if difficulty:
		threat.apply_difficulty(difficulty)
	threat.floor_level = get_threat_floor()
	_wave_left = pursuit_first_wave_delay
	EventBus.zurd_stunned.connect(_on_zurd_stunned)


## The lowest level the wanted level drains to for the clouds made ([member threat_floor_clouds]).
func get_threat_floor() -> int:
	var reached := 0
	for clouds in threat_floor_clouds:
		if clouds_made >= clouds:
			reached += 1
	return mini(reached, ZurdThreat.MAX_LEVEL)


func get_threat_level() -> int:
	return threat.level if threat else 0


## How far the Threat Level has risen: 0 at Threat 0, 1 at Threat 5, in steps. Harder Zurd attacks
## scale with it (plan 2026-11-28-tougher-zurds-variants).
func get_threat_factor() -> float:
	return float(get_threat_level()) / float(ZurdThreat.MAX_LEVEL)


func get_threat_score() -> float:
	return threat.score if threat else 0.0


func get_pursuit_cap() -> int:
	return threat.get_pursuit_cap() if threat else 0


## The Pursuit Zurds still pursuing: those flying away to despawn don't count.
func get_pursuit_zurds() -> Array[Zurd]:
	var pursuers: Array[Zurd] = []
	for zurd in get_zurds():
		if zurd.is_pursuit() and not zurd.is_leaving():
			pursuers.append(zurd)
	return pursuers


## A spot for a Pursuit Zurd: near the ship, outside the camera's view, above the ground and clear of
## scenery. [constant Vector3.INF] when none of the tries found one.
func find_pursuit_spawn() -> Vector3:
	return find_hidden_spawn(pursuit_spawn_distance)


## A spot [param distance] (min, max) from the ship, outside the camera's view, above the ground and
## clear of scenery. [constant Vector3.INF] when none of the tries found one.
func find_hidden_spawn(distance_range: Vector2) -> Vector3:
	var ship := _get_ship()
	if ship == null:
		return Vector3.INF
	var camera := get_viewport().get_camera_3d()
	var from := ship.global_position
	# The view can cover most directions, so every other try is from behind the camera.
	var back := camera.global_basis.z if camera else ship.global_basis.z
	var behind := atan2(back.z, back.x)
	for attempt in pursuit_spawn_attempts:
		var angle := _rng.randf() * TAU
		if attempt % 2 == 1:
			angle = behind + _rng.randf_range(-PI / 3.0, PI / 3.0)
		var distance := _rng.randf_range(distance_range.x, distance_range.y)
		var at := from + Vector3(cos(angle) * distance, _rng.randf_range(pursuit_spawn_height.x, pursuit_spawn_height.y), sin(angle) * distance)
		at.y = maxf(at.y, _get_ground_height(at) + spawn_ground_clearance)
		# Lifted over something tall, it may have left the range.
		if at.distance_to(from) > distance_range.y + pursuit_spawn_height.y:
			continue
		if camera and _is_near_view(camera, at):
			continue
		if _is_spot_blocked(at):
			continue
		return at
	return Vector3.INF


## Spawns one Pursuit Zurd at a safe spot. Null when none was found.
func spawn_pursuit() -> Zurd:
	var at := find_pursuit_spawn()
	if not at.is_finite():
		return null
	var zurd := spawn_zurd(at, pursuit_role)
	if zurd:
		zurd.leave_distance = pursuit_leave_distance
		zurd.pursuit_phase = _rng.randf() * TAU
	return zurd


## Advances the Threat Level, sends away the Pursuit Zurds beyond its cap (the farthest first) and
## sends the next wave when it's due and no dispatch wait holds it back. When the level drains to 0, every Hostile Zurd calms.
func _update_threat(delta: float) -> void:
	threat.update(delta)
	if threat.level != _reported_threat:
		if threat.level > _reported_threat:
			_wave_left = minf(_wave_left, pursuit_first_wave_delay)
		_reported_threat = threat.level
		EventBus.threat_level_changed.emit(threat.level)
		if threat.level == 0:
			calm_hostiles()
	var pursuers := get_pursuit_zurds()
	var cap := threat.get_pursuit_cap()
	if pursuers.size() > cap:
		_send_away(pursuers, pursuers.size() - cap)
		return
	if threat.level == 0:
		_wave_left = pursuit_first_wave_delay
		_dispatch_wait_left = 0.0
		return
	_wave_left -= delta
	_dispatch_wait_left = maxf(_dispatch_wait_left - delta, 0.0)
	# A wave due while the ship is lost after a dash waits until it's found (plan
	# 2026-12-13-dash-loses-zurds).
	if _wave_left > 0.0 or _dispatch_wait_left > 0.0 or is_ship_lost():
		return
	var wanted := mini(threat.get_wave_size(), cap - pursuers.size())
	var spawned := 0
	for i in wanted:
		if spawn_pursuit():
			spawned += 1
	_wave_left = threat.get_wave_interval() if spawned >= wanted else pursuit_retry_time


## Sends the [param count] of [param pursuers] farthest from the ship away.
func _send_away(pursuers: Array[Zurd], count: int) -> void:
	var ship := _get_ship()
	if ship:
		var from := ship.global_position
		pursuers.sort_custom(func(a: Zurd, b: Zurd) -> bool: return a.global_position.distance_squared_to(from) > b.global_position.distance_squared_to(from))
	for i in count:
		pursuers[i].start_leaving()


## True when a Zurd at [param at] would show in [param camera]: inside its view, or within the margin
## of it (the frustum's planes face outward).
func _is_near_view(camera: Camera3D, at: Vector3) -> bool:
	for plane in camera.get_frustum():
		if plane.distance_to(at) > pursuit_view_margin:
			return false
	return true


## True when the ground or scenery is within the spawn clearance of [param at].
func _is_spot_blocked(at: Vector3) -> bool:
	var world := get_viewport().find_world_3d()
	if world == null:
		return true
	if _spawn_check_shape == null:
		_spawn_check_shape = SphereShape3D.new()
	_spawn_check_shape.radius = pursuit_spawn_clearance
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _spawn_check_shape
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 1
	return not world.direct_space_state.intersect_shape(query, 1).is_empty()


## A swat or the ship ramming stunned a Zurd: it raises the wanted level.
func _on_zurd_stunned(_zurd: Node3D) -> void:
	_provoke(threat.stun_score)


## Adds [param amount] to the Threat: a provocation. Ignored during the calm after a cloud's blast,
## which promises no new threats.
func _provoke(amount: float) -> void:
	if threat and not is_post_blast_calm():
		threat.add(amount)


## [param count] points spread evenly over the disc of [param radius] around [param center] (a
## sunflower spiral), at [param center]'s height: where the packs start.
static func spread_over_disc(center: Vector3, radius: float, count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in count:
		var distance := radius * sqrt((i + 0.5) / count)
		var angle := i * GOLDEN_ANGLE
		points.append(center + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance))
	return points


## The bearings (radians from the ship's heading) of [param count] Shadows: spread evenly over
## [param arc_degrees] to each side so they stay in the players' view, and shifted a quarter step so
## none sits dead ahead, in the ship's path.
static func get_shadow_bearings(count: int, arc_degrees: float) -> PackedFloat32Array:
	var bearings := PackedFloat32Array()
	if count <= 0:
		return bearings
	var arc := deg_to_rad(arc_degrees)
	var step := 2.0 * arc / count
	for i in count:
		bearings.append(-arc + (i + 0.5) * step + step * 0.25)
	return bearings


## Spawns a Zurd of [param role] (a Grazer when null) at [param at]. A Zurd spawned this way homes
## where it starts: a Grazer around that spot until it joins a pack ([method join_pack]), a Shadow at
## the next free spot by the ship.
func spawn_zurd(at: Vector3, role: ZurdRole = null) -> Zurd:
	if zurd_scene == null:
		push_error("ZurdDirector: No zurd_scene assigned.")
		return null
	var zurd := zurd_scene.instantiate() as Zurd
	if zurd == null:
		push_error("ZurdDirector: zurd_scene's root must be a Zurd.")
		return null
	zurd.director = self
	zurd.difficulty = difficulty
	zurd.setup(role if role else grazer_role, _rng)
	EventBus.spawn_requested.emit(zurd)
	if not zurd.is_inside_tree():
		push_warning("ZurdDirector: No world picked up the spawn request.")
		zurd.free()
		return null
	zurd.global_position = at
	zurd.pack_center = at
	zurd.pack_radius = pack_radius
	match zurd.role.home:
		ZurdRole.Home.SHIP, ZurdRole.Home.PURSUIT:
			var ship_distance := zurd.role.ship_distance
			zurd.ship_distance = lerpf(ship_distance.y, ship_distance.x, zurd.temperament.boldness)
			zurd.ship_height = _rng.randf_range(zurd.role.ship_height.x, zurd.role.ship_height.y)
			zurd.start_cruise(at.y + zurd.ship_height)
			if zurd.role.home == ZurdRole.Home.SHIP:
				_assign_shadow_bearings()
	return zurd


## The Zurds it directs: every Zurd but those a cloud's blast has thrown, which are on their way out, and
## trapped ones.
func get_zurds() -> Array[Zurd]:
	var zurds: Array[Zurd] = []
	for node in get_tree().get_nodes_in_group(Zurd.GROUP):
		var zurd := node as Zurd
		# A trapped Zurd (stuck once Fly Paper ended) counts as gone (plan 2026-12-15-first-zurd-augments).
		if zurd and not zurd.is_queued_for_deletion() and not zurd.is_expelled() and not zurd.is_trapped():
			zurds.append(zurd)
	return zurds


## The Zurds of [param role].
func get_zurds_with_role(role: ZurdRole) -> Array[Zurd]:
	var zurds: Array[Zurd] = []
	for zurd in get_zurds():
		if zurd.role == role:
			zurds.append(zurd)
	return zurds


## Loose objects in the world: tracked bodies that aren't sculptures.
func get_loose_objects() -> Array[RigidBody3D]:
	var loose: Array[RigidBody3D] = []
	for obj in ObjectTracker.active_objects:
		if ObjectTracker.is_trackable(obj) and obj is RigidBody3D and not obj is SculptureMass:
			loose.append(obj)
	return loose


## Claims [param target] for [param zurd] and drops its other claims. Returns false when the target has
## no room left for it ([method get_chewer_room]), unless [param take_over], which makes it the only one
## (a thief, or food thrown to it).
func claim(zurd: Zurd, target: Node3D, take_over := false) -> bool:
	if not take_over and is_claimed_by_other(target, zurd):
		return false
	if not take_over and zurd in _claims.get(target, []):
		return true  # Already on it: keeps its place in the queue.
	release(zurd)
	if take_over:
		_claims[target] = [zurd]
	else:
		(_claims.get_or_add(target, []) as Array).append(zurd)
	return true


## Drops every claim of [param zurd].
func release(zurd: Zurd) -> void:
	for target in _claims.keys():
		var holders: Array = _claims[target]
		holders.erase(zurd)
		if holders.is_empty():
			_claims.erase(target)


## True when [param target] has no room for [param zurd]: the other Zurds going after it fill its room
## ([method get_chewer_room]). A Zurd already on it counts only those that came before it, so as a grown
## object shrinks the last to come leaves first.
func is_claimed_by_other(target: Node3D, zurd: Zurd) -> bool:
	var holders: Array = _claims.get(target, [])
	var others := 0
	for holder: Variant in holders:
		if holder == zurd:
			break
		if _still_holds(holder, target):
			others += 1
	return others >= get_chewer_room(target)


## How many Zurds may go after [param target] at once (plan 2026-12-12-shrink-while-chewed): one for a
## single object; for one grown from copies of one asset, one per copy it has left, at most
## [member max_chewers].
func get_chewer_room(target: Node3D) -> int:
	var parts := ObjectParts.count_for(target)
	return clampi(parts, 1, maxi(max_chewers, 1)) if parts > 1 else 1


## The Zurds going after [param target] now.
func get_chewers(target: Node3D) -> Array[Zurd]:
	var chewers: Array[Zurd] = []
	for holder: Variant in _claims.get(target, []):
		if _still_holds(holder, target):
			chewers.append(holder)
	return chewers


## Starts a pack of Grazers whose middle is at [param center]; it drifts around that height. Returns
## the pack's index.
func add_pack(center: Vector3) -> int:
	var pack := GrazerPack.new()
	pack.center = center
	pack.height = center.y
	pack.base_height = center.y
	pack.height_goal = center.y
	_packs.append(pack)
	return _packs.size() - 1


## Makes [param zurd] a member of pack [param index]: it wanders around the pack's middle and, when
## Hostile, hunts around it.
func join_pack(zurd: Zurd, index: int) -> void:
	zurd.pack_index = index
	zurd.pack_center = _packs[index].center
	zurd.pack_radius = pack_radius


func get_pack_count() -> int:
	return _packs.size()


## Makes pack [param index] the neighbour pack, which grazes around the ship wherever it goes; -1 for
## none.
func set_neighbour_pack(index: int) -> void:
	for i in _packs.size():
		_packs[i].follows_ship = i == index
		if i == index:
			_packs[i].has_goal = false


## The index of the neighbour pack, or -1.
func get_neighbour_pack() -> int:
	for i in _packs.size():
		if _packs[i].follows_ship:
			return i
	return -1


## The middle (world) of pack [param index].
func get_pack_center(index: int) -> Vector3:
	return _packs[index].center


## Where pack [param index] is heading: the loose object it smells, else a spot it roams to.
func get_pack_goal(index: int) -> Vector3:
	return _packs[index].goal


## True while pack [param index] heads for a loose object it smells.
func is_pack_smelling_food(index: int) -> bool:
	return _packs[index].smells_food


## The Grazers in pack [param index].
func get_pack_members(index: int) -> Array[Zurd]:
	var members: Array[Zurd] = []
	for zurd in get_zurds_with_role(grazer_role):
		if zurd.pack_index == index:
			members.append(zurd)
	return members


## True while the world is calm (plan 2026-11-28-strafe-and-calm-patrol): the Threat is at 0 and no Zurd
## is Hostile. Then packs patrol the whole grazing disc.
func is_world_calm() -> bool:
	if get_threat_level() > 0:
		return false
	for zurd in get_zurds():
		if zurd.is_hostile:
			return false
	return true


func _on_object_launched(obj: RigidBody3D) -> void:
	var ship := _get_ship()
	if ship == null:
		return
	var seen := false
	for zurd in get_zurds():
		if zurd.can_see(ship.global_position):
			seen = true
			break
	# Rapid fire counts a share of a launch, Quad Shot's extra objects none (plan 2026-12-15-first-zurd-augments).
	var share := float(obj.get_meta(LaunchObjectComponent.THREAT_SHARE_META, 1.0)) if obj else 1.0
	if seen and threat and share > 0.0:
		_provoke(threat.launch_score * share)
	_try_steal(obj, ship)


## How many Zurds are attacking the ship: going for it to latch on, latched, or charging it.
func get_ship_attacker_count() -> int:
	var count := 0
	for zurd in get_zurds():
		if zurd.is_attacking_ship() or zurd.is_latched() or zurd.is_charging():
			count += 1
	return count


## Notes that [param zurd] has latched onto the ship (plan 2026-12-12-latch-view). It takes slot 0, the
## middle of the view, if it's free, else a free edge or corner spot at random
## ([constant Zurd.LATCH_EDGE_SPOTS] of them). It keeps that slot until it lets go: nobody moves into a
## slot another leaves, so a middle Zurd swatted off leaves the view clear.
func on_latched(zurd: Zurd) -> void:
	_drop_stale_latches()
	if _latch_slots.has(zurd):
		return
	var taken := _latch_slots.values()
	var slot := 0
	if taken.has(0):
		var free: Array[int] = []
		for spot in range(1, Zurd.LATCH_EDGE_SPOTS + 1):
			if not taken.has(spot):
				free.append(spot)
		if free.is_empty():
			# Every spot is taken: past the last, the spots are used again.
			slot = Zurd.LATCH_EDGE_SPOTS + 1
			while taken.has(slot):
				slot += 1
		else:
			slot = free[_rng.randi_range(0, free.size() - 1)]
	_latch_slots[zurd] = slot


## Notes that [param zurd] has let go of the ship; its slot is free for the next one to latch on.
func on_unlatched(zurd: Zurd) -> void:
	_latch_slots.erase(zurd)


## [param zurd]'s slot among the latched Zurds: 0 for the middle of the view, 1 and on for the edges.
## -1 if it isn't latched.
func get_latch_slot(zurd: Zurd) -> int:
	_drop_stale_latches()
	return _latch_slots.get(zurd, -1)


func _drop_stale_latches() -> void:
	for other in _latch_slots.keys():
		if not is_instance_valid(other) or not (other as Zurd).is_latched():
			_latch_slots.erase(other)


## True while another Zurd may attack the ship: the wanted level has unlocked charges (3) and fewer
## than its cap ([method ZurdThreat.get_ship_attacker_cap]) are attacking it.
func may_attack_ship() -> bool:
	# Not while the ship is lost after a dash (plan 2026-12-13-dash-loses-zurds).
	return threat != null and threat.can_charge() and not is_ship_lost() and get_ship_attacker_count() < threat.get_ship_attacker_cap()


## True once the wanted level has unlocked latching onto the ship (4) and fewer than its cap
## ([method ZurdThreat.get_latcher_cap]) are latched on or flying at the ship to latch.
func may_latch() -> bool:
	return threat != null and threat.can_latch() and get_latcher_count() < threat.get_latcher_cap()


## Zurds latched onto the ship or flying at it to latch.
func get_latcher_count() -> int:
	var count := 0
	for zurd in get_zurds():
		if zurd.is_attacking_ship() or zurd.is_latched():
			count += 1
	return count


## A launch is stolen (plan 2026-11-28-tougher-zurds-variants, Blend 1) once the wanted level has
## unlocked stealing (2): the nearest Hostile Zurd within [member steal_reach] of the ship goes for it.
## One thief per object.
func _try_steal(obj: RigidBody3D, ship: Node3D) -> void:
	if not is_instance_valid(obj) or threat == null or not threat.can_steal():
		return
	var thief: Zurd = null
	var nearest := steal_reach
	for zurd in get_zurds():
		if not zurd.can_steal():
			continue
		var distance := zurd.global_position.distance_to(ship.global_position)
		if distance <= nearest:
			thief = zurd
			nearest = distance
	if thief:
		thief.steal_object(obj)


## A new cloud: its blast knocks the Zurds near the ship away ([method cloud_blast]).
func _on_cloud_formed(_mass: SculptureMass) -> void:
	clouds_made += 1
	if threat:
		threat.floor_level = get_threat_floor()
	cloud_blast()


## A claim counts while its Zurd is alive and still going after that target.
func _still_holds(holder: Variant, target: Variant) -> bool:
	return (is_instance_valid(holder) and not holder.is_queued_for_deletion()
			and is_instance_valid(target) and holder.get_target() == target)


func _drop_stale_claims() -> void:
	for target in _claims.keys():
		var holders: Array = (_claims[target] as Array).filter(func(holder: Variant) -> bool: return _still_holds(holder, target))
		if holders.is_empty():
			_claims.erase(target)
		else:
			_claims[target] = holders


## Moves each pack's middle (Zurd Core Design Doc §12.7): toward the loose object it smells (rising
## or sinking to it), else to a spot it roams to at its own height; away from packs closer than the
## spacing; and back onto the grazing disc. Its members follow it.
func _update_packs(delta: float) -> void:
	if _packs.is_empty():
		return
	_sniff_timer -= delta
	if _sniff_timer <= 0.0:
		_sniff_timer = PACK_SNIFF_INTERVAL
		var loose := get_loose_objects()
		_update_lures()
		for i in _packs.size():
			var pack := _packs[i]
			if pack.follows_ship:
				_keep_neighbour_near(i)
			if pack.lure:
				_head_for_lure(pack)
			else:
				_sniff(pack, loose)
			var lowest := _get_ground_height(pack.center) + spawn_ground_clearance
			pack.center.y = maxf(pack.center.y, lowest)
			pack.height = maxf(pack.height, lowest)
			pack.height_goal = maxf(pack.height_goal, lowest)
	var speed := patrol_pack_speed if is_world_calm() else pack_speed
	for pack in _packs:
		pack.roam_left -= delta
		if not pack.smells_food and speed > 0.0:
			_drift_height(pack, delta)
		var pack_speed_now := pack.lure_speed if pack.lure else speed
		var to_goal := pack.goal - pack.center
		var move := Vector3.ZERO
		if to_goal.length() > maxf(pack_speed_now * delta, 1.0):
			move = to_goal.normalized()
		elif not pack.smells_food:
			# Reached the spot it roamed to: it picks another at the next sniff.
			pack.has_goal = false
		for other in _packs:
			# The neighbour pack goes where the ship goes: no spacing between it and the others.
			# Nor for a lured pack, which goes where its sculpture is.
			if other == pack or other.follows_ship or pack.follows_ship or pack.lure:
				continue
			var offset := Vector3(pack.center.x - other.center.x, 0.0, pack.center.z - other.center.z)
			var distance := offset.length()
			if distance < pack_spacing:
				var away := offset / distance if distance > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
				move += away * (1.0 - distance / pack_spacing) * 4.0
		pack.center = pack.center + move.limit_length(1.0) * pack_speed_now * delta
		# Every pack stays on the disc, the play area (plan 2026-12-13-sculpture-lure, Q6).
		pack.center = _onto_disc(pack.center)
	for zurd in get_zurds_with_role(grazer_role):
		if zurd.pack_index >= 0 and zurd.pack_index < _packs.size():
			zurd.pack_center = _packs[zurd.pack_index].center


## Drifts a roaming [param pack] up or down toward a height it picks every so often. Its roam spot
## follows, so only this moves it vertically.
func _drift_height(pack: GrazerPack, delta: float) -> void:
	pack.height_left -= delta
	if pack.height_left <= 0.0:
		pack.height_left = _rng.randf_range(pack_height_interval.x, pack_height_interval.y)
		pack.height_goal = pack.base_height + _rng.randf_range(-pack_height_drift, pack_height_drift)
	pack.height = move_toward(pack.height, pack.height_goal, pack_height_speed * delta)
	pack.center.y = move_toward(pack.center.y, pack.height, pack_height_speed * 2.0 * delta)
	pack.goal.y = pack.center.y


## Matches luring sculptures to packs (plan 2026-12-13-sculpture-lure): a pack whose sculpture stopped
## luring (a cloud now, back below [method get_lure_start], or gone) goes back to roaming; each luring
## sculpture without a pack draws the nearest free one (not the neighbour pack, not one lured
## elsewhere), however far.
func _update_lures() -> void:
	for pack in _packs:
		if pack.lure and not is_luring(pack.lure):
			pack.lure = null
			pack.lure_arrived = false
			pack.smells_food = false
			pack.has_goal = false
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if mass == null or not is_luring(mass) or _packs.any(func(other: GrazerPack) -> bool: return other.lure == mass):
			continue
		var nearest: GrazerPack = null
		var nearest_distance := INF
		for pack in _packs:
			if pack.follows_ship or pack.lure:
				continue
			var distance := _flat_distance(pack.center, mass.global_position)
			if distance < nearest_distance:
				nearest = pack
				nearest_distance = distance
		if nearest:
			nearest.lure = mass
			nearest.lure_arrived = false
			nearest.lure_speed = maxf(lure_speed, nearest_distance / maxf(get_lure_arrive_time(), 0.1))
			nearest.smells_food = true
			nearest.has_goal = true


## The lure's stage now: the last one whose [member lure_stage_clouds] the clouds made have reached.
func get_lure_stage() -> int:
	var stage := 0
	for i in lure_stage_clouds.size():
		if clouds_made >= lure_stage_clouds[i]:
			stage = i
	return stage


## The cloud progress a sculpture lures from, at this stage.
func get_lure_start() -> float:
	return _stage_value(lure_start_stages, 0.5)


## Seconds a lured pack takes to arrive, at this stage (unless [member lure_speed] is faster).
func get_lure_arrive_time() -> float:
	return _stage_value(lure_arrive_time_stages, 12.0)


## The score a lured pack's arrival adds to the wanted level, at this stage.
func get_lure_arrival_score() -> float:
	return _stage_value(lure_arrival_score_stages, 0.0)


func _stage_value(values: PackedFloat32Array, fallback: float) -> float:
	if values.is_empty():
		return fallback
	return values[mini(get_lure_stage(), values.size() - 1)]


## True while [param mass] lures a pack: a sculpture, not a cloud, at least [method get_lure_start] of the
## way to one.
func is_luring(mass: SculptureMass) -> bool:
	# A sculpture split off another doesn't lure (plan 2026-12-13-cut-branches-stay).
	return (is_instance_valid(mass) and not mass.is_queued_for_deletion() and not mass.is_cloud
			and not mass.split_off and mass.cloud_progress >= get_lure_start())


## Heads a lured [param pack] for a spot [member lure_standoff] short of its sculpture, at the sculpture's
## height. Arriving adds the stage's score to the wanted level ([method get_lure_arrival_score]): a nudge,
## so the launches it then sees are what turn the Zurds Hostile.
func _head_for_lure(pack: GrazerPack) -> void:
	var at := pack.lure.global_position
	var away := Vector3(pack.center.x - at.x, 0.0, pack.center.z - at.z)
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	pack.goal = _onto_disc(at + away * lure_standoff)
	pack.has_goal = true
	pack.smells_food = true
	if not pack.lure_arrived and _flat_distance(pack.center, pack.goal) <= LURE_ARRIVE_SLACK:
		pack.lure_arrived = true
		_provoke(get_lure_arrival_score())


## The lured packs now, for the testing HUD and tests: {index, mass, progress, distance, arrived}.
func get_lured_packs() -> Array[Dictionary]:
	var lured: Array[Dictionary] = []
	for i in _packs.size():
		var pack := _packs[i]
		if pack.lure and is_instance_valid(pack.lure):
			lured.append({
				"index": i, "mass": pack.lure, "progress": pack.lure.cloud_progress,
				"distance": _flat_distance(pack.center, pack.lure.global_position), "arrived": pack.lure_arrived,
			})
	return lured


## Picks where [param pack] heads: the nearest of the [param loose] objects within its scent that no
## other pack is nearer to; else, once it has reached its last spot, smelled food there or roamed too
## long, a new spot within its scent.
func _sniff(pack: GrazerPack, loose: Array[RigidBody3D]) -> void:
	var food: RigidBody3D = null
	var food_distance := patrol_scent if is_world_calm() else pack_scent
	for obj in loose:
		var distance := _flat_distance(pack.center, obj.global_position)
		if distance > food_distance or _is_nearer_another_pack(pack, obj.global_position, distance):
			continue
		food = obj
		food_distance = distance
	if food:
		pack.goal = food.global_position
		pack.has_goal = true
		pack.smells_food = true
		return
	if pack.smells_food or not pack.has_goal or pack.roam_left <= 0.0:
		pack.smells_food = false
		pack.has_goal = true
		pack.roam_left = PACK_ROAM_TIME
		pack.goal = _pick_roam_spot(pack)


func _is_nearer_another_pack(pack: GrazerPack, point: Vector3, distance: float) -> bool:
	for other in _packs:
		if other != pack and _flat_distance(other.center, point) < distance:
			return true
	return false


## A spot within [member pack_scent] of [param pack]'s middle, on the disc and at the pack's own
## height, at least the spacing away from the other packs when one can be found (else the roomiest of
## a few tries).
func _pick_roam_spot(pack: GrazerPack) -> Vector3:
	var ship := _get_ship()
	if pack.follows_ship and ship:
		return _pick_neighbour_spot(pack, ship.global_position)
	var level := Vector3(pack.center.x, pack.height, pack.center.z)
	var calm := is_world_calm()
	var best := level
	var best_room := -INF
	for attempt in 6:
		var angle := _rng.randf() * TAU
		var spot := _onto_disc(level + Vector3(cos(angle), 0.0, sin(angle)) * pack_scent * sqrt(_rng.randf()))
		if calm:
			# Patrolling: anywhere on the disc.
			spot = Vector3(grazing_center.x, level.y, grazing_center.y) + Vector3(cos(angle), 0.0, sin(angle)) * grazing_radius * sqrt(_rng.randf())
		var room := INF
		for other in _packs:
			if other != pack and not other.follows_ship:
				room = minf(room, _flat_distance(other.center, spot))
		if room >= pack_spacing:
			return spot
		if room > best_room:
			best_room = room
			best = spot
	return best


## A roam spot for the neighbour [param pack]: within [member neighbour_range] of the ship at
## [param ship_at], with the pack's drifting height now centred on the ship's (above the ground).
func _pick_neighbour_spot(pack: GrazerPack, ship_at: Vector3) -> Vector3:
	var angle := _rng.randf() * TAU
	var distance := _rng.randf_range(neighbour_range.x, neighbour_range.y)
	var spot := ship_at + Vector3(cos(angle), 0.0, sin(angle)) * distance
	pack.base_height = maxf(ship_at.y, _get_ground_height(spot) + spawn_ground_clearance)
	spot.y = pack.height
	return spot


## Keeps the neighbour pack [param index] near the ship: a roam spot the ship has left behind is
## dropped, and left more than [member neighbour_catch_up_distance] behind, with none of its members
## in view or busy, the pack moves to a spot just out of view and drifts in from there. A driven-off
## member stays where it is and rejoins the pack once it's back.
func _keep_neighbour_near(index: int) -> void:
	var ship := _get_ship()
	if ship == null:
		return
	var pack := _packs[index]
	var ship_at := ship.global_position
	if pack.has_goal and not pack.smells_food and _flat_distance(pack.goal, ship_at) > neighbour_range.y:
		pack.has_goal = false
	if _flat_distance(pack.center, ship_at) <= neighbour_catch_up_distance:
		return
	var camera := get_viewport().get_camera_3d()
	var members: Array[Zurd] = []
	for zurd in get_pack_members(index):
		if zurd.is_driven_off():
			continue
		if camera and _is_near_view(camera, zurd.global_position):
			return
		if zurd.is_hostile or zurd.is_stunned() or zurd.get_target() != null:
			return
		members.append(zurd)
	var at := find_hidden_spawn(grazer_return_distance)
	if not at.is_finite():
		return
	pack.center = at
	pack.height = at.y
	pack.base_height = at.y
	pack.height_goal = at.y
	pack.has_goal = false
	pack.smells_food = false
	for zurd in members:
		var angle := _rng.randf() * TAU
		var spot := at + Vector3(cos(angle), 0.0, sin(angle)) * pack_radius * sqrt(_rng.randf())
		spot.y = maxf(spot.y, _get_ground_height(spot) + spawn_ground_clearance)
		if camera and _is_near_view(camera, spot):
			spot = at
		zurd.global_position = spot
		zurd.velocity = Vector3.ZERO
		zurd.pack_center = at


## [param point] moved onto the grazing disc, if it's off it.
func _onto_disc(point: Vector3) -> Vector3:
	var flat := Vector2(point.x - grazing_center.x, point.z - grazing_center.y)
	if flat.length() <= grazing_radius:
		return point
	flat = flat.normalized() * grazing_radius
	return Vector3(grazing_center.x + flat.x, point.y, grazing_center.y + flat.y)


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Spreads the Shadows' spots over the players' view, in a stable order.
func _assign_shadow_bearings() -> void:
	var shadows := get_zurds_with_role(shadow_role)
	if shadows.is_empty():
		return
	shadows.sort_custom(func(a: Zurd, b: Zurd) -> bool: return a.get_instance_id() < b.get_instance_id())
	var bearings := get_shadow_bearings(shadows.size(), shadow_role.view_arc)
	for i in shadows.size():
		shadows[i].ship_bearing = bearings[i]


## The world's cast, brought up to its counts (plan 2026-11-24-gentle-cloud-blast): at the start that
## is the whole cast; after a blast's calm, the Zurds the blast took and the Grazers the clouds made
## add (plan 2026-12-05-dispatch-and-respawn). Zurds waiting to respawn count as on their way. The
## Grazer packs are spread over the disc (made at the start; once the Grazers average more than
## [member max_pack_size] a pack, a new one starts out of view; new Grazers join the packs with the
## fewest), the Shadows go to their spots by the ship. Returns the new Zurds.
func _spawn_cast() -> Array[Zurd]:
	var ship := _get_ship()
	var start := ship.global_position if ship else Vector3.ZERO
	var spawned: Array[Zurd] = []
	var grazers_missing := get_cast_grazer_count() - get_zurds_with_role(grazer_role).size() - get_respawns_due(grazer_role)
	if grazers_missing > 0 and _packs.is_empty():
		for center in spread_over_disc(Vector3(grazing_center.x, start.y, grazing_center.y), grazing_radius, maxi(pack_count, 1)):
			center.y += _rng.randf_range(-grazing_height_spread, grazing_height_spread)
			center.y = maxf(center.y, _get_ground_height(center) + spawn_ground_clearance)
			add_pack(center)
		if neighbour_pack_enabled:
			var nearest := 0
			for i in range(1, _packs.size()):
				if _flat_distance(_packs[i].center, start) < _flat_distance(_packs[nearest].center, start):
					nearest = i
			set_neighbour_pack(nearest)
	if grazers_missing > 0:
		_add_packs_for_cast()
	for i in maxi(grazers_missing, 0):
		var index := _smallest_pack()
		var angle := _rng.randf() * TAU
		var at := _packs[index].center + Vector3(cos(angle), 0.0, sin(angle)) * pack_radius * sqrt(_rng.randf())
		at.y = maxf(at.y, _get_ground_height(at) + spawn_ground_clearance)
		var grazer := spawn_zurd(at, grazer_role)
		if grazer:
			join_pack(grazer, index)
			spawned.append(grazer)
	var new_shadows: Array[Zurd] = []
	for i in maxi(shadow_count - get_zurds_with_role(shadow_role).size() - get_respawns_due(shadow_role), 0):
		var shadow := spawn_zurd(start, shadow_role)
		if shadow:
			new_shadows.append(shadow)
	# Each starts at its spot, not on the ship (the bearings are known once all of them are in).
	for shadow in new_shadows:
		var spot := shadow.get_ship_spot()
		spot.y = maxf(spot.y, _get_ground_height(spot) + spawn_ground_clearance)
		shadow.global_position = spot
		shadow.start_cruise(spot.y)
	spawned.append_array(new_shadows)
	return spawned


## Sets the difficulty this world runs at, for Zurds spawned from now on and for the Threat Level.
## Tests use it; a world takes its difficulty from the `Difficulty` autoload as it starts.
func set_difficulty(settings: DifficultyLevel) -> void:
	difficulty = settings
	if threat and settings:
		threat.apply_difficulty(settings)


## How many Grazers the cast has: [member grazer_count] times the difficulty's
## [member DifficultyLevel.grazer_count_scale], grown by [member cast_growth_per_cloud] for every cloud
## made up to [member cast_growth_max] times that (plan 2026-12-05-dispatch-and-respawn), rounded.
func get_cast_grazer_count() -> int:
	var scale := difficulty.grazer_count_scale if difficulty else 1.0
	var growth := minf(1.0 + cast_growth_per_cloud * clouds_made, maxf(cast_growth_max, 1.0))
	return maxi(roundi(grazer_count * scale * growth), 0)


## How many Zurds the cast has (Grazers and Shadows; Pursuit Zurds come on top).
func get_cast_count() -> int:
	return get_cast_grazer_count() + shadow_count


## Starts new packs, out of view, while the cast's Grazers would average more than
## [member max_pack_size] a pack.
func _add_packs_for_cast() -> void:
	while not _packs.is_empty() and max_pack_size > 0 and float(get_cast_grazer_count()) / _packs.size() > max_pack_size:
		add_pack(_find_new_pack_spot())


## A spot for a new pack's middle: on the grazing disc, at the packs' average height, out of the
## camera's view, as far from the other packs as a few tries find.
func _find_new_pack_spot() -> Vector3:
	var height := 0.0
	for pack in _packs:
		height += pack.base_height / _packs.size()
	var camera := get_viewport().get_camera_3d()
	var best := Vector3(grazing_center.x, height, grazing_center.y)
	var best_room := -INF
	for attempt in 12:
		var angle := _rng.randf() * TAU
		var spot := Vector3(grazing_center.x, height, grazing_center.y) + Vector3(cos(angle), 0.0, sin(angle)) * grazing_radius * sqrt(_rng.randf())
		spot.y = maxf(spot.y, _get_ground_height(spot) + spawn_ground_clearance)
		if camera and _is_near_view(camera, spot):
			continue
		var room := INF
		for other in _packs:
			room = minf(room, _flat_distance(other.center, spot))
		if room > best_room:
			best_room = room
			best = spot
	return best


## The index of the pack with the fewest Grazers (the first of equals).
func _smallest_pack() -> int:
	var smallest := 0
	var smallest_size := get_pack_members(0).size()
	for i in range(1, _packs.size()):
		var members := get_pack_members(i).size()
		if members < smallest_size:
			smallest = i
			smallest_size = members
	return smallest


func _get_ship() -> Node3D:
	return get_tree().get_first_node_in_group(PlayerShip.GROUP) as Node3D


## The height of the ground (the Environment layer) under [param at], or -INF where there's none.
func _get_ground_height(at: Vector3) -> float:
	var world := get_viewport().find_world_3d() if is_inside_tree() else null
	if world == null:
		return -INF
	var from := Vector3(at.x, 2000.0, at.z)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4000.0, 1)
	var hit := world.direct_space_state.intersect_ray(query)
	return hit["position"].y if not hit.is_empty() else -INF
