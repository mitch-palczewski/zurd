class_name SculptureMass
extends RigidBody3D

## A group of fused objects that moves as one body (Sculpture-Mass Design Doc §5). Each fused
## object is a [MassPiece] child (its visuals) plus its [CollisionShape3D]s, which are direct
## children of the mass. The [MassManager] creates masses and does all fusing, merging and removal.
## The mass keeps its pieces, its cloud progress and its look, and runs its own cloud transformation.

## Every mass is in this group, so a dev cheat can find the nearest one (plan 2026-11-25-cloud-payoff).
const GROUP := &"sculpture_masses"

## Template for the blend material: the solid look before the mass is a cloud. Each mass works on its
## own copy, so one value drives the look of all its pieces.
@export var blend_material: ShaderMaterial = preload("res://assets/materials/sculpture_mass.tres")
## Template for the cloud look. A mass swaps all its pieces to its own copy when it becomes a cloud.
@export var cloud_material: ShaderMaterial = preload("res://assets/materials/sculpture_cloud.tres")

## Set by the [MassManager] that created this mass.
var manager: MassManager
var pieces: Array[MassPiece] = []
## Object count divided by the cloud threshold, from 0 to 1.
var cloud_progress: float = 0.0
## Permanent once set (Design Doc §4.7).
var is_cloud: bool = false
## True once an object the player launched has joined this mass (fused, combined or merged in). It
## stays true even if those objects are eaten later. The HUD marks only these masses
## (plan 2026-11-26-compass-cloud-marker-and-bank).
var has_launched_object: bool = false
## The shape this sculpture arranges itself into (plan 2026-12-03-sculpture-shape-targets): null until
## a target on it is first hit, then kept. Two sculptures merging keep the surviving one's shape. The
## [SculptureShaper] sets the shape fields.
var shape: SculptureShape
## Where the shape's middle is, in this sculpture's own space: its centre when the shape was picked.
var shape_origin := Vector3.ZERO
## Target hits so far.
var shape_hits: int = 0
## While true, reaching the cloud count doesn't make it a cloud yet: the [SculptureShaper] holds it
## while the objects glide to a step's places, then lets go and refreshes, so a hit's objects reach
## their places before the cloud forms.
var cloud_held: bool = false
## Target misses in a row: fresh launches that joined it without going through its ring (round 6). A
## target hit resets it.
var target_misses: int = 0
## Objects still to join before its target comes back, after a miss streak hid it.
var target_hidden_joins: int = 0
## True once a long miss streak ended its targets for good.
var targets_ended: bool = false
## Cloud targets (plan 2026-12-06-cloud-targets), kept by the [SculptureShaper]: launched objects that
## joined it while it had no cloud target, toward the next one.
var cloud_target_count: int = 0
## Fresh launches that joined it without going through its cloud target; a hit or the target hiding
## resets it.
var cloud_target_misses: int = 0
## True once its cloud target was hit: it becomes a cloud as soon as it isn't [member cloud_held].
var cloud_wanted: bool = false
## Bites Zurds have taken out of it, counting those taken out of sculptures that merged into it (for
## the end-of-round stats, plan 2026-12-05-sculpture-fashion-show).
var bites_taken: int = 0

var _material: ShaderMaterial
## This mass's copy of [member cloud_material]; null until it becomes a cloud.
var _cloud_material: ShaderMaterial
var _flash_tween: Tween
var _debug_label: Label3D
## The cloud's body; null until the mass becomes a cloud (see [method get_cloud_body]).
var _cloud_body: Node3D


func _ready() -> void:
	add_to_group(GROUP)
	if blend_material:
		_material = blend_material.duplicate() as ShaderMaterial
	else:
		push_warning("SculptureMass: No blend_material assigned; fused objects lose their look.")
		_material = ShaderMaterial.new()

	if manager and manager.debug_labels:
		_debug_label = Label3D.new()
		_debug_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_debug_label.no_depth_test = true
		_debug_label.fixed_size = true
		_debug_label.pixel_size = 0.001
		_debug_label.font_size = 48
		_debug_label.outline_size = 12
		add_child(_debug_label)


