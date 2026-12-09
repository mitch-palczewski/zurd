class_name SculptureJiggle
extends Node

## Nearing a cloud shows as a jiggle (plan 2026-12-08-jiggle-colour-card; it replaced the colour
## drain): once a sculpture is [member jiggle_start] of the way to a cloud, some of its objects
## quickly swell and shrink, as if those parts were vibrating. The jiggle grows stronger and spreads to
## more objects as the cloud nears, and the jiggling objects take turns: every [member swap_time] one
## eases off as another starts, so it moves around the sculpture with the count kept steady. A loose
## object grown from copies of one asset jiggles the same way by its parts over the threshold.
## Only the objects' meshes move, never their collision shapes, so physics is unaffected. Each mesh
## scales around its own middle on top of its rest transform (kept as meta), and a sculpture's meshes
## are back at rest the moment it becomes a cloud, before the cloud is recorded or puffed up.

## Meta on a jiggling mesh: its transform at rest, and the transform last written (to notice another
## script moving it, which then becomes its rest).
const REST_META := &"jiggle_rest"
const WRITTEN_META := &"jiggle_written"

## For the cloud threshold (grown loose objects).
@export var mass_manager: MassManager
## Cloud progress at which jiggling starts.
@export_range(0.0, 1.0) var jiggle_start: float = 0.7
## Jiggles per second, and how much each object's own rate differs (a share, either way), so objects
## don't move in step.
@export var jiggle_rate: float = 9.0
@export_range(0.0, 0.9) var rate_spread: float = 0.25
## How far an object swells and shrinks (a share of its size) at [member jiggle_start], and just
## before the cloud.
@export var amount_min: float = 0.06
@export var amount_max: float = 0.15
## How much the height moves against the width (0: it only swells; higher squashes like jelly).
@export_range(0.0, 1.0) var squash: float = 0.35
## Share of the sculpture's objects jiggling at [member jiggle_start], and just before the cloud. At
## least one always does.
@export_range(0.0, 1.0) var share_min: float = 0.15
@export_range(0.0, 1.0) var share_max: float = 0.5
## Seconds between turns: one jiggling object eases off and another starts.
@export var swap_time: float = 0.25
## Seconds an object takes to ease into its jiggle or out of it.
@export var ease_time: float = 0.12


## One object that jiggles as a whole: a fused piece or a grown loose body.
class Unit:
	var node: Node3D
	var meshes: Array[MeshInstance3D] = []
	var active: bool = false
	## When it last started, for picking the one that has jiggled longest.
	var since: float = 0.0
	var weight: float = 0.0
	var phase: float = 0.0
	var rate: float = 0.0
	var amount: float = 0.0


## { Node3D: Unit }
var _units: Dictionary = {}
## Seconds to each sculpture's (or grown body's) next turn: { Node3D: float }.
var _swap_left: Dictionary = {}
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	EventBus.cloud_progress_changed.connect(_on_cloud_progress_changed)


func _exit_tree() -> void:
	for unit: Unit in _units.values():
		_rest(unit)
	_units.clear()


func _process(delta: float) -> void:
	step(delta)


## Moves the jiggle on by [param delta] seconds (tests call it directly).
func step(delta: float) -> void:
	_time += delta
	var wanted := {}
	for group in _get_groups():
		var owner: Node3D = group["owner"]
		var nodes: Array = group["nodes"]
		var t := clampf(inverse_lerp(jiggle_start, 1.0, group["progress"]), 0.0, 1.0)
		var amount := lerpf(amount_min, amount_max, t)
		var want := clampi(roundi(lerpf(share_min, share_max, t) * nodes.size()), 1, nodes.size())
		var active: Array[Unit] = []
		var idle: Array[Unit] = []
		for node: Node3D in nodes:
			wanted[node] = true
			var unit := _get_unit(node)
			unit.amount = amount
			if unit.active:
				active.append(unit)
			else:
				idle.append(unit)
		while active.size() > want:
			_stop(_oldest(active), active, idle)
		while active.size() < want and not idle.is_empty():
			_start(idle[_rng.randi_range(0, idle.size() - 1)], active, idle)
		# Taking turns: the one that has jiggled longest eases off and a resting one starts.
		var left: float = _swap_left.get(owner, swap_time) - delta
		if left <= 0.0:
			left = swap_time
			if not idle.is_empty() and not active.is_empty():
				var next := idle[_rng.randi_range(0, idle.size() - 1)]
				_stop(_oldest(active), active, idle)
				_start(next, active, idle)
		_swap_left[owner] = left

	for node in _units.keys():
		var unit: Unit = _units[node]
		if not is_instance_valid(node) or not node.is_inside_tree():
			_units.erase(node)
			continue
		if not wanted.has(node):
			unit.active = false
		unit.weight = move_toward(unit.weight, 1.0 if unit.active else 0.0, delta / maxf(ease_time, 0.001))
		if unit.weight <= 0.0 and not unit.active:
			_rest(unit)
			_units.erase(node)
			continue
		unit.phase = fmod(unit.phase + TAU * unit.rate * delta, TAU)
		_apply(unit)
	for owner in _swap_left.keys():
		if not is_instance_valid(owner) or not owner.is_inside_tree():
			_swap_left.erase(owner)


