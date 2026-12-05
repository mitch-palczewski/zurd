class_name MassPiece
extends Node3D

## One object fused into a [SculptureMass] (Sculpture-Mass Design Doc §5). It sits where the loose
## body was and holds that body's visuals. Collision shapes must be direct children of the mass, so
## they live there and point back here through the [constant SHAPE_META] meta.

const SHAPE_META := &"mass_piece"

## The mass this piece belongs to.
var mass: SculptureMass
## This piece's collision shapes (children of [member mass]).
var shapes: Array[CollisionShape3D] = []
## Pieces this one was touching when it fused (Design Doc §4.8). Links always go both ways.
var neighbors: Dictionary[MassPiece, bool] = {}

## How many objects' worth this piece is, and its size (Design Doc §4.10).
var parts: ObjectParts
## How far this object leans off its stroke when its sculpture takes a shape (plan
## 2026-12-03-sculpture-shape-targets; see [member ShapeLayout.Item.tilt]). Rolled once by the
## [SculptureShaper] when the object first gets a place in a shape, then kept; zero until then.
var shape_tilt := Vector2.ZERO
## How far this object sits off its spot in a shape, times its longest edge (see
## [member ShapeLayout.Item.offset]). Rolled and kept with [member shape_tilt].
var shape_offset := Vector3.ZERO

# What it takes to rebuild the loose body when the piece leaves the mass.
var source_scene_path: String = ""
var body_gravity_scale: float = 0.0
var body_linear_damp_mode: RigidBody3D.DampMode = RigidBody3D.DAMP_MODE_COMBINE
var body_linear_damp: float = 0.0
var body_angular_damp_mode: RigidBody3D.DampMode = RigidBody3D.DAMP_MODE_COMBINE
var body_angular_damp: float = 0.0


## Remembers how [param body] was set up, so [method restore_body] can rebuild it later. The piece
## takes over the body's catalog group meta ([constant ObjectCatalog.GROUP_META]) and its mark as an
## object the players launched ([constant LaunchObjectComponent.LAUNCHED_META]).
func capture_body(body: RigidBody3D) -> void:
	parts = ObjectParts.of(body)
	source_scene_path = body.scene_file_path
	if body.has_meta(ObjectCatalog.GROUP_META):
		set_meta(ObjectCatalog.GROUP_META, body.get_meta(ObjectCatalog.GROUP_META))
	if body.has_meta(LaunchObjectComponent.LAUNCHED_META):
		set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	body_gravity_scale = body.gravity_scale
	body_linear_damp_mode = body.linear_damp_mode
	body_linear_damp = body.linear_damp
	body_angular_damp_mode = body.angular_damp_mode
	body_angular_damp = body.angular_damp


## Applies the settings saved by [method capture_body] to a fresh instance of the object, including
## its parts, size and weight, so a combined object stays combined, its catalog group, and its mark as
## an object the players launched (so the sculpture it joins next gets the HUD's marker).
func restore_body(body: RigidBody3D) -> void:
	if has_meta(ObjectCatalog.GROUP_META):
		body.set_meta(ObjectCatalog.GROUP_META, get_meta(ObjectCatalog.GROUP_META))
	if has_meta(LaunchObjectComponent.LAUNCHED_META):
		body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	body.gravity_scale = body_gravity_scale
	body.linear_damp_mode = body_linear_damp_mode
	body.linear_damp = body_linear_damp
	body.angular_damp_mode = body_angular_damp_mode
	body.angular_damp = body_angular_damp
	body.set_meta(ObjectParts.META, parts)
	body.mass = parts.get_mass()
	ObjectParts.resize_children(body, 1.0, parts.get_size())


## Changes the piece from [param old_size] to [param new_size] around its origin: its visuals, and
## its collision shapes, which live on the mass. The piece and its shapes are all children of the
## mass, so this works in the mass's space.
func resize(old_size: float, new_size: float) -> void:
	var ratio := new_size / old_size
	ObjectParts.resize_children(self, old_size, new_size)
	for shape in shapes:
		shape.position = position + (shape.position - position) * ratio
		ObjectParts.set_size(shape, new_size)


func add_shape(shape: CollisionShape3D) -> void:
	shape.set_meta(SHAPE_META, self)
	shapes.append(shape)


func link(other: MassPiece) -> void:
	if other == null or other == self:
		return
	neighbors[other] = true
	other.neighbors[self] = true


func unlink_all() -> void:
	for other in neighbors:
		if is_instance_valid(other):
			other.neighbors.erase(self)
	neighbors.clear()


## Centre of the piece's collision shapes, in global space.
func get_center() -> Vector3:
	if shapes.is_empty():
		return global_position
	var sum := Vector3.ZERO
	for shape in shapes:
		sum += shape.global_position
	return sum / shapes.size()


