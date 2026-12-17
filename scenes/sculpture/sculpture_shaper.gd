class_name SculptureShaper
extends Node

## Targets on sculptures and the shapes they build (plan
## claude/plans/2026-12-03-sculpture-shape-targets-plan.md). They come with the objective board's ring
## card (plan claude/plans/2026-12-17-objective-cards-plan.md): while the board's hard card is a ring
## card, every sculpture of [member target_min_objects] objects or more has a [SculptureTarget], a ring
## floating in front of it toward the camera, at a random spot over it. A launched object flying into it
## joins the sculpture at once, and the sculpture takes a step toward the ring card's [SculptureShape]
## (a sculpture shaped under an earlier ring card turns to the new shape), a glob of objects leaning
## toward it: every object glides [member step_share] of the remaining way to its
## place ([ShapeLayout]), so each hit brings the shape closer without ever quite reaching it. Then the
## next target comes. Between hits nothing moves: a launch that misses the ring fuses where it lands.
## A sculpture keeps its hits ([member SculptureMass.shape_hits]) from card to card; the ring card is
## met when they reach its count, and the board turns the sculpture into a cloud.
## A sculpture doesn't turn into a cloud while its objects glide ([member SculptureMass.cloud_held]):
## the cloud forms when the glide ends, with everything in its step's place.
## The sculpture keeps its shape, hits and objects' tilts ([SculptureMass], [MassPiece]); this node
## keeps the targets and the glides, and checks for hits outside physics callbacks. (Cloud targets, a
## second kind of ring that turned a sculpture into a cloud, were removed on 2026-12-17: objective cards
## make the clouds now.)

## Meta on each launched object: the game time it was launched, so only fresh launches count. An
## object that breaks off a sculpture is a new body without it.
const LAUNCH_TIME_META := &"shape_launch_time"
## Each object leans at least this share of [member shape_tilt], so none lies exactly on its stroke.
const MIN_TILT_SHARE := 0.3

## Turns targets off in this world. Glides under way finish.
@export var enabled: bool = true
@export var mass_manager: MassManager
## The objective board: rings show while its hard card is a ring card, building that card's shape.
@export var board: ObjectiveBoard
@export var target_scene: PackedScene = preload("res://scenes/sculpture/sculpture_target.tscn")
## The shapes ring cards pick from. With targets on and no ring card (tests), a sculpture picks one at
## random when its first target is hit.
@export var shapes: Array[SculptureShape] = [
	preload("res://data/sculpture_shapes/bar.tres"),
	preload("res://data/sculpture_shapes/l.tres"),
	preload("res://data/sculpture_shapes/t.tres"),
	preload("res://data/sculpture_shapes/x.tres"),
	preload("res://data/sculpture_shapes/jack.tres"),
	preload("res://data/sculpture_shapes/pyramid.tres"),
	preload("res://data/sculpture_shapes/diamond.tres"),
]

@export_group("Targets")
## Objects stuck together a sculpture holds before a target appears on it, a combined object
## counting once. 2: every sculpture (one left with a single object breaks up). A lone loose object,
## even a combined one, never has a target.
@export_range(2, 100) var target_min_objects: int = 2
## Seconds after a hit before the next target appears.
@export var target_respawn_delay: float = 1.5
## The ring's width in metres, the same on every sculpture. Objects fly in only through the ring
## itself: its hit sphere is as wide.
@export var target_size: float = 5.0
## How far, in metres, the ring floats in front of the sculpture's nearest objects.
@export var target_gap: float = 1.0
## Each ring sits at a random spot in a disc facing the camera around the sculpture's centre: its
## radius is this times the sculpture's radius (how far its objects reach from its centre).
@export_range(0.0, 1.5, 0.05) var target_spread: float = 0.7
## The ring rocks like a boat on water: it tilts this far side to side (its pitch toward and away is
## 60% of it), over [member target_sway_period] seconds, bobbing [member target_bob_height] metres.
@export_range(0.0, 60.0, 0.5, "degrees") var target_sway_degrees: float = 20.0
@export var target_sway_period: float = 3.5
@export var target_bob_height: float = 0.25
## Seconds the ring takes to settle when the sculpture's radius changes (objects joining, leaving or
## gliding), rather than jumping.
@export var target_ease_time: float = 0.5
## Seconds after its launch that an object still counts when it flies into a target, at any speed.
@export var target_hit_window: float = 10.0
## Seconds a hit target takes to pop.
@export var target_pop_time: float = 0.3

