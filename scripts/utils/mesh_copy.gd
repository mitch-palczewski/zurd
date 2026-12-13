class_name MeshCopy
extends RefCounted

## Visual-only copies of an object scene: its meshes and materials, no bodies, shapes or scripts. The
## launch pedestal ([LaunchPreview]) and the unlock card ([UnlockCard]) show objects with them (plan
## 2026-12-12-object-unlocks).


## A [Node3D] holding a new [MeshInstance3D] for each mesh in [param scene], placed as in the scene
## (relative to its root), unscaled. Never null; empty when the scene has no meshes.
static func build(scene: PackedScene) -> Node3D:
	var instance := scene.instantiate()
	var copy := Node3D.new()
	copy.name = "%sCopy" % instance.name
	_copy_meshes(instance, Transform3D.IDENTITY, copy)
	# The instance never entered the tree, so nothing ran its _ready or registered it.
	instance.free()
	return copy


## The box around every mesh in [param copy] (made by [method build]), in its own space. Empty when it
## has none.
static func get_bounds(copy: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for child in copy.get_children():
		var mesh_copy := child as MeshInstance3D
		if mesh_copy == null or mesh_copy.mesh == null:
			continue
		var box := mesh_copy.transform * mesh_copy.mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


## Adds a new [MeshInstance3D] to [param copy] for each mesh under [param node], placed by its
## transform relative to the scene root.
static func _copy_meshes(node: Node, to_root: Transform3D, copy: Node3D) -> void:
	for child in node.get_children():
		var child_3d := child as Node3D
		if child_3d == null:
			continue
		var child_to_root := to_root * child_3d.transform
		var source := child_3d as MeshInstance3D
		if source and source.mesh:
			var mesh_copy := MeshInstance3D.new()
			mesh_copy.mesh = source.mesh
			mesh_copy.transform = child_to_root
			mesh_copy.material_override = source.material_override
			for surface in source.get_surface_override_material_count():
				mesh_copy.set_surface_override_material(surface, source.get_surface_override_material(surface))
			copy.add_child(mesh_copy)
		_copy_meshes(child_3d, child_to_root, copy)
