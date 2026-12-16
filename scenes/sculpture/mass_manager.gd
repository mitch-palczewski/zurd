class_name MassManager
extends Node

## Runs the sculpture masses (Sculpture-Mass Design Doc). It counts hits on loose objects and does
## all fusing, combining, merging, eating and breaking off. Collision shapes can't change inside a
## physics callback, so contact callbacks only queue requests. The queue runs in
## [method _physics_process], which comes after the engine has reported this frame's contacts and
## before the next step. Every object registered with [code]ObjectTracker[/code] is watched, so the
## generated object scenes need no script.

const HITS_META := &"mass_hits"
const TOUCHED_META := &"mass_touched_piece"
const FUSE_BLOCKED_UNTIL_META := &"mass_fuse_blocked_until"
const LOOSE_CONTACTS_REPORTED := 4
## The F10 dev cheat's cloud: between these many catalog objects, each grown from 2 to
## CHEAT_MAX_COPIES copies by this chance.
const CHEAT_MIN_OBJECTS := 3
const CHEAT_MAX_OBJECTS := 12
const CHEAT_GROW_CHANCE := 0.3
const CHEAT_MAX_COPIES := 5
const CHEAT_CATALOG := "res://data/object_catalog.tres"

@export_group("Mass")
## Objects a mass needs to turn into a cloud. A combined object counts as all its parts.
@export_range(2, 500) var cloud_threshold_count: int = 60
## Parts added to the threshold by each cloud formed in this world, so every cloud is a little harder
## than the last (plan 2026-12-04-rising-cloud-threshold). No cap. 0 keeps the threshold fixed.
@export_range(0, 50) var cloud_threshold_step: int = 0
## Counted collisions before a loose object fuses to what it hit, or combines with it if it's the
## same kind of object. Only hits from other objects or masses count, at any speed.
@export_range(1, 20) var hits_to_fuse: int = 2
## Physics mass of one object (one part). Every part weighs the same, whatever its size.
@export var object_mass: float = 1.0
@export var mass_linear_damp: float = 0.3
@export var mass_angular_damp: float = 0.5
## How hard a fusing object pushes the mass. 1 = plain momentum (Design Doc §5), where the object
## weighs the same as each fused object. Higher counts it as that many objects, so masses get
## knocked around more.
@export_range(0.0, 10.0, 0.05, "or_greater") var fuse_push: float = 1.0
## How much an off-centre fuse spins the mass. 0 = no spin (the Design Doc's simplification),
## 1 = roughly physical.
@export_range(0.0, 10.0, 0.05, "or_greater") var fuse_spin: float = 0.0
@export var mass_scene: PackedScene

@export_group("Combining")
## How a combined object's size is worked out from its parts (Design Doc §4.10). Changing it only
## affects later combines; bites always step back to the earlier sizes.
@export var combine_size_mode: ObjectParts.SizeMode = ObjectParts.SizeMode.ADD_VOLUMES

@export_group("Launching")
## Seconds after launch before an object can stick to anything, so a fast burst spreads out instead of
## fusing at the ship. It still bounces off things meanwhile. 0 = no delay.
@export var launch_no_stick_time: float = 0.5

@export_group("Breaking Off")
## Seconds after leaving a mass before an object's hits count again, so it drifts clear instead of
## fusing straight back. 0 = no delay.
@export var refuse_delay: float = 1.0
## Extra speed pushing an object that leaves a mass away from the mass's centre. 0 = only the mass's
## own velocity at that point.
@export var detach_speed: float = 1.0
## Seconds after a sculpture splits in two before the halves may merge again (plan
## 2026-12-13-cut-branches-stay). Halves still touching then merge at once.
@export var split_merge_delay: float = 1.0
## How close a fusing object must be to a fused object to count as touching it (structure links).
@export var neighbor_margin: float = 0.25
## How far a fused object that grows must push into a neighbour before the neighbour breaks off.
## Neighbours it already pushed into this far before growing stay.
@export var growth_break_depth: float = 0.1

@export_group("Detaching")
## Every this many seconds, each sculpture that hasn't changed for [member detach_settle_time] lets go
## of the object added to it last, which floats off loose (plan
## 2026-11-28-detach-grazing-markers-strafe). A sculpture down to one object breaks up. Clouds never
## lose objects. 0 turns detaching off.
@export var detach_interval: float = 20.0
@export var detach_settle_time: float = 30.0

@export_group("Cloud")
## Length of the white burst settling into the cloud look when a mass becomes a cloud. What a cloud
## does after forming (rising, the gyre) is [CloudSky]'s.
@export var cloud_transition_time: float = 2.0

@export_group("Debug")
## Shows each mass's object count above it.
@export var debug_labels: bool = false

## Clouds formed in this world so far (the dev cheat's too). Raises [method get_cloud_threshold].
var clouds_formed: int = 0