## Velocity of this piece as part of its mass, including the mass's spin.
func get_velocity() -> Vector3:
	if not is_instance_valid(mass):
		return Vector3.ZERO
	return mass.get_point_velocity(get_center())


## False once the mass is a cloud (Design Doc §4.5: a cloud can no longer be eaten).
func is_edible() -> bool:
	return is_instance_valid(mass) and not mass.is_cloud and not mass.is_queued_for_deletion()


## Where the object's middle (the centre of its collision shapes) is and how it's turned, in its
## mass's space, leaving out any scale effect on its visuals: what a [ShapeLayout] lays out.
func get_layout_transform() -> Transform3D:
	return Transform3D(transform.basis.orthonormalized(), _get_local_middle())


## Moves and turns the object, its visuals and its collision shapes together, so its middle and
## rotation in its mass's space are [param target]'s. Their sizes stay as they are.
func set_layout_transform(target: Transform3D) -> void:
	var change := target * get_layout_transform().affine_inverse()
	transform = change * transform
	for shape in shapes:
		shape.transform = change * shape.transform


## The size of the box around the object's collision shapes along its own axes, in metres (see
## [method get_shape_bounds]).
func get_layout_size() -> Vector3:
	var to_piece := Transform3D(transform.basis.orthonormalized(), position).affine_inverse()
	var box := AABB()
	var found := false
	for shape in shapes:
		var bounds := get_shape_bounds(shape.shape)
		if not bounds.has_volume():
			continue
		var shape_box := (to_piece * shape.transform) * bounds
		box = shape_box.merge(box) if found else shape_box
		found = true
	return box.size if found else Vector3.ONE


func get_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for node in find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	return meshes


## The centre of the piece's collision shapes in its mass's space (the shapes are the mass's children).
func _get_local_middle() -> Vector3:
	if shapes.is_empty():
		return position
	var sum := Vector3.ZERO
	for shape in shapes:
		sum += shape.position
	return sum / shapes.size()


## The piece's collision shapes as boxes as they would be at [param size], in global space (shapes
## scale around the piece's origin, as in [method resize]). Each box maps the cube from -1 to 1 onto
## the box: its origin is the centre and its basis columns reach to the faces. A box shape is used as
## it is and a convex hull (what the GLB importer makes) by its bounding box, so growth break-off
## measures a hull roughly. Other shapes are left out, so an object with none never breaks off a
## neighbour when it grows. Several shapes per object work.
func get_boxes(size: float) -> Array[Transform3D]:
	var ratio := size / parts.get_size()
	var boxes: Array[Transform3D] = []
	for shape in shapes:
		var bounds := get_shape_bounds(shape.shape)
		if not bounds.has_volume():
			continue
		var xform := shape.global_transform * Transform3D(Basis.from_scale(bounds.size * 0.5), bounds.get_center())
		xform.origin = global_position + (xform.origin - global_position) * ratio
		xform.basis = xform.basis * ratio
		boxes.append(xform)
	return boxes


## The box around [param shape] in its own space: a [BoxShape3D] itself, or the bounding box of a
## [ConvexPolygonShape3D]'s points. Empty for any other shape.
static func get_shape_bounds(shape: Shape3D) -> AABB:
	var box := shape as BoxShape3D
	if box:
		return AABB(-box.size * 0.5, box.size)
	var hull := shape as ConvexPolygonShape3D
	if hull == null or hull.points.is_empty():
		return AABB()
	var bounds := AABB(hull.points[0], Vector3.ZERO)
	for point in hull.points:
		bounds = bounds.expand(point)
	return bounds


## The deepest overlap between any box of [param a] and any box of [param b] (see
## [method get_box_overlap]). Negative when every pair is apart.
static func get_overlap(a: Array[Transform3D], b: Array[Transform3D]) -> float:
	var deepest := -INF
	for box_a in a:
		for box_b in b:
			deepest = maxf(deepest, get_box_overlap(box_a, box_b))
	return deepest


## How far two boxes (see [method get_boxes]) push into each other along the axis where they overlap
## least, by the separating axis test: the depth when they overlap, negative when they're apart.
static func get_box_overlap(a: Transform3D, b: Transform3D) -> float:
	var columns: Array[Vector3] = [a.basis.x, a.basis.y, a.basis.z, b.basis.x, b.basis.y, b.basis.z]
	var axes: Array[Vector3] = []
	for column in columns:
		axes.append(column.normalized())
	# Edge-against-edge axes; parallel edges give no new axis.
	for i in 3:
		for j in range(3, 6):
			var cross := columns[i].cross(columns[j])
			if cross.length_squared() > 0.000001 * columns[i].length_squared() * columns[j].length_squared():
				axes.append(cross.normalized())

	var offset := b.origin - a.origin
	var least := INF
	for axis in axes:
		var reach := 0.0
		for column in columns:
			reach += absf(column.dot(axis))
		least = minf(least, reach - absf(offset.dot(axis)))
	return least