@export_group("Misses")
## Misses in a row (fresh launches joining the sculpture without going through its ring) that hide
## its target: x misses hide it for the next y objects that join; a y under 0 ends its targets for
## good. A target hit resets the count. Joins while it's hidden don't count as misses.
@export var miss_steps: Array[Vector2i] = [Vector2i(2, 1), Vector2i(5, 3), Vector2i(11, -1)]
## The colour a target turns as it pops when misses hide it.
@export var target_miss_color: Color = Color(0.55, 0.55, 0.55)

@export_group("Shape")
## How much of the remaining way to its place each object glides on a hit (the object that hit the
## ring goes all the way).
@export_range(0.0, 1.0, 0.01) var step_share: float = 0.4
## Seconds each step's glide takes.
@export var step_time: float = 1.0
## Room each object takes along and across its lane, times its size: 1 lays them touching, less
## overlaps them so the glob reads as one mass.
@export var shape_spacing: float = 0.85
## How wide each stroke's bar is, times its length (about): 0 is a thin line of objects, 0.7 a
## stubby glob only leaning toward the shape. More objects make a bigger glob, not a thinner one.
@export_range(0.0, 2.0, 0.05) var stroke_boldness: float = 0.45
## Layers front to back, times the lanes side by side, in flat shapes (3D shapes keep square arms):
## 0.4 adds about one layer per two or three lanes, so a growing shape mostly grows wider and longer,
## and a little deeper, keeping its proportions (round 8).
@export_range(0.0, 2.0, 0.05) var layer_share: float = 0.4
## The most an object's longest edge leans off its stroke.
@export_range(0.0, 90.0, 0.5, "degrees") var shape_tilt: float = 15.0
## The most an object sits off its spot, times its longest edge.
@export_range(0.0, 1.0, 0.01) var shape_jitter: float = 0.0
## An object longer than this times the median longest edge of the sculpture's objects (a big combined
## one, say) sits at the shape's core, where its strokes meet, instead of stretching an arm. 0: none.
## Off for now (plan 2026-12-05-shape-arms-by-parts): the arms were laid out as if the core weren't
## there, so a big core swallowed them. Big objects sit at their arms' tips instead (see
## [ShapeLayout]). Kept to try again with room made around it.
@export_range(0.0, 10.0, 0.1) var core_size: float = 0.0

## Shape targets without a ring card on the board. For tests (and sandbox scenes); nothing in the game
## sets it.
var shape_targets_on: bool = false

var _time: float = 0.0
## Objects that entered a target, checked in the next physics frame: [mass, target, body].
var _hits: Array = []
## Each sculpture's target. Keys are untyped: a sculpture may have been freed.
var _targets: Dictionary = {}
## The game time each sculpture's next target may appear.
var _next_target_times: Dictionary = {}
## The glide under way on each sculpture.
var _glides: Dictionary = {}
## True while a target hit joins its object, so that join isn't counted as a miss.
var _joining_by_hit := false


## One step's glide: each object moves and turns from [member from] to [member to] (in its sculpture's
## space) over [member SculptureShaper.step_time]. Untyped pieces: one may be eaten meanwhile.
class Glide:
	var pieces: Array = []
	var from: Array[Transform3D] = []
	var to: Array[Transform3D] = []
	var elapsed: float = 0.0


func _ready() -> void:
	EventBus.object_launched.connect(_on_object_launched)
	EventBus.object_joined.connect(_on_object_joined)
	if shapes.is_empty():
		push_warning("SculptureShaper: No shapes, so no shape targets.")


func _physics_process(delta: float) -> void:
	_time += delta
	var on := is_on()
	var hits := _hits
	_hits = []
	for hit in hits:
		_take_hit(hit[0], hit[1], hit[2])
	var live: Dictionary = {}
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		if _is_live(node):
			live[node] = true
			_update_sculpture(node as SculptureMass, on)
	_forget_gone(live)
	_update_glides(delta)


## True when shape targets appear in this world: [member enabled], a ring card on the board (or
## [member shape_targets_on]), and at least one shape.
func is_on() -> bool:
	return enabled and (shape_targets_on or get_card_shape() != null) and not shapes.is_empty() and target_scene != null


