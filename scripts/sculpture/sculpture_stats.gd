class_name SculptureStats
extends RefCounted

## One cloud's stats and its look as it was built, for the end-of-round fashion show (plan
## claude/plans/2026-12-05-sculpture-fashion-show-plan.md). [method capture] takes them as the cloud
## forms ([RoundKeeper], [code]SculptureStats.new(mass, seconds)[/code]): a cloud can't be eaten,
## merged or changed after that, so they hold.
## It keeps each object's place as built, before [SculptureFx] puffs the cloud's objects up and
## [CloudSky] grows it, and the cloud's mesh instances, so the show can build a stand-in of it.

## Meta on an object's mesh holding the model's volume (m³ at size 1), so each model is read once.
const VOLUME_META := &"sculpture_model_volume"
## The names [CloudSky] gives the ridge lines and puffs it hangs under a cloud's object meshes.
const RIDGES_NAME := &"CloudRidges"
const PUFFS_NAME := &"CloudPuffs"
## A model whose triangles sum to less than this share of its box's volume (an open or messy mesh)
## counts as its box instead.
const MIN_VOLUME_SHARE := 0.01

const Edges := preload("res://scripts/utils/edge_lines.gd")

## Objects, counting every part of a combined object.
var parts: int = 0
## Fused objects (a combined object is one).
var pieces: int = 0
## Parts of the objects the players launched (the rest were strays it picked up).
var launched: int = 0
## Bites Zurds took out of it before it became a cloud ([member SculptureMass.bites_taken]).
var bites: int = 0
## Target hits ([member SculptureMass.shape_hits]) and its shape's name ("" without one).
var target_hits: int = 0
var shape_name: String = ""
## The catalog group most of its parts are in, and how many parts that is. Ties go to the group
## that joined first.
var common_group: StringName = &""
var common_group_parts: int = 0
## The objective cards it met as it became a cloud (their names, as on the forecast board), and the
## points they paid; none for a cloud made another way (the F9 cheat). Read from the cards the
## [ObjectiveBoard] notes on a sculpture just before it becomes a cloud.
var cards: PackedStringArray = PackedStringArray()
var points: int = 0
## Seconds into the round it formed.
var formed_at: float = 0.0
## The box around it as built, in its cloud body's space (metres; the body is at its centre of mass).
var bounds := AABB()

## Each object's place as built, in the cloud body's space, with no scale: [SculptureFx]'s puff-up
## undone.
var piece_poses: Array[Transform3D] = []
## Each object's middle (the centre of its collision shapes) in the cloud body's space: what the
## puff-up grows around.
var piece_middles := PackedVector3Array()
## The cloud's object meshes (not its ridges), which piece each belongs to, and where each sits
## relative to its piece.
var meshes: Array[MeshInstance3D] = []
var mesh_pieces := PackedInt32Array()
var mesh_locals: Array[Transform3D] = []

var _volume: float = -1.0


## The stats of [param mass], a cloud that formed [param formed_at_seconds] seconds into the round.
## Works on a sculpture that isn't a cloud too (its own space stands in for the cloud body's). Without
## a mass, empty stats.
func _init(mass: SculptureMass = null, formed_at_seconds: float = 0.0) -> void:
	formed_at = formed_at_seconds
	if mass:
		_capture(mass)


func _capture(mass: SculptureMass) -> void:
	bites = mass.bites_taken
	target_hits = mass.shape_hits
	for card: ObjectiveCard in mass.get_meta(ObjectiveBoard.CARDS_META, []):
		cards.append(card.title)
		points += card.points
	shape_name = mass.shape.shape_name if mass.shape else ""
	var space: Node3D = mass.get_cloud_body() if mass.get_cloud_body() else mass
	var to_space := space.global_transform.affine_inverse()
	# { group: parts }, in the order the groups first joined.
	var groups: Dictionary[StringName, int] = {}
	var has_bounds := false
	for piece in mass.pieces:
		var count := piece.parts.count()
		parts += count
		pieces += 1
		if piece.has_meta(LaunchObjectComponent.LAUNCHED_META):
			launched += count
		var group := ObjectCatalog.group_of(piece)
		groups[group] = groups.get(group, 0) + count

		var middle := to_space * piece.get_center()
		var pose := to_space * piece.global_transform
		var scale := pose.basis.get_scale().x
		pose.basis = pose.basis.orthonormalized()
		if scale > 0.0001:
			pose.origin = middle + (pose.origin - middle) / scale
		var index := piece_poses.size()
		piece_poses.append(pose)
		piece_middles.append(middle)
		for mesh_instance in piece.get_meshes():
			if mesh_instance.name == RIDGES_NAME or mesh_instance.mesh == null:
				continue
			var local := _get_rest_local(piece, mesh_instance)
			meshes.append(mesh_instance)
			mesh_pieces.append(index)
			mesh_locals.append(local)
			var box := (pose * local) * mesh_instance.mesh.get_aabb()
			bounds = bounds.merge(box) if has_bounds else box
			has_bounds = true
	for group in groups:
		if groups[group] > common_group_parts:
			common_group = group
			common_group_parts = groups[group]