var _requests: Array[Callable] = []
## What objects became earlier in the batch being processed: a loose body -> the piece it fused or
## combined into, or the loose body that absorbed it; a fused piece -> the piece that absorbed it.
var _became_this_batch: Dictionary = {}
## Objects just launched, which can't stick yet -> the physics frame they can. Untyped keys, because
## an object may have been freed.
var _launch_grace: Dictionary = {}
## Detaching: each sculpture -> [its part count, game time it last changed]. Untyped keys, because a
## mass may have been freed. Game time and seconds to the next detach.
var _mass_changes: Dictionary = {}
var _time: float = 0.0
var _detach_left: float = 0.0
## Halves of a split that may not merge yet: [split-off mass, the mass it left, game time it may].
## Untyped, because a mass may have been freed.
var _split_pairs: Array = []


func _ready() -> void:
	ObjectTracker.object_registered.connect(_on_object_registered)
	EventBus.eat_requested.connect(_on_eat_requested)
	EventBus.object_launched.connect(_on_object_launched)
	EventBus.cloud_formed.connect(_on_cloud_formed)
	_detach_left = detach_interval


## Parts the next cloud needs: [member cloud_threshold_count] plus [member cloud_threshold_step] for
## every cloud formed so far.
func get_cloud_threshold() -> int:
	return cloud_threshold_count + cloud_threshold_step * clouds_formed


## Counts the cloud, then (in the request queue, not inside this signal) refreshes every other
## sculpture so its cloud progress shows the higher target at once.
func _on_cloud_formed(_mass: SculptureMass) -> void:
	clouds_formed += 1
	if cloud_threshold_step > 0:
		_requests.append(_refresh_masses)


func _refresh_masses() -> void:
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if mass and not mass.is_cloud and not mass.is_queued_for_deletion():
			mass.refresh()


func _physics_process(delta: float) -> void:
	_time += delta
	_update_launch_grace()
	_update_split_pairs()
	_update_detaching(delta)
	if _requests.is_empty():
		return
	var batch := _requests
	_requests = []
	for request in batch:
		request.call()
	_became_this_batch.clear()


## Dev cheat F10 (plan 2026-12-08-progress-grid): fuses a random [constant CHEAT_MIN_OBJECTS]–
## [constant CHEAT_MAX_OBJECTS] catalog objects at [param at] into a new sculpture, some of them grown
## from a few copies, and turns it into a cloud now. It's recorded in the CloudLog like any cloud, so the
## progress overlay can be looked at quickly. Returns the cloud, or null when it couldn't make one.
func form_random_cloud(at: Vector3) -> SculptureMass:
	var mass := _make_cheat_sculpture(at, randi_range(CHEAT_MIN_OBJECTS, CHEAT_MAX_OBJECTS))
	if mass:
		mass.force_cloud()
	return mass


## Spawns [param count] random catalog objects in a row at [param at], grows some of them
## ([constant CHEAT_GROW_CHANCE]) from up to [constant CHEAT_MAX_COPIES] copies, and fuses them into a
## new sculpture.
func _make_cheat_sculpture(at: Vector3, count: int) -> SculptureMass:
	var catalog := load(CHEAT_CATALOG) as ObjectCatalog
	if catalog == null:
		return null
	var mass := _create_mass(at)
	if mass == null:
		return null
	var previous: MassPiece = null
	for i in count:
		var entry := catalog.pick_random()
		if entry == null or entry.scene == null:
			continue
		var body := entry.scene.instantiate() as RigidBody3D
		if body == null:
			continue
		body.gravity_scale = 0.0
		EventBus.spawn_requested.emit(body)
		body.global_position = at + Vector3((i - (count - 1) * 0.5) * 3.0, 0.0, 0.0)
		ObjectTracker.register_object(body)
		if randf() < CHEAT_GROW_CHANCE:
			var parts := ObjectParts.of(body)
			var old_size := parts.get_size()
			for copy in randi_range(1, CHEAT_MAX_COPIES - 1):
				parts.absorb(ObjectParts.new(old_size, parts.part_mass), combine_size_mode)
			_apply_size(body, old_size)
		previous = _fuse(body, mass, previous)
	if mass.pieces.is_empty():
		mass.queue_free()
		return null
	return mass


func request_break_off(piece: MassPiece) -> void:
	_requests.append(_process_break_off.bind(piece))


## Seconds since [param mass] last gained or lost an object, as far as detaching knows (0 for one it
## hasn't seen yet).
func get_unchanged_time(mass: SculptureMass) -> float:
	var record: Array = _mass_changes.get(mass, [])
	return _time - float(record[1]) if not record.is_empty() else 0.0