## The shape the board's ring card names, or null when its hard card isn't a ring card.
func get_card_shape() -> SculptureShape:
	if board == null or not is_instance_valid(board):
		return null
	var card := board.get_ring_card()
	return card.shape if card else null


## [param mass]'s target, or null while it has none.
func get_target(mass: SculptureMass) -> SculptureTarget:
	var target: Variant = _targets.get(mass)
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		return target
	return null


## True while [param mass]'s objects glide to a step's places.
func is_gliding(mass: SculptureMass) -> bool:
	return _glides.has(mass)


## True when [param body] flying into a target counts as a hit: a loose object launched from the ship
## no more than [member target_hit_window] seconds ago, at any speed.
func counts_as_hit(body: Variant) -> bool:
	if not is_instance_valid(body) or not body is RigidBody3D or body is SculptureMass:
		return false
	var object: RigidBody3D = body
	if not object.is_inside_tree() or object.is_queued_for_deletion() or not object.has_meta(MassManager.HITS_META):
		return false
	if not object.has_meta(LaunchObjectComponent.LAUNCHED_META) or not object.has_meta(LAUNCH_TIME_META):
		return false
	return _time - float(object.get_meta(LAUNCH_TIME_META)) <= target_hit_window


## Counts a hit on [param mass]'s target: it takes the ring card's shape (or, without one, the first hit
## picks one at random), [param body] (the object that
## hit it, if any) joins the sculpture, and every object takes a step toward its place, the object that
## joined all the way. The next target follows after [member target_respawn_delay]. The F10 cheat
## calls it without an object. Does nothing when the sculpture has no target.
func hit_target(mass: SculptureMass, body: RigidBody3D = null) -> void:
	var target := get_target(mass)
	if target == null:
		return
	var card_shape := get_card_shape()
	if card_shape and mass.shape != card_shape:
		mass.shape = card_shape
		mass.shape_origin = mass.center_of_mass
	elif mass.shape == null:
		mass.shape = shapes.pick_random()
		mass.shape_origin = mass.center_of_mass
	_targets.erase(mass)
	target.pop(target_pop_time)
	# The object joining may bring it to the cloud count: the cloud waits for the step's glide.
	mass.cloud_held = true
	var joined: MassPiece = null
	if body and mass_manager:
		_joining_by_hit = true
		joined = mass_manager.join_now(body, mass)
		_joining_by_hit = false
	mass.target_misses = 0
	mass.shape_hits += 1
	EventBus.sculpture_target_hit.emit(mass, mass.shape_hits)
	if _is_live(mass):
		_step(mass, step_share, joined)
		_next_target_times[mass] = _time + target_respawn_delay
	if not _glides.has(mass):
		_release_cloud(mass)


## The F10 cheat: counts a hit on the target nearest [param point], without an object. Returns its
## sculpture, or null when no sculpture has a target.
func hit_nearest_target(point: Vector3) -> SculptureMass:
	var nearest: SculptureTarget = null
	var nearest_mass: SculptureMass = null
	for mass: Variant in _targets.keys():
		if not _is_live(mass):
			continue
		var target := get_target(mass)
		if target and (nearest == null or target.global_position.distance_squared_to(point) < nearest.global_position.distance_squared_to(point)):
			nearest = target
			nearest_mass = mass
	if nearest == null:
		return null
	hit_target(nearest_mass)
	return nearest_mass


## The places of [param mass]'s objects in its shape now (null while it has no shape), in its
## [member SculptureMass.pieces] order. Rolls the tilt and offset of any object that hasn't them yet.
func make_layout(mass: SculptureMass) -> ShapeLayout:
	if mass.shape == null:
		return null
	var items: Array[ShapeLayout.Item] = []
	for piece in mass.pieces:
		if piece.shape_tilt == Vector2.ZERO:
			piece.shape_tilt = Vector2(deg_to_rad(shape_tilt) * randf_range(MIN_TILT_SHARE, 1.0), randf() * TAU)
			piece.shape_offset = _random_in_ball() * shape_jitter
		var xform := piece.get_layout_transform()
		items.append(ShapeLayout.Item.new(xform.origin, xform.basis, piece.get_layout_size(), piece.shape_tilt, piece.shape_offset))
	return ShapeLayout.lay_out(mass.shape, items, mass.shape_origin, shape_spacing, stroke_boldness, layer_share, core_size)


## A random point in a ball of radius 1, spread evenly.
static func _random_in_ball() -> Vector3:
	var direction := Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0))
	if direction.length_squared() < 0.000001:
		return Vector3.ZERO
	return direction.normalized() * pow(randf(), 1.0 / 3.0)