## Asks the manager to break off the piece that owns [param shape]. The ship calls this when it
## hits the mass.
func request_break_off(shape: Object) -> void:
	var piece := get_piece_for_shape(shape)
	if manager and piece:
		manager.request_break_off(piece)


## Moves [param body]'s shapes and visuals into this mass as a new piece, keeping their global
## transforms. The caller frees the empty body.
func add_piece(body: RigidBody3D) -> MassPiece:
	var piece := MassPiece.new()
	piece.name = body.name
	piece.mass = self
	piece.capture_body(body)
	add_child(piece, true)
	piece.global_transform = body.global_transform

	for child in body.get_children():
		if child is CollisionShape3D:
			child.reparent(self)
			piece.add_shape(child as CollisionShape3D)
		elif child is Node3D:
			child.reparent(piece)

	pieces.append(piece)
	_apply_look(piece, true)
	return piece


## Takes [param piece] over from another mass when two masses merge.
func adopt_piece(piece: MassPiece) -> void:
	if piece.mass:
		piece.mass.pieces.erase(piece)
	piece.reparent(self)
	for shape in piece.shapes:
		shape.reparent(self)
	piece.mass = self
	pieces.append(piece)
	_apply_look(piece, false)


## Removes [param piece] and its shapes and frees them. They leave the body immediately, because
## a loose copy of the object may take their place before the next physics step.
func remove_piece(piece: MassPiece) -> void:
	piece.unlink_all()
	pieces.erase(piece)
	for shape in piece.shapes:
		if shape.get_parent() == self:
			remove_child(shape)
		shape.queue_free()
	piece.shapes.clear()
	if piece.get_parent() == self:
		remove_child(piece)
	piece.mass = null
	piece.queue_free()


func get_piece_for_shape(shape: Variant) -> MassPiece:
	if not is_instance_valid(shape) or not shape.has_meta(MassPiece.SHAPE_META):
		return null
	var piece: Variant = shape.get_meta(MassPiece.SHAPE_META)
	if is_instance_valid(piece) and piece is MassPiece and piece.mass == self:
		return piece
	return null


## The piece that owns the shape at [param shape_index], as reported by contacts and queries.
func get_piece_for_shape_index(shape_index: int) -> MassPiece:
	if shape_index < 0 or shape_index >= PhysicsServer3D.body_get_shape_count(get_rid()):
		return null
	return get_piece_for_shape(shape_owner_get_owner(shape_find_owner(shape_index)))


func get_closest_piece(point: Vector3) -> MassPiece:
	var closest: MassPiece = null
	var best_distance := INF
	for piece in pieces:
		var distance := point.distance_squared_to(piece.get_center())
		if distance < best_distance:
			best_distance = distance
			closest = piece
	return closest


## Objects in this mass, counting every part of a combined object (Design Doc §4.10).
func get_part_count() -> int:
	return count_parts(pieces)


static func count_parts(group: Array) -> int:
	var count := 0
	for piece: MassPiece in group:
		count += piece.parts.count()
	return count


## Groups the pieces into connected chunks using their neighbor links, largest chunk (by parts)
## first (Design Doc §4.8).
func get_chunks() -> Array[Array]:
	var chunks: Array[Array] = []
	var seen: Dictionary[MassPiece, bool] = {}
	for start in pieces:
		if seen.has(start):
			continue
		var chunk: Array[MassPiece] = []
		var stack: Array[MassPiece] = [start]
		seen[start] = true
		while not stack.is_empty():
			var piece: MassPiece = stack.pop_back()
			chunk.append(piece)
			for neighbor in piece.neighbors:
				if not seen.has(neighbor):
					seen[neighbor] = true
					stack.append(neighbor)
		chunks.append(chunk)
	chunks.sort_custom(func(a: Array, b: Array) -> bool: return count_parts(a) > count_parts(b))
	return chunks


