class_name FlyPaper
extends RefCounted

## Fly Paper (plan 2026-12-15-first-zurd-augments): objects launched while it runs are sticky. A Zurd that
## bites a sticky object, or is hit by one, is stuck to it ([method Zurd.stick_to]): it rides along with
## the object (or its sculpture, once it fuses), can't steal, latch or charge, and only a dispatch frees
## it. Sticky objects can't be eaten. They wear a green aura.
##
## When Fly Paper ends ([method end_stickiness]), objects with no Zurd on them become ordinary again;
## the ones holding Zurds stay sticky (and uneatable), their aura faint, until the last of their Zurds is
## dispatched. The Zurds still stuck are then trapped ([method Zurd.is_trapped]): the director counts
## them as gone and sends replacements.
##
## The mark and the list of stuck Zurds are metas on the object, carried along wherever the
## players' launched mark is ([method carry]): fusing into a sculpture, combining and breaking off.
## The aura materials are kept here for good, so they are never freed along with a mesh.

## Meta: the object is sticky.
const STICKY_META := &"fly_paper_sticky"
## Meta: the Zurds stuck to the object (an Array of Zurd).
const STUCK_META := &"fly_paper_stuck"

static var _aura: StandardMaterial3D = null
static var _faint_aura: StandardMaterial3D = null


## Makes [param obj] sticky and puts the aura on it.
static func make_sticky(obj: Node) -> void:
	if not is_instance_valid(obj):
		return
	obj.set_meta(STICKY_META, true)
	refresh_aura(obj)


## True when [param obj] is sticky: a Zurd touching it sticks, and it can't be eaten.
static func is_sticky(obj: Variant) -> bool:
	return is_instance_valid(obj) and obj is Node and (obj as Node).has_meta(STICKY_META)


## The Zurds stuck to [param obj] now (dispatched ones dropped).
static func get_stuck(obj: Node) -> Array:
	if not is_instance_valid(obj) or not obj.has_meta(STUCK_META):
		return []
	var live: Array = []
	for zurd: Variant in obj.get_meta(STUCK_META):
		if is_instance_valid(zurd) and zurd is Zurd and (zurd as Zurd).get_stuck_to() == obj:
			live.append(zurd)
	return live


## Notes that [param zurd] is stuck to [param obj].
static func add_stuck(obj: Node, zurd: Node) -> void:
	var stuck := get_stuck(obj)
	if not stuck.has(zurd):
		stuck.append(zurd)
	obj.set_meta(STUCK_META, stuck)


## [param zurd] came off [param obj] (dispatched). Once Fly Paper is over and nothing is left stuck to
## it, it's an ordinary object again.
static func remove_stuck(obj: Node, zurd: Node) -> void:
	if not is_instance_valid(obj):
		return
	var stuck := get_stuck(obj)
	stuck.erase(zurd)
	obj.set_meta(STUCK_META, stuck)
	if stuck.is_empty() and not ZurdAugments.is_on(Toolbox.FLY_PAPER):
		_unstick(obj)


## Passes [param from]'s stickiness and its stuck Zurds over to [param to], which takes its place (a body
## fusing into a piece, a piece breaking off as a body, or one object combining into another).
static func carry(from: Node, to: Node) -> void:
	if not is_instance_valid(from) or not is_instance_valid(to) or not is_sticky(from):
		return
	to.set_meta(STICKY_META, true)
	var stuck := get_stuck(to)
	for zurd: Variant in get_stuck(from):
		if not stuck.has(zurd):
			stuck.append(zurd)
		(zurd as Zurd).restick(to)
	to.set_meta(STUCK_META, stuck)
	refresh_aura(to)


## Fly Paper ended: sticky objects with no Zurd on them become ordinary; the others keep a faint aura,
## and their Zurds are trapped.
static func end_stickiness(tree: SceneTree) -> void:
	for obj: Variant in ObjectTracker.active_objects.duplicate():
		if not is_sticky(obj):
			continue
		var stuck := get_stuck(obj)
		if stuck.is_empty():
			_unstick(obj)
			continue
		for zurd: Zurd in stuck:
			zurd.trap()
		refresh_aura(obj)
	# A Zurd stuck to something the tracker no longer lists (a cloud's piece) is trapped too.
	for node in tree.get_nodes_in_group(Zurd.GROUP):
		var zurd := node as Zurd
		if zurd and zurd.is_stuck():
			zurd.trap()


## Puts the right aura on [param obj]'s meshes: full while Fly Paper runs, faint after (only objects
## still holding Zurds stay sticky then), none when it isn't sticky.
static func refresh_aura(obj: Node) -> void:
	if not is_instance_valid(obj):
		return
	var material: Material = null
	if is_sticky(obj):
		material = _get_aura(not ZurdAugments.is_on(Toolbox.FLY_PAPER))
	for mesh: MeshInstance3D in _get_meshes(obj):
		mesh.material_overlay = material


## The aura on [param obj] now, or null (tests).
static func get_aura(obj: Node) -> Material:
	var meshes := _get_meshes(obj)
	return meshes[0].material_overlay if not meshes.is_empty() else null


static func _unstick(obj: Node) -> void:
	obj.remove_meta(STICKY_META)
	if obj.has_meta(STUCK_META):
		obj.remove_meta(STUCK_META)
	refresh_aura(obj)


## The object's own meshes (not a cloud's puffs).
static func _get_meshes(obj: Node) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for node in obj.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.get_parent() is MeshInstance3D:
			continue
		meshes.append(mesh)
	return meshes


## A soft green glow around the object's outline: a see-through rim, brighter edge-on.
static func _get_aura(faint: bool) -> StandardMaterial3D:
	if faint and _faint_aura:
		return _faint_aura
	if not faint and _aura:
		return _aura
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(0.3, 1.0, 0.25, 0.18 if faint else 0.45)
	material.rim_enabled = false
	material.grow = true
	material.grow_amount = 0.04
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	if faint:
		_faint_aura = material
	else:
		_aura = material
	return material