# ==============================================================================
# TARGETS
# ==============================================================================

func _update_sculpture(mass: SculptureMass, on: bool) -> void:
	if not on:
		_remove_target(mass)
		return
	if mass.pieces.size() < target_min_objects or mass.targets_ended or mass.target_hidden_joins > 0:
		_remove_target(mass)
		return
	var target := get_target(mass)
	if target == null:
		if _time < float(_next_target_times.get(mass, 0.0)):
			return
		var color_shape: SculptureShape = get_card_shape()
		if color_shape == null:
			color_shape = mass.shape if mass.shape else shapes[0]
		target = _add_target(mass, target_scene, color_shape.target_color)
		if target == null:
			return
		_targets[mass] = target
	_place_target(mass, target, get_physics_process_delta_time())


## A new ring of [param scene] on [param mass], in [param color], at a random spot over it.
func _add_target(mass: SculptureMass, scene: PackedScene, color: Color) -> SculptureTarget:
	var target := scene.instantiate() as SculptureTarget
	if target == null:
		push_error("SculptureShaper: a target scene's root must be a SculptureTarget.")
		return null
	var angle := randf() * TAU
	target.spot = Vector2(cos(angle), sin(angle)) * sqrt(randf())
	target.sway_angle = deg_to_rad(target_sway_degrees)
	target.sway_period = target_sway_period
	target.bob_height = target_bob_height
	mass.add_child(target)
	target.set_color(color)
	target.area.body_entered.connect(_on_target_body_entered.bind(mass, target))
	return target


## Puts the ring in front of the sculpture toward the camera, at its own size, at its
## [member SculptureTarget.spot] in a disc facing the camera. It's measured by the sculpture's radius
## ([method get_radius]), which its spin doesn't change, so the ring follows the sculpture's position
## but not its turning (round 7: measuring the reach toward the camera made it jitter). A changed radius
## is eased into over [member target_ease_time]. Runs every physics frame.
func _place_target(mass: SculptureMass, target: SculptureTarget, delta: float) -> void:
	var centre := mass.global_transform * mass.center_of_mass
	var direction := _get_viewer_position(centre) - centre
	direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector3.UP
	var radius := get_radius(mass)
	if target.radius < 0.0 or target_ease_time <= 0.0:
		target.radius = radius
	else:
		# Most of the way over the ease time.
		target.radius = lerpf(target.radius, radius, 1.0 - exp(-delta * 3.0 / target_ease_time))
	# The disc's axes as the players see it: right and up on screen.
	var right := Vector3.UP.cross(direction)
	right = right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
	var up := direction.cross(right)
	var spot := target.spot * target.radius * target_spread
	target.width = target_size
	var position := centre + direction * (target.radius + target_gap) + right * spot.x + up * spot.y
	if not target.global_position.is_equal_approx(position):
		target.global_position = position
	target.face_camera()


## How far [param mass]'s objects reach from its centre, in any direction: the furthest middle plus
## half that object's longest edge. Turning the sculpture doesn't change it.
func get_radius(mass: SculptureMass) -> float:
	var radius := 0.0
	for piece in mass.pieces:
		var size := piece.get_layout_size()
		var out := piece.get_layout_transform().origin - mass.center_of_mass
		radius = maxf(radius, out.length() + maxf(size.x, maxf(size.y, size.z)) * 0.5)
	return radius


## Where the players look from: the camera, else the ship, else straight above [param fallback].
func _get_viewer_position(fallback: Vector3) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera:
		return camera.global_position
	var ship := get_tree().get_first_node_in_group(PlayerShip.GROUP) as Node3D
	if ship:
		return ship.global_position
	return fallback + Vector3.UP


func _remove_target(mass: Variant) -> void:
	var target: Variant = _targets.get(mass)
	_targets.erase(mass)
	if is_instance_valid(target) and not target.is_queued_for_deletion():
		target.queue_free()


## Physics callback: only notes the object; it's checked in the next [method _physics_process].
func _on_target_body_entered(body: Node3D, mass: SculptureMass, target: SculptureTarget) -> void:
	if not body is SculptureMass:
		_hits.append([mass, target, body])