## The node a cloud's objects gather under when the mass becomes a cloud, at the mass's centre, so
## [CloudSky] can turn and grow the cloud around its middle. Null until then.
func get_cloud_body() -> Node3D:
	return _cloud_body


func get_global_center_of_mass() -> Vector3:
	return global_transform * center_of_mass


## Velocity of the mass at [param point], including its spin.
func get_point_velocity(point: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(point - get_global_center_of_mass())


## Rough moment of inertia about the centre of mass, the same around every axis, with each object
## as the box around its collision shapes ([method MassPiece.get_shape_bounds]) weighing its parts.
## Only used to turn hits into spin; Jolt still simulates the real shape.
func get_inertia_estimate() -> float:
	var center := get_global_center_of_mass()
	var estimate := 0.0
	for piece in pieces:
		# Averaged over the three axes, a point at distance r gives 2/3·r² and a box of size s adds |s|²/18.
		var per_part := piece.get_center().distance_squared_to(center) * 2.0 / 3.0
		for shape in piece.shapes:
			var bounds := MassPiece.get_shape_bounds(shape.shape)
			per_part += (bounds.size * shape.global_basis.get_scale()).length_squared() / 18.0
		var weight: int = piece.parts.count()
		estimate += per_part * weight
	return estimate * manager.object_mass


## Updates the physics mass, centre of mass, cloud progress and look after pieces were added,
## removed or resized. Turns the mass into a cloud when it reaches the threshold (unless clouds by size
## are off: [member MassManager.clouds_by_size]), or once its cloud target was hit
## ([member cloud_wanted]), but not while [member cloud_held].
func refresh() -> void:
	if pieces.is_empty():
		return
	var count := get_part_count()
	var threshold := manager.cloud_threshold_count
	mass = count * manager.object_mass
	center_of_mass = _get_local_center()
	_set_cloud_progress(1.0 if is_cloud else minf(float(count) / threshold, 1.0))
	if not is_cloud and not cloud_held and (cloud_wanted or (manager.clouds_by_size and count >= threshold)):
		_become_cloud()
	_update_debug_label()


## Blinks the whole mass in [param color] (placeholder effect for eating and merging). A cloud
## doesn't blink: it can't be eaten or merged, and its look is the cloud material.
func flash(color: Color, blinks: int = 2, duration: float = 0.5) -> void:
	if is_cloud:
		return
	_material.set_shader_parameter(&"flash_color", color)
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	var step := duration / (blinks * 2.0)
	for _blink in blinks:
		_flash_tween.tween_method(_set_flash_amount, 0.0, 1.0, step)
		_flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, step)


## Turns the whole mass [param color] at once for [param duration] seconds, then back, with no fade.
func flash_hold(color: Color, duration: float) -> void:
	if is_cloud:
		return
	_material.set_shader_parameter(&"flash_color", color)
	if _flash_tween:
		_flash_tween.kill()
	_set_flash_amount(1.0)
	_flash_tween = create_tween()
	_flash_tween.tween_interval(maxf(duration, 0.0))
	_flash_tween.tween_callback(_set_flash_amount.bind(0.0))


## How strongly the mass shows its flash colour now (0 to 1).
func get_flash_amount() -> float:
	var amount: Variant = _material.get_shader_parameter(&"flash_amount")
	return amount if amount is float else 0.0


## Dev cheat: turns the mass into a cloud now, whatever its size (plan 2026-11-25-cloud-payoff). Does
## nothing to a cloud or an empty mass.
func force_cloud() -> void:
	if is_cloud or pieces.is_empty():
		return
	_become_cloud()