## Where [param mesh_instance] sits relative to [param piece] at rest: a visual [SculptureFx] is
## animating (growing as matching objects combine, shrinking from a bite) counts at the size it's
## heading for, the scale it keeps as meta.
static func _get_rest_local(piece: Node3D, mesh_instance: MeshInstance3D) -> Transform3D:
	var local := piece.global_transform.affine_inverse() * mesh_instance.global_transform
	var visual: Node = mesh_instance
	while visual and visual.get_parent() != piece:
		visual = visual.get_parent()
	var visual_3d := visual as Node3D
	if visual_3d == null or not visual_3d.has_meta(SculptureFx.BASE_SCALE_META):
		return local
	var rest_scale: Vector3 = visual_3d.get_meta(SculptureFx.BASE_SCALE_META)
	var rest := Transform3D(visual_3d.basis.orthonormalized() * Basis.from_scale(rest_scale), visual_3d.position)
	return rest * (visual_3d.global_transform.affine_inverse() * mesh_instance.global_transform)


## Its longest side as built, in metres.
func get_size() -> float:
	return bounds.get_longest_axis_size()


## Half the box's diagonal: no part of it reaches further from the box's middle, however it turns.
func get_reach() -> float:
	return bounds.size.length() * 0.5


## The volume of its objects added up, in m³ (each model's volume times its size cubed). Worked out
## the first time it's asked for; models [CloudSky] has already read cost nothing.
func get_volume() -> float:
	if _volume < 0.0:
		_volume = 0.0
		for i in meshes.size():
			var mesh_instance := meshes[i]
			if not is_instance_valid(mesh_instance) or mesh_instance.mesh == null:
				continue
			var xform := piece_poses[mesh_pieces[i]] * mesh_locals[i]
			_volume += get_model_volume(mesh_instance.mesh) * absf(xform.basis.determinant())
	return _volume


## The volume of [param mesh] at size 1, in m³, kept on the mesh. Read from its triangles the first
## time (a GPU readback of a few ms; [CloudSky] does it on its worker thread for every cloud model).
static func get_model_volume(mesh: Mesh) -> float:
	if not mesh.has_meta(VOLUME_META):
		mesh.set_meta(VOLUME_META, volume_from_surfaces(Edges.get_surfaces(mesh)))
	return mesh.get_meta(VOLUME_META)


## The volume closed in by the triangles of [param surfaces] (from [method EdgeLines.get_surfaces]),
## by adding up the signed tetrahedra each triangle makes with the origin. A mesh that closes in
## almost nothing (open or messy) counts as its box. Safe on any thread.
static func volume_from_surfaces(surfaces: Array) -> float:
	var signed := 0.0
	var has_box := false
	var box := AABB()
	for surface: Array in surfaces:
		var vertices: PackedVector3Array = surface[0]
		var indices: PackedInt32Array = surface[1]
		for t in range(0, indices.size() - 2, 3):
			var a := vertices[indices[t]]
			var b := vertices[indices[t + 1]]
			var c := vertices[indices[t + 2]]
			signed += a.dot(b.cross(c))
			if not has_box:
				box = AABB(a, Vector3.ZERO)
				has_box = true
			box = box.expand(a).expand(b).expand(c)
	var volume := absf(signed) / 6.0
	var box_volume := box.get_volume()
	if volume < box_volume * MIN_VOLUME_SHARE:
		return box_volume
	return volume