## Notes every sculpture's changes, and every [member detach_interval] lets each one left unchanged
## for [member detach_settle_time] go of its last-added object. Its own detaching doesn't count as a
## change, so a settled sculpture keeps shedding one object per interval.
func _update_detaching(delta: float) -> void:
	if detach_interval <= 0.0:
		return
	var live: Array[SculptureMass] = []
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if not _is_live_mass(mass) or mass.is_cloud:
			continue
		live.append(mass)
		var count := mass.get_part_count()
		var record: Array = _mass_changes.get(mass, [])
		if record.is_empty() or int(record[0]) != count:
			_mass_changes[mass] = [count, _time]
	for mass in _mass_changes.keys():
		if not is_instance_valid(mass) or not live.has(mass):
			_mass_changes.erase(mass)
	_detach_left = minf(_detach_left, detach_interval) - delta
	if _detach_left > 0.0:
		return
	_detach_left = detach_interval
	for mass in live:
		if get_unchanged_time(mass) < detach_settle_time or mass.pieces.is_empty():
			continue
		var piece: MassPiece = mass.pieces[-1]
		_process_break_off(piece)
		if is_instance_valid(mass) and not mass.is_queued_for_deletion():
			_mass_changes[mass] = [mass.get_part_count(), _mass_changes[mass][1]]


# ==============================================================================
# CONTACTS (physics callbacks: only record and queue)
# ==============================================================================

func _on_object_registered(obj: Node3D) -> void:
	var body := obj as RigidBody3D
	if body == null or body is SculptureMass or body.has_meta(HITS_META):
		return
	body.set_meta(HITS_META, 0)
	body.contact_monitor = true
	body.max_contacts_reported = maxi(body.max_contacts_reported, LOOSE_CONTACTS_REPORTED)
	body.body_entered.connect(_on_loose_body_entered.bind(body))
	body.body_shape_entered.connect(_on_loose_body_shape_entered.bind(body))


func _on_loose_body_shape_entered(_body_rid: RID, other: Node, other_shape_index: int, _local_shape_index: int, body: RigidBody3D) -> void:
	# Remember which fused object was hit, so the object links to it when it fuses.
	var other_mass := other as SculptureMass
	if other_mass:
		var piece := other_mass.get_piece_for_shape_index(other_shape_index)
		if piece:
			body.set_meta(TOUCHED_META, piece)


func _on_loose_body_entered(other: Node, body: RigidBody3D) -> void:
	if not _is_fuse_partner(other):
		return
	# Neither side sticks while either is fresh from the launcher.
	if _launch_grace.has(body) or _launch_grace.has(other):
		return
	if Time.get_ticks_msec() < int(body.get_meta(FUSE_BLOCKED_UNTIL_META, 0)):
		return
	var hits := int(body.get_meta(HITS_META, 0)) + 1
	body.set_meta(HITS_META, hits)
	EventBus.object_hit.emit(body, other)
	if hits >= hits_to_fuse:
		_requests.append(_process_fuse.bind(body, other))


func _on_mass_body_shape_entered(_body_rid: RID, other: Node, other_shape_index: int, local_shape_index: int, mass: SculptureMass) -> void:
	# Loose objects report their own hits; masses only look for other masses.
	var other_mass := other as SculptureMass
	if other_mass == null:
		return
	var mine := mass.get_piece_for_shape_index(local_shape_index)
	var theirs := other_mass.get_piece_for_shape_index(other_shape_index)
	if mine and theirs:
		_requests.append(_process_merge.bind(mine, theirs))


func _on_eat_requested(actor: Node3D, obj: Node3D) -> void:
	_requests.append(_process_eat.bind(obj, actor))


func _on_object_launched(obj: RigidBody3D) -> void:
	if obj == null or launch_no_stick_time <= 0.0:
		return
	var frames := ceili(launch_no_stick_time * Engine.physics_ticks_per_second)
	_launch_grace[obj] = Engine.get_physics_frames() + frames


## Ends the no-stick time of objects whose time is up. Contacts are only reported when they begin, so
## whatever such an object is still touching counts as a hit now.
func _update_launch_grace() -> void:
	if _launch_grace.is_empty():
		return
	var frame := Engine.get_physics_frames()
	for body: Variant in _launch_grace.keys():
		if not is_instance_valid(body):
			_launch_grace.erase(body)
		elif frame >= int(_launch_grace[body]):
			_launch_grace.erase(body)
			if _is_loose(body):
				for other in (body as RigidBody3D).get_colliding_bodies():
					_on_loose_body_entered(other, body)


## Only other objects and masses count as hits (not the ship, Zurds or the environment).
func _is_fuse_partner(other: Node) -> bool:
	if other is SculptureMass:
		return not (other as SculptureMass).is_cloud
	return other is RigidBody3D and other.has_meta(HITS_META)


# ==============================================================================
# REQUESTS (run outside physics callbacks)
# Arguments are untyped because a node may have been freed since the request was queued.
# ==============================================================================

