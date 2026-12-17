class_name ObjectPictures
extends Node

## Flat pictures of catalog models, for the objective cards on the cockpit's forecast board (plan
## claude/plans/2026-12-17-objective-cards-plan.md): each model is rendered once, at run time, into a
## small offscreen picture with a transparent background, in a three-quarter view, cropped to the model,
## and kept for the rest of the game, so a model added to the catalog needs no picture made by hand. One
## model is pictured at a time (a few frames each); [method get_picture] returns null until its picture
## is ready, then the same texture every time.
##
## It renders in a world of its own ([SubViewport] with its own 3D world, lit by its own light), which
## renders only while a picture is being made. The [ObjectiveBoard] keeps it ([method
## ObjectiveBoard.get_pictures]), outside the cockpit, so its nodes stay off the cockpit's render layer.
## Without a screen to render on (headless runs: the tests) it makes no pictures.

## Fired when the picture of [param path] is ready.
signal picture_ready(path: String)

## The pictures' size in pixels.
@export var size: int = 128
## The view: turned this far around the model, and looking down this far, in degrees.
@export var yaw_degrees: float = 35.0
@export var pitch_degrees: float = 22.0
## The camera's field of view, in degrees. Narrow, so the pictures look nearly flat.
@export var fov: float = 30.0
## The room left around the model in its picture, as a share of its size on each side.
@export var margin: float = 0.04

## Model scene path -> its picture.
var _pictures: Dictionary = {}
var _queue: PackedStringArray = PackedStringArray()
## The model being pictured, and the frames still to be drawn before it's read back.
var _rendering: String = ""
var _draws_left: int = 0
var _viewport: SubViewport
var _camera: Camera3D
var _stage: Node3D


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Viewport"
	_viewport.size = Vector2i(size, size)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = fov
	_camera.environment = environment
	_viewport.add_child(_camera)

	var light := DirectionalLight3D.new()
	light.name = "Light"
	light.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	light.light_energy = 1.2
	light.shadow_enabled = false
	# Lights only: it never shows as a sun disc in a sky.
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_viewport.add_child(light)

	_stage = Node3D.new()
	_stage.name = "Stage"
	_viewport.add_child(_stage)


## The picture of the model whose scene is at [param path], or null until it's ready (it's queued
## the first time it's asked for). Always null where nothing can be rendered.
func get_picture(path: String) -> Texture2D:
	if _pictures.has(path):
		return _pictures[path]
	if can_render() and not path in _queue:
		_queue.append(path)
	return null


## False in headless runs, where nothing renders.
func can_render() -> bool:
	return DisplayServer.get_name() != "headless"


func _process(_delta: float) -> void:
	if _rendering.is_empty() and not _queue.is_empty():
		var path := _queue[0]
		_queue.remove_at(0)
		_render(path)


## Stages a copy of the model and starts the viewport drawing; [method _on_frame_post_draw] reads the
## picture back.
func _render(path: String) -> void:
	var scene := load(path) as PackedScene
	var bounds := AABB()
	var found := false
	if scene:
		var instance := scene.instantiate()
		for mesh_copy in _copy_meshes(instance, Transform3D.IDENTITY):
			_stage.add_child(mesh_copy)
			var box := mesh_copy.transform * mesh_copy.mesh.get_aabb()
			bounds = box if not found else bounds.merge(box)
			found = true
		# It never entered the tree, so nothing ran its _ready or registered it.
		instance.free()
	if not found:
		push_warning("ObjectPictures: '%s' has no meshes to picture." % path)
		_pictures[path] = null
		return

	var radius := maxf(bounds.size.length() * 0.5, 0.01)
	var yaw := deg_to_rad(yaw_degrees)
	var pitch := deg_to_rad(pitch_degrees)
	var direction := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.near = radius * 0.05
	_camera.far = radius * 20.0
	_camera.position = bounds.get_center() + direction * radius / tan(deg_to_rad(fov * 0.5)) * 1.02
	_camera.look_at(bounds.get_center())
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_rendering = path
	# Two frames drawn, so the picture is surely in the viewport before it's read back. A connection,
	# not an await: freed with the world, this node is disconnected, where an await would resume.
	_draws_left = 2
	RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _on_frame_post_draw() -> void:
	_draws_left -= 1
	if _draws_left > 0:
		return
	RenderingServer.frame_post_draw.disconnect(_on_frame_post_draw)
	var image := _viewport.get_texture().get_image()
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for child in _stage.get_children():
		child.free()
	var picture: ImageTexture = null
	if image and not image.is_empty():
		image = _crop_to_model(image)
		image.generate_mipmaps()
		picture = ImageTexture.create_from_image(image)
	var path := _rendering
	_pictures[path] = picture
	_rendering = ""
	picture_ready.emit(path)


## [param image] cut down to a square around the model, with a little room ([member margin]), so every
## model fills its picture whatever its shape.
func _crop_to_model(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var used := image.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return image
	var side := ceili(maxi(used.size.x, used.size.y) * (1.0 + margin * 2.0))
	var square := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	square.blit_rect(image, used, (Vector2i(side, side) - used.size) / 2)
	return square


## A new [MeshInstance3D] for each mesh under [param node], placed by its transform relative to the
## scene root. Only meshes: no bodies, shapes or scripts.
func _copy_meshes(node: Node, to_root: Transform3D) -> Array[MeshInstance3D]:
	var copies: Array[MeshInstance3D] = []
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
			copies.append(mesh_copy)
		copies.append_array(_copy_meshes(child_3d, child_to_root))
	return copies