## Untyped arguments: the sculpture, its target or the object may be gone since the physics callback.
func _take_hit(mass: Variant, target: Variant, body: Variant) -> void:
	if not _is_live(mass) or not counts_as_hit(body):
		return
	if is_on() and get_target(mass) == target:
		hit_target(mass, body)


## Counts the shape target's misses.
func _on_object_joined(mass: SculptureMass, body: RigidBody3D) -> void:
	if not is_instance_valid(mass):
		return
	_count_shape_join(mass, body)


## Counts a miss when a fresh launch joins a sculpture with a target without going through it, and
## counts down a hidden target's joins (see [member miss_steps]).
func _count_shape_join(mass: SculptureMass, body: RigidBody3D) -> void:
	if _joining_by_hit or mass.targets_ended:
		return
	if mass.target_hidden_joins > 0:
		mass.target_hidden_joins -= 1
		return
	var target := get_target(mass)
	if target == null or not _is_fresh_launch(body):
		return
	mass.target_misses += 1
	for step in miss_steps:
		if mass.target_misses == step.x:
			if step.y < 0:
				mass.targets_ended = true
			else:
				mass.target_hidden_joins = step.y
			_targets.erase(mass)
			target.pop(target_pop_time, target_miss_color)
			return


## True when [param body] was launched from the ship no more than [member target_hit_window] ago.
func _is_fresh_launch(body: Variant) -> bool:
	if not is_instance_valid(body) or not body is Node:
		return false
	var object: Node = body
	if not object.has_meta(LaunchObjectComponent.LAUNCHED_META) or not object.has_meta(LAUNCH_TIME_META):
		return false
	return _time - float(object.get_meta(LAUNCH_TIME_META)) <= target_hit_window


func _on_object_launched(obj: RigidBody3D) -> void:
	if is_instance_valid(obj):
		obj.set_meta(LAUNCH_TIME_META, _time)


# ==============================================================================
# STEPS AND GLIDES
# ==============================================================================

## Starts every object of [param mass] gliding [param amount] of the way to its place in the shape
## ([param joined] all the way).
func _step(mass: SculptureMass, amount: float, joined: MassPiece = null) -> void:
	var layout := make_layout(mass)
	if layout == null or layout.places.size() != mass.pieces.size():
		return
	var glide := Glide.new()
	for index in mass.pieces.size():
		var piece := mass.pieces[index]
		var from := piece.get_layout_transform()
		var place := layout.places[index]
		var share := 1.0 if piece == joined else amount
		glide.pieces.append(piece)
		glide.from.append(from)
		glide.to.append(Transform3D(from.basis.slerp(place.basis, share), from.origin.lerp(place.origin, share)))
	_glides[mass] = glide
	mass.cloud_held = true


func _update_glides(delta: float) -> void:
	for mass: Variant in _glides.keys():
		if not _is_live(mass):
			_glides.erase(mass)
			if is_instance_valid(mass):
				(mass as SculptureMass).cloud_held = false
			continue
		var glide: Glide = _glides[mass]
		glide.elapsed += delta
		var progress := clampf(glide.elapsed / maxf(step_time, 0.001), 0.0, 1.0)
		var eased := smoothstep(0.0, 1.0, progress)
		for index in glide.pieces.size():
			var piece: Variant = glide.pieces[index]
			if not is_instance_valid(piece) or piece.mass != mass:
				continue
			var from := glide.from[index]
			var to := glide.to[index]
			(piece as MassPiece).set_layout_transform(Transform3D(from.basis.slerp(to.basis, eased), from.origin.lerp(to.origin, eased)))
		if progress >= 1.0:
			_glides.erase(mass)
			_release_cloud(mass)


## Lets [param mass] become a cloud again, and refreshes it: it turns into one now if it reached the
## cloud count meanwhile.
func _release_cloud(mass: SculptureMass) -> void:
	mass.cloud_held = false
	if _is_live(mass):
		mass.refresh()


## Drops what this node keeps for sculptures that are gone or became clouds.
func _forget_gone(live: Dictionary) -> void:
	for mass: Variant in _targets.keys():
		if not live.has(mass):
			_remove_target(mass)
	for mass: Variant in _next_target_times.keys():
		if not live.has(mass):
			_next_target_times.erase(mass)


func _is_live(mass: Variant) -> bool:
	return (is_instance_valid(mass) and mass is SculptureMass and mass.is_inside_tree()
			and not mass.is_queued_for_deletion() and not mass.is_cloud and not mass.pieces.is_empty())