## Turns the mass into a permanent cloud (Design Doc §4.7): it stops colliding and stops being a
## Zurd target. Its look jumps to the cloud material in a white burst that settles over the manager's
## [member MassManager.cloud_transition_time] ([SculptureFx] puffs the objects up on
## [signal EventBus.cloud_formed]). Its objects gather under the cloud body before the signal, so
## every listener sees the cloud as it will stay. [CloudSky] takes it from there: it holds still a
## moment, then rises into the cloud zone (Cloud-Formation Design Doc §4).
func _become_cloud() -> void:
	is_cloud = true
	collision_layer = 0
	collision_mask = 0
	contact_monitor = false
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	for piece in pieces:
		ObjectTracker.unregister_object(piece)

	_set_cloud_progress(1.0)
	_switch_to_cloud_look()
	# Full burst from this frame on; the tween's first step only comes next frame.
	_set_burst(1.0)
	_gather_into_cloud_body()

	var tween := create_tween()
	# Exponential: a short white-hot flash, then a long soft settle into the cloud.
	tween.tween_method(_set_burst, 1.0, 0.0, maxf(manager.cloud_transition_time, 0.01)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	EventBus.cloud_formed.emit(self)


## Moves every piece under a new cloud body at the mass's centre, keeping where they are. The
## collision shapes stay on the mass; a cloud's are off.
func _gather_into_cloud_body() -> void:
	_cloud_body = Node3D.new()
	_cloud_body.name = "CloudBody"
	add_child(_cloud_body)
	_cloud_body.position = center_of_mass
	for piece in pieces:
		piece.reparent(_cloud_body)


func _set_cloud_progress(progress: float) -> void:
	if is_equal_approx(progress, cloud_progress):
		return
	cloud_progress = progress
	_material.set_shader_parameter(&"cloud_amount", progress)
	EventBus.cloud_progress_changed.emit(self, progress)


## Puts every piece on this mass's own copy of [member cloud_material], so becoming a cloud is a jump
## rather than the end of the blend.
func _switch_to_cloud_look() -> void:
	if cloud_material == null:
		push_warning("SculptureMass: No cloud_material assigned; the cloud keeps the blend look.")
		return
	_cloud_material = cloud_material.duplicate() as ShaderMaterial
	for piece in pieces:
		for mesh_instance in piece.get_meshes():
			mesh_instance.material_override = _cloud_material


## Tells the cloud material where the cloud is (world middle height and radius), for its darker
## base. [CloudSky] calls it every frame.
func set_cloud_bounds(middle_y: float, radius: float) -> void:
	if _cloud_material:
		_cloud_material.set_shader_parameter(&"cloud_middle_y", middle_y)
		_cloud_material.set_shader_parameter(&"cloud_radius", radius)


func _set_burst(amount: float) -> void:
	if _cloud_material:
		_cloud_material.set_shader_parameter(&"burst", amount)


func _set_flash_amount(amount: float) -> void:
	_material.set_shader_parameter(&"flash_amount", amount)


## Puts the mass's blend material on the piece. When [param copy_base_look] is set, first copies
## the object's original colour and surface onto the mesh so the blend starts from its own look.
func _apply_look(piece: MassPiece, copy_base_look: bool) -> void:
	for mesh_instance in piece.get_meshes():
		var original: BaseMaterial3D = null
		if copy_base_look and mesh_instance.mesh and mesh_instance.mesh.get_surface_count() > 0:
			original = mesh_instance.get_active_material(0) as BaseMaterial3D

		mesh_instance.material_override = _material
		if original:
			mesh_instance.set_instance_shader_parameter(&"base_tint", original.albedo_color)
			mesh_instance.set_instance_shader_parameter(&"base_roughness", original.roughness)
			mesh_instance.set_instance_shader_parameter(&"base_metallic", original.metallic)


## Average of the piece centres in local space, weighted by their parts. Every part weighs the same
## (Design Doc §5), so this is the centre of mass whatever the objects' sizes.
func _get_local_center() -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for piece in pieces:
		var weight: int = piece.parts.count()
		sum += to_local(piece.get_center()) * weight
		count += weight
	return sum / count


func _update_debug_label() -> void:
	if not _debug_label:
		return
	_debug_label.position = center_of_mass
	if is_cloud:
		_debug_label.text = "cloud (%d)" % get_part_count()
	else:
		_debug_label.text = "%d/%d" % [get_part_count(), manager.cloud_threshold_count]
	if shape:
		_debug_label.text += " %s %s" % [shape.shape_name, shape_hits]