func _process_fuse(body: Variant, other: Variant) -> void:
	if not _is_loose(body):
		return
	var loose: RigidBody3D = body
	# Follow what it hit if that fused or combined earlier in this batch.
	var target: Variant = _follow(other)
	if target == null or target == loose:
		return

	if target is MassPiece:
		if _is_live_piece(target):
			_join_mass(loose, target.mass, target)
	elif target is SculptureMass:
		var touched := _get_touched_piece(loose)
		if _is_live_mass(target):
			_join_mass(loose, target, touched if touched and touched.mass == target else null)
		elif touched:
			# The mass it hit merged into another one earlier in this batch.
			_join_mass(loose, touched.mass, touched)
	elif _is_loose(target):
		if _matches(loose, target):
			_combine_loose(loose, target)
		else:
			# Two loose objects: whichever reached the hit count pulls the other into a new mass.
			_start_mass(loose, target)


func _process_merge(piece_a: Variant, piece_b: Variant) -> void:
	var followed_a: Variant = _follow(piece_a)
	var followed_b: Variant = _follow(piece_b)
	if not _is_live_piece(followed_a) or not _is_live_piece(followed_b):
		return
	var a: MassPiece = followed_a
	var b: MassPiece = followed_b
	if a.mass == b.mass or _is_split_pair(a.mass, b.mass):
		return
	if a.mass.get_part_count() >= b.mass.get_part_count():
		_merge(a.mass, b.mass, a, b)
	else:
		_merge(b.mass, a.mass, b, a)


func _process_eat(obj: Variant, actor: Variant) -> void:
	var target: Variant = _follow(obj)
	# Sticky objects (Fly Paper) and heavy sculptures (Heavy Clouds) can't be eaten (plan
	# 2026-12-15-first-zurd-augments).
	if FlyPaper.is_sticky(target) or SculptureMass.is_heavy_piece(target):
		return
	var eater: Node3D = actor if is_instance_valid(actor) else null
	if _is_live_piece(target):
		_bite_piece(target, eater)
	elif _is_loose(target):
		_bite_loose(target, eater)


func _process_break_off(piece: Variant) -> void:
	var target: Variant = _follow(piece)
	if not _is_live_piece(target):
		return
	var hit: MassPiece = target
	var mass := hit.mass
	var broken: Array[RigidBody3D] = []
	var body := _detach(hit)
	if body:
		broken.append(body)
	broken.append_array(_settle(mass))
	EventBus.objects_broken_off.emit(mass, broken)


# ==============================================================================
# MASS OPERATIONS
# ==============================================================================

func _start_mass(a: RigidBody3D, b: RigidBody3D) -> void:
	var mass := _create_mass((a.global_position + b.global_position) * 0.5)
	if mass == null:
		return
	var first := _fuse(a, mass, null)
	_fuse(b, mass, first)


func _create_mass(at: Vector3) -> SculptureMass:
	if mass_scene == null:
		push_error("MassManager: No mass_scene assigned.")
		return null
	var instance := mass_scene.instantiate()
	var mass := instance as SculptureMass
	if mass == null:
		push_error("MassManager: mass_scene root must be a SculptureMass.")
		instance.free()
		return null

	mass.manager = self
	mass.linear_damp = mass_linear_damp
	mass.angular_damp = mass_angular_damp
	EventBus.spawn_requested.emit(mass)
	if not mass.is_inside_tree():
		push_warning("MassManager: No world picked up the spawn request.")
		mass.free()
		return null

	mass.global_position = at
	mass.body_shape_entered.connect(_on_mass_body_shape_entered.bind(mass))
	return mass


## [param body] reached its hit count against [param mass] (Design Doc §4.1, §4.10). It combines
## with a matching fused object it's touching, preferring [param touched] (the one it hit), or else
## fuses.
func _join_mass(body: RigidBody3D, mass: SculptureMass, touched: MassPiece) -> void:
	var matching := _find_matching_piece(body, mass, touched)
	if matching:
		_combine_into_piece(body, matching)
	else:
		_fuse(body, mass, touched)


func _find_matching_piece(body: RigidBody3D, mass: SculptureMass, touched: MassPiece) -> MassPiece:
	if touched and _matches(body, touched):
		return touched
	if not mass.pieces.any(_matches.bind(body)):
		return null
	for piece in _find_touching_pieces(body, mass):
		if _matches(body, piece):
			return piece
	return null


