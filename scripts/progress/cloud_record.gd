class_name CloudRecord
extends RefCounted

## One cloud as it was when it formed (plan 2026-12-06-progress-screen): kept by the
## [code]CloudLog[/code] autoload and shown by the progress overlay. A snapshot, so it doesn't need
## the cloud to still be there.

## 1 for the first cloud since the game started, then 2, 3...
var number: int = 0
## The sculpture's size in metres when it became a cloud (before it grew in the sky).
var size: Vector3 = Vector3.ZERO
## Objects that formed it, counting every copy in an object grown from one asset (its parts).
var object_count: int = 0
## How many of each object, by its file name ([method get_object_name]), every copy counted.
var inventory: Dictionary[String, int] = {}
## Every object mesh, with its transform relative to the cloud's middle: { "mesh", "transform" }.
var meshes: Array[Dictionary] = []
## The cloud look it used (its mass's [member SculptureMass.cloud_material]).
var cloud_material: ShaderMaterial


## A snapshot of [param mass], a cloud: its objects, their meshes around its middle and its size.
## Null when it has no cloud body.
static func from_mass(mass: SculptureMass) -> CloudRecord:
	var body := mass.get_cloud_body()
	if body == null:
		return null
	var record := CloudRecord.new()
	record.cloud_material = mass.cloud_material
	var to_body := body.global_transform.affine_inverse()
	var bounds := AABB()
	var has_bounds := false
	for piece in mass.pieces:
		# A grown object counts every copy in it (plan 2026-12-07-grown-object-clouds).
		var copies := piece.parts.count()
		record.object_count += copies
		var object_name := get_object_name(piece.source_scene_path)
		record.inventory[object_name] = record.inventory.get(object_name, 0) + copies
		for mesh_instance in piece.get_meshes():
			if mesh_instance.mesh == null:
				continue
			var transform := to_body * mesh_instance.global_transform
			record.meshes.append({"mesh": mesh_instance.mesh, "transform": transform})
			var box := transform * mesh_instance.get_aabb()
			bounds = bounds.merge(box) if has_bounds else box
			has_bounds = true
	# The body isn't scaled when the cloud forms, so its space is in metres.
	record.size = bounds.size if has_bounds else Vector3.ZERO
	return record


## An object's name from its scene's path: the file name without "_rigid.tscn"
## ("GEO_Stock_07_rigid.tscn" is "GEO_Stock_07").
static func get_object_name(scene_path: String) -> String:
	if scene_path.is_empty():
		return "Unknown"
	return scene_path.get_file().get_basename().trim_suffix("_rigid")


## The box around every mesh, in the cloud's own space.
func get_bounds() -> AABB:
	var bounds := AABB()
	var has_bounds := false
	for entry in meshes:
		var mesh: Mesh = entry["mesh"]
		var box: AABB = (entry["transform"] as Transform3D) * mesh.get_aabb()
		bounds = bounds.merge(box) if has_bounds else box
		has_bounds = true
	return bounds