## True while [param node] (a fused piece or a loose body) is jiggling or easing out of it (tests).
func is_jiggling(node: Node3D) -> bool:
	return _units.has(node)


## What jiggles now: each sculpture not yet a cloud past [member jiggle_start] with its pieces, and each
## loose object grown past it on its own. [{ "owner", "nodes", "progress" }]
func _get_groups() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if mass == null or mass.is_cloud or mass.is_queued_for_deletion() or mass.cloud_progress < jiggle_start:
			continue
		var pieces: Array = []
		for piece in mass.pieces:
			if is_instance_valid(piece) and piece.is_inside_tree() and not piece.is_queued_for_deletion():
				pieces.append(piece)
		if not pieces.is_empty():
			groups.append({"owner": mass, "nodes": pieces, "progress": mass.cloud_progress})
	if mass_manager:
		var threshold := float(maxi(mass_manager.get_cloud_threshold(), 1))
		for obj in ObjectTracker.active_objects:
			var body := obj as RigidBody3D
			if body == null or body is SculptureMass or not is_instance_valid(body) or not body.is_inside_tree():
				continue
			if body.is_queued_for_deletion() or not body.has_meta(ObjectParts.META):
				continue
			var progress := minf(ObjectParts.of(body).count() / threshold, 1.0)
			if progress >= jiggle_start:
				groups.append({"owner": body, "nodes": [body], "progress": progress})
	return groups


func _get_unit(node: Node3D) -> Unit:
	if _units.has(node):
		return _units[node]
	var unit := Unit.new()
	unit.node = node
	unit.phase = _rng.randf() * TAU
	unit.rate = jiggle_rate * (1.0 + _rng.randf_range(-rate_spread, rate_spread))
	_units[node] = unit
	return unit


func _start(unit: Unit, active: Array[Unit], idle: Array[Unit]) -> void:
	unit.active = true
	unit.since = _time
	idle.erase(unit)
	active.append(unit)


func _stop(unit: Unit, active: Array[Unit], idle: Array[Unit]) -> void:
	unit.active = false
	active.erase(unit)
	idle.append(unit)


func _oldest(units: Array[Unit]) -> Unit:
	var oldest := units[0]
	for unit in units:
		if unit.since < oldest.since:
			oldest = unit
	return oldest


## Scales the unit's meshes around their own middles by the jiggle of the moment.
func _apply(unit: Unit) -> void:
	var meshes: Array[MeshInstance3D] = []
	for node in unit.node.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		# Skip meshes hanging under other meshes (a cloud's ridges).
		if mesh.mesh and not (mesh.get_parent() is MeshInstance3D):
			meshes.append(mesh)
	# Meshes that left the unit (moved to another object) go back to rest.
	for mesh in unit.meshes:
		if is_instance_valid(mesh) and not meshes.has(mesh):
			_rest_mesh(mesh)
	unit.meshes = meshes
	var swell := sin(unit.phase) * unit.amount * smoothstep(0.0, 1.0, unit.weight)
	var size := Vector3(1.0 + swell, 1.0 + swell * (1.0 - 2.0 * squash), 1.0 + swell)
	for mesh in meshes:
		if not mesh.has_meta(REST_META) or not mesh.transform.is_equal_approx(mesh.get_meta(WRITTEN_META)):
			mesh.set_meta(REST_META, mesh.transform)
		var middle := mesh.get_aabb().get_center()
		var local := Transform3D(Basis.from_scale(size), middle - middle * size)
		mesh.transform = (mesh.get_meta(REST_META) as Transform3D) * local
		mesh.set_meta(WRITTEN_META, mesh.transform)


func _rest(unit: Unit) -> void:
	for mesh in unit.meshes:
		if is_instance_valid(mesh):
			_rest_mesh(mesh)
	unit.meshes.clear()


func _rest_mesh(mesh: MeshInstance3D) -> void:
	if not mesh.has_meta(REST_META):
		return
	if mesh.transform.is_equal_approx(mesh.get_meta(WRITTEN_META)):
		mesh.transform = mesh.get_meta(REST_META)
	mesh.remove_meta(REST_META)
	mesh.remove_meta(WRITTEN_META)


## A sculpture about to become a cloud: its meshes go back to rest at once, before the cloud is
## recorded ([code]CloudLog[/code]) or puffed up ([SculptureFx]). That includes a grown object's,
## when it becomes a cloud by itself.
func _on_cloud_progress_changed(mass: SculptureMass, progress: float) -> void:
	if progress < 1.0 or mass == null:
		return
	for node in _units.keys():
		var unit: Unit = _units[node]
		var inside: bool = is_instance_valid(node) and (node == mass or mass.is_ancestor_of(node))
		for mesh in unit.meshes:
			if is_instance_valid(mesh) and mass.is_ancestor_of(mesh):
				inside = true
		if inside:
			_rest(unit)
			_units.erase(node)