## Fuses [param body] into [param mass] and frees the body (Design Doc §4.1). [param touched] is the
## fused object it hit, if known.
func _fuse(body: RigidBody3D, mass: SculptureMass, touched: MassPiece) -> MassPiece:
	var neighbors := _find_touching_pieces(body, mass)
	if touched and touched.mass == mass and not neighbors.has(touched):
		neighbors.append(touched)
	if neighbors.is_empty() and not mass.pieces.is_empty():
		# Always link to something, so the structure stays connected.
		neighbors.append(mass.get_closest_piece(body.global_position))

	var old_center := mass.get_global_center_of_mass()
	var hit_velocity := body.linear_velocity - mass.linear_velocity
	var reduced_weight := _take_momentum(mass, body)

	var piece := mass.add_piece(body)
	for neighbor in neighbors:
		piece.link(neighbor)
	_became_this_batch[body] = piece
	body.queue_free()

	ObjectTracker.register_object(piece)
	EventBus.object_fused.emit(mass, piece)
	if body.has_meta(LaunchObjectComponent.LAUNCHED_META):
		mass.has_launched_object = true
		EventBus.launched_object_joined.emit(mass)
	mass.refresh()
	_spin_from_hit(mass, piece.get_center() - old_center, hit_velocity, reduced_weight)
	return piece


## Changes [param mass]'s velocity for [param body] joining it: the weighted average of the two
## (Design Doc §4.1, §5), with the body's weight (its parts) scaled by [member fuse_push]. Returns
## the pair's reduced weight, for [method _spin_from_hit].
func _take_momentum(mass: SculptureMass, body: RigidBody3D) -> float:
	if mass.pieces.is_empty():
		mass.linear_velocity = body.linear_velocity
		return 0.0
	var mass_weight := mass.get_part_count() * object_mass
	# A mass with one object is two loose objects meeting, so neither pushes harder.
	var push := fuse_push if mass.pieces.size() > 1 else 1.0
	var incoming := ObjectParts.of(body).count() * object_mass * push
	mass.linear_velocity += (body.linear_velocity - mass.linear_velocity) * incoming / (mass_weight + incoming)
	return mass_weight * incoming / (mass_weight + incoming)


## Spins [param mass] for an object that joined it [param offset] from its old centre of mass, moving
## at [param hit_velocity] relative to it. For two bodies that stick together, the spin about the new
## centre is offset × hit_velocity × [param reduced_weight] (the two-body reduced mass).
func _spin_from_hit(mass: SculptureMass, offset: Vector3, hit_velocity: Vector3, reduced_weight: float) -> void:
	if fuse_spin <= 0.0 or reduced_weight <= 0.0 or mass.is_cloud:
		return
	var inertia := mass.get_inertia_estimate()
	if inertia <= 0.0:
		return
	mass.angular_velocity += offset.cross(hit_velocity) * reduced_weight * fuse_spin / inertia


## Moves every piece of [param absorb] into [param keep] (Design Doc §4.2). [param a] and [param b]
## are the pieces that touched; they become linked, and combine if they're the same kind of object.
func _merge(keep: SculptureMass, absorb: SculptureMass, a: MassPiece, b: MassPiece) -> void:
	var keep_weight := keep.get_part_count() * object_mass
	var absorb_weight := absorb.get_part_count() * object_mass
	keep.linear_velocity = (keep.linear_velocity * keep_weight + absorb.linear_velocity * absorb_weight) / (keep_weight + absorb_weight)

	var absorbed_count := absorb.get_part_count()
	keep.has_launched_object = keep.has_launched_object or absorb.has_launched_object
	# Only two split-offs together stay a split-off (plan 2026-12-13-cut-branches-stay).
	keep.split_off = keep.split_off and absorb.split_off
	for piece in absorb.pieces.duplicate():
		keep.adopt_piece(piece)
		# Reparenting takes the piece out of the tree, which drops it from the tracker.
		ObjectTracker.register_object(piece)
	a.link(b)
	absorb.queue_free()

	EventBus.masses_merged.emit(keep, absorbed_count)
	keep.refresh()
	if _matches(a, b) and _is_live_mass(keep):
		_combine_pieces(a, b)


# ==============================================================================
# COMBINING (Design Doc §4.10)
# ==============================================================================

## Combines two matching loose objects: the bigger one stays where it is, takes the other's parts
## and grows, and the other is freed.
func _combine_loose(a: RigidBody3D, b: RigidBody3D) -> void:
	var keep := a
	var absorb := b
	if ObjectParts.of(b).is_bigger_than(ObjectParts.of(a)):
		keep = b
		absorb = a
	var keep_parts := ObjectParts.of(keep)
	var absorb_parts := ObjectParts.of(absorb)

	# Momentum: the weighted average of the two, as in fusing (Design Doc §4.1).
	var keep_weight := keep_parts.get_mass()
	var absorb_weight := absorb_parts.get_mass()
	var total := keep_weight + absorb_weight
	keep.linear_velocity = (keep.linear_velocity * keep_weight + absorb.linear_velocity * absorb_weight) / total
	keep.angular_velocity = (keep.angular_velocity * keep_weight + absorb.angular_velocity * absorb_weight) / total

	var old_size := keep_parts.get_size()
	keep_parts.absorb(absorb_parts, combine_size_mode)
	# A launched object combined into another still counts as launched, for the HUD's markers.
	if absorb.has_meta(LaunchObjectComponent.LAUNCHED_META):
		keep.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	keep.set_meta(HITS_META, 0)
	FlyPaper.carry(absorb, keep)
	keep.remove_meta(TOUCHED_META)
	_became_this_batch[absorb] = keep
	absorb.queue_free()

	_apply_size(keep, old_size)
	EventBus.objects_combined.emit(keep, absorb_parts.count())
	if keep_parts.count() >= get_cloud_threshold():
		_cloud_from_loose(keep)


## Turns loose [param body], an object grown from copies of one asset to the cloud threshold, into a
## cloud by itself (Design Doc §4.10: a combined object counts for cloud progress loose or in a mass;
## plan 2026-12-07-grown-object-clouds): a sculpture of just this object, which becomes a cloud as it
## refreshes.
func _cloud_from_loose(body: RigidBody3D) -> void:
	var mass := _create_mass(body.global_position)
	if mass:
		_fuse(body, mass, null)


## Combines loose [param body] into the matching fused [param piece]: the piece takes the body's
## parts and grows in place, and the fused objects it grows into break off.
func _combine_into_piece(body: RigidBody3D, piece: MassPiece) -> void:
	var mass := piece.mass
	var body_parts := ObjectParts.of(body)
	var old_center := mass.get_global_center_of_mass()
	var hit_velocity := body.linear_velocity - mass.linear_velocity
	var reduced_weight := _take_momentum(mass, body)

	var old_size := piece.parts.get_size()
	piece.parts.absorb(body_parts, combine_size_mode)
	FlyPaper.carry(body, piece)
	_became_this_batch[body] = piece
	body.queue_free()

	_apply_size(piece, old_size)
	EventBus.objects_combined.emit(piece, body_parts.count())
	if body.has_meta(LaunchObjectComponent.LAUNCHED_META):
		piece.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
		mass.has_launched_object = true
		EventBus.launched_object_joined.emit(mass)
	_break_overlapped(piece, old_size)
	if _is_live_piece(piece):
		_spin_from_hit(mass, piece.get_center() - old_center, hit_velocity, reduced_weight)


## Combines matching fused objects [param a] and [param b] of one mass (after a merge): the bigger
## one takes the other's parts and links and grows in place, and the other is removed.
func _combine_pieces(a: MassPiece, b: MassPiece) -> void:
	var keep := a
	var absorb := b
	if b.parts.is_bigger_than(a.parts):
		keep = b
		absorb = a
	var old_size := keep.parts.get_size()
	var absorbed_parts := absorb.parts.count()
	keep.parts.absorb(absorb.parts, combine_size_mode)
	FlyPaper.carry(absorb, keep)
	if absorb.has_meta(LaunchObjectComponent.LAUNCHED_META):
		keep.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	for neighbor in absorb.neighbors:
		keep.link(neighbor)
	_became_this_batch[absorb] = keep
	keep.mass.remove_piece(absorb)

	_apply_size(keep, old_size)
	EventBus.objects_combined.emit(keep, absorbed_parts)
	_break_overlapped(keep, old_size)


## Puts [param obj] (a loose body or a fused piece) at its parts' size after it was [param old_size].
## Collision shapes and visuals change at once; SculptureFx animates the visuals.
func _apply_size(obj: Node3D, old_size: float) -> void:
	var new_size: float
	var piece := obj as MassPiece
	if piece:
		new_size = piece.parts.get_size()
		piece.resize(old_size, new_size)
	else:
		var body := obj as RigidBody3D
		var parts := ObjectParts.of(body)
		new_size = parts.get_size()
		ObjectParts.resize_children(body, old_size, new_size)
		body.mass = parts.get_mass()
	EventBus.object_resized.emit(obj, old_size, new_size)


## Breaks off the fused objects that [param piece] pushes into after growing from [param old_size],
## pushed away from it, then settles the mass (Design Doc §4.8).
func _break_overlapped(piece: MassPiece, old_size: float) -> void:
	var mass := piece.mass
	var center := piece.get_center()
	var broken: Array[RigidBody3D] = []
	for other in _find_grown_into(piece, old_size):
		var body := _detach(other, center)
		if body:
			broken.append(body)
	broken.append_array(_settle(mass))
	if not broken.is_empty():
		EventBus.objects_broken_off.emit(mass, broken)


## Fused objects of [param piece]'s mass that it now pushes into by more than
## [member growth_break_depth], but didn't at [param old_size].
func _find_grown_into(piece: MassPiece, old_size: float) -> Array[MassPiece]:
	var old_boxes := piece.get_boxes(old_size)
	var new_boxes := piece.get_boxes(piece.parts.get_size())
	var found: Array[MassPiece] = []
	for other in piece.mass.pieces:
		if other == piece:
			continue
		var other_boxes := other.get_boxes(other.parts.get_size())
		if (MassPiece.get_overlap(new_boxes, other_boxes) > growth_break_depth
				and MassPiece.get_overlap(old_boxes, other_boxes) <= growth_break_depth):
			found.append(other)
	return found


## True when [param a] and [param b] are the same kind of object: the same model, at any size. Each
## is a loose body or a fused piece.
func _matches(a: Node, b: Node) -> bool:
	var path := _get_scene_path(a)
	return not path.is_empty() and path == _get_scene_path(b)


func _get_scene_path(obj: Node) -> String:
	var piece := obj as MassPiece
	return piece.source_scene_path if piece else obj.scene_file_path


# ==============================================================================
# EATING (Design Doc §4.5)
# ==============================================================================

## A Zurd's bite out of fused [param piece]: one part of a combined object, which shrinks back a
## step and keeps its links, or the whole object, which may drop its dependents.
func _bite_piece(piece: MassPiece, eater: Node3D) -> void:
	var mass := piece.mass
	EventBus.object_eaten.emit(eater, piece, mass)
	if piece.parts.count() > 1:
		var old_size := piece.parts.get_size()
		piece.parts.remove_last()
		_apply_size(piece, old_size)
		mass.refresh()
	else:
		mass.remove_piece(piece)
		_settle(mass)


## A Zurd's bite out of loose [param body]: one part of a combined object, which shrinks back a
## step, or the whole object.
func _bite_loose(body: RigidBody3D, eater: Node3D) -> void:
	EventBus.object_eaten.emit(eater, body, null)
	var parts := ObjectParts.of(body)
	if parts.count() > 1:
		var old_size := parts.get_size()
		parts.remove_last()
		_apply_size(body, old_size)
	else:
		body.queue_free()


# ==============================================================================
# BREAKING OFF
# ==============================================================================

## Takes [param piece] out of its mass and puts a loose copy of the object in its place, moving with
## the mass's velocity at that point plus [member detach_speed] away from [param push_from], or from
## the mass's centre when that's null (Design Doc §4.6, §5).
func _detach(piece: MassPiece, push_from: Variant = null) -> RigidBody3D:
	var mass := piece.mass
	var center := piece.get_center()
	var velocity := mass.get_point_velocity(center)
	var origin: Vector3 = mass.get_global_center_of_mass() if push_from == null else push_from
	var away := center - origin
	if away.length_squared() > 0.0001:
		velocity += away.normalized() * detach_speed
	var spin := mass.angular_velocity
	var xform := piece.global_transform.orthonormalized()

	mass.remove_piece(piece)
	return _spawn_loose(piece, xform, velocity, spin)


func _spawn_loose(piece: MassPiece, xform: Transform3D, velocity: Vector3, spin: Vector3) -> RigidBody3D:
	if piece.source_scene_path.is_empty():
		push_warning("MassManager: Can't rebuild '%s' as a loose object; it has no scene file." % piece.name)
		return null
	var scene := load(piece.source_scene_path) as PackedScene
	if scene == null:
		push_error("MassManager: Failed to load '%s'." % piece.source_scene_path)
		return null
	var instance := scene.instantiate()
	var body := instance as RigidBody3D
	if body == null:
		push_error("MassManager: '%s' root must be a RigidBody3D." % piece.source_scene_path)
		instance.free()
		return null

	piece.restore_body(body)
	EventBus.spawn_requested.emit(body)
	if not body.is_inside_tree():
		push_warning("MassManager: No world picked up the spawn request.")
		body.free()
		return null

	body.global_transform = xform
	body.linear_velocity = velocity
	body.angular_velocity = spin
	if refuse_delay > 0.0:
		body.set_meta(FUSE_BLOCKED_UNTIL_META, Time.get_ticks_msec() + int(refuse_delay * 1000.0))
	ObjectTracker.register_object(body)
	return body


## Cleans up [param mass] after pieces left it (Design Doc §4.8). Chunks that are no longer connected
## to the largest one leave it: a chunk of two or more objects as its own sculpture ([method _split_off],
## plan 2026-12-13-cut-branches-stay), a single object as a loose one. A one-object remnant becomes
## loose, and an empty mass is freed. Returns the objects that became loose.
func _settle(mass: SculptureMass) -> Array[RigidBody3D]:
	var loose: Array[RigidBody3D] = []
	var chunks := mass.get_chunks()
	for i in range(1, chunks.size()):
		if chunks[i].size() >= 2 and _split_off(mass, chunks[i]):
			continue
		for piece in chunks[i]:
			var body := _detach(piece)
			if body:
				loose.append(body)

	if mass.pieces.size() == 1:
		var body := _detach(mass.pieces[0])
		if body:
			loose.append(body)

	if mass.pieces.is_empty():
		mass.queue_free()
	else:
		mass.refresh()
	return loose


## Moves [param group] (pieces of [param mass] no longer connected to its largest chunk) into a new
## sculpture of their own, moving with [param mass]'s velocity at their middle plus
## [member detach_speed] away from its centre. It doesn't lure Zurds (a split isn't a stage reached), and
## the two may not merge for [member split_merge_delay]. False if no mass could be made.
func _split_off(mass: SculptureMass, group: Array) -> bool:
	var middle := Vector3.ZERO
	for piece: MassPiece in group:
		middle += piece.get_center()
	middle /= group.size()
	var velocity := mass.get_point_velocity(middle)
	var away := middle - mass.get_global_center_of_mass()
	if away.length_squared() > 0.0001:
		velocity += away.normalized() * detach_speed
	var split := _create_mass(middle)
	if split == null:
		return false
	split.split_off = true
	for piece: MassPiece in group:
		split.adopt_piece(piece)
		# Reparenting takes the piece out of the tree, which drops it from the tracker.
		ObjectTracker.register_object(piece)
		if piece.has_meta(LaunchObjectComponent.LAUNCHED_META):
			split.has_launched_object = true
	split.linear_velocity = velocity
	split.angular_velocity = mass.angular_velocity
	split.refresh()
	_split_pairs.append([split, mass, _time + split_merge_delay])
	EventBus.mass_split.emit(mass, split)
	return true


## True while [param a] and [param b] are the two halves of a split that may not merge yet.
func _is_split_pair(a: SculptureMass, b: SculptureMass) -> bool:
	for pair: Array in _split_pairs:
		if (pair[0] == a and pair[1] == b) or (pair[0] == b and pair[1] == a):
			return true
	return false


## Ends the halves' wait once [member split_merge_delay] is up. Contacts are only reported when they
## begin, so halves still touching then merge now.
func _update_split_pairs() -> void:
	for i in range(_split_pairs.size() - 1, -1, -1):
		var pair: Array = _split_pairs[i]
		if not _is_live_mass(pair[0]) or not _is_live_mass(pair[1]):
			_split_pairs.remove_at(i)
			continue
		if _time < float(pair[2]):
			continue
		_split_pairs.remove_at(i)
		var split: SculptureMass = pair[0]
		var other: SculptureMass = pair[1]
		if split.is_cloud or other.is_cloud or not split.get_colliding_bodies().has(other):
			continue
		var mine := split.get_closest_piece(other.get_global_center_of_mass())
		var theirs := other.get_closest_piece(mine.get_center()) if mine else null
		if mine and theirs:
			_requests.append(_process_merge.bind(mine, theirs))


# ==============================================================================
# HELPERS
# ==============================================================================

## Fused objects of [param mass] that [param body] is touching (Design Doc §4.8: each fused object
## remembers what it was touching when it fused).
func _find_touching_pieces(body: RigidBody3D, mass: SculptureMass) -> Array[MassPiece]:
	var found: Array[MassPiece] = []
	var space := body.get_world_3d().direct_space_state
	for child in body.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.shape == null or shape_node.disabled:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape_node.shape
		query.transform = shape_node.global_transform
		query.margin = neighbor_margin
		query.collision_mask = mass.collision_layer
		query.exclude = [body.get_rid()]
		for result in space.intersect_shape(query, 32):
			if result.collider != mass:
				continue
			var piece := mass.get_piece_for_shape_index(result.shape)
			if piece and not found.has(piece):
				found.append(piece)
	return found


func _get_touched_piece(body: RigidBody3D) -> MassPiece:
	if not body.has_meta(TOUCHED_META):
		return null
	var piece: Variant = body.get_meta(TOUCHED_META)
	if _is_live_piece(piece):
		return piece
	return null


## What [param obj] became if it fused or combined earlier in this batch, or [param obj] itself;
## null if it was freed.
func _follow(obj: Variant) -> Variant:
	if not is_instance_valid(obj):
		return null
	while _became_this_batch.has(obj):
		obj = _became_this_batch[obj]
	return obj


func _is_loose(body: Variant) -> bool:
	return (is_instance_valid(body) and body is RigidBody3D and body.has_meta(HITS_META)
			and body.is_inside_tree() and not body.is_queued_for_deletion()
			and not _became_this_batch.has(body))


func _is_live_mass(mass: Variant) -> bool:
	return (is_instance_valid(mass) and mass is SculptureMass and mass.is_inside_tree()
			and not mass.is_queued_for_deletion() and not mass.is_cloud)


func _is_live_piece(piece: Variant) -> bool:
	return (is_instance_valid(piece) and piece is MassPiece and piece.is_inside_tree()
			and not piece.is_queued_for_deletion() and _is_live_mass(piece.mass))
