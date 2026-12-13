extends Node

## Takes the same screenshots of every world, so a lighting change can be compared before and after
## (Lighting Design Doc §9.2). Run it in a window: F6, the main menu's Lighting Shots entry, or the
## command line (the headless renderer draws no pixels):
##     <godot> --path . res://scenes/tools/lighting_shots/lighting_shots.tscn -- --quit
## Options after `--`: `--out=<folder>` (default user://lighting_shots/<date-time>/),
## `--worlds=zurd_world01,zurd_world04` (file names without .tscn), `--lighting=gloom` (a Lighting
## choice: world_default or a preset id; default: the one chosen on the main menu, which isn't
## changed) and `--quit` (quit when done).
## Zurds, the round and the fashion show are off, time-driven shader movement is frozen and the ship
## stands still, so every shot but the cloud repeats exactly and can be pixel-diffed. The cloud is
## made of random catalog objects, settles at a random spot in the sky and keeps moving: compare
## cloud shots side by side. In the cockpit shot, the pedestal's object is random too, and in
## zurd_world01 the caustics on the seabed move (terrain.gdshader runs them on TIME). The
## Performance settings and the lighting in use go into settings.txt beside the shots.

const MENU_PATH := "uid://68dobhnbf23d" # main_menu.tscn
const CATALOG_PATH := "res://data/object_catalog.tres"
const WORLDS: Array[String] = [
	"res://scenes/world/zurd_world01.tscn",
	"res://scenes/world/zurd_world02.tscn",
	"res://scenes/world/zurd_world04.tscn",
]
## Shader parameters that move a look over time: set to zero in every material of the world.
const FROZEN_PARAMETERS: Array[StringName] = [&"morph_speed", &"drift", &"wobble_speed", &"ripple_speed", &"billow_speed", &"transparency_speed"]
## The views from the ship's eye: a name, the turn from the ship's heading and the pitch, in
## degrees. "sun" turns toward the sun and looks at it (no higher than 75°); "away" turns away
## from it.
const VIEWS: Array[Dictionary] = [
	{"name": "horizon", "turn": 0.0, "pitch": 0.0},
	{"name": "ground", "turn": 0.0, "pitch": -35.0},
	{"name": "up", "turn": 0.0, "pitch": 55.0},
	{"name": "toward_sun", "turn": &"sun", "pitch": &"sun"},
	{"name": "away_from_sun", "turn": &"away", "pitch": 0.0},
]
## How many catalog objects (the first ones, in catalog order) the objects shot shows.
const SHOT_OBJECTS := 8
## Frames to wait after moving the camera, so the reflections and shadows catch up.
const SETTLE_FRAMES := 12
## The cloud shot: the cloud's rise is cut to this many seconds, then the shot waits this long more.
const CLOUD_RISE_TIME := 2.0
const CLOUD_SETTLE_TIME := 5.0

var _out_dir := ""
var _worlds: Array[String] = WORLDS.duplicate()
var _quit_when_done := false
## The main menu's Lighting choice before the run, given back when it ends.
var _lighting_before: StringName
var _camera: Camera3D
var _ui: CanvasLayer
var _label: Label
var _buttons: HBoxContainer
## The ocean's surface material while a world with an ocean is shown, held at wave time 0.
var _ocean_material: ShaderMaterial
## The cloud the camera follows during the cloud shot.
var _cloud: SculptureMass
var _sun_direction := Vector3.UP


func _ready() -> void:
	# After every other node, so the ocean's clock is put back each frame before drawing.
	process_priority = 1000
	_build_ui()
	_read_arguments()
	await _run()


func _process(_delta: float) -> void:
	if _ocean_material:
		_ocean_material.set_shader_parameter(&"wave_time", 0.0)
	if _cloud and is_instance_valid(_cloud):
		_aim_at_cloud()


func _read_arguments() -> void:
	_out_dir = "user://lighting_shots/%s" % Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = argument.trim_prefix("--out=")
		elif argument.begins_with("--worlds="):
			_worlds.clear()
			for world_name in argument.trim_prefix("--worlds=").split(",", false):
				_worlds.append("res://scenes/world/%s.tscn" % world_name.strip_edges())
		elif argument.begins_with("--lighting="):
			_lighting_before = Lighting.get_choice()
			Lighting.set_choice(StringName(argument.trim_prefix("--lighting=").strip_edges()), false)
		elif argument == "--quit":
			_quit_when_done = true


func _run() -> void:
	var error := DirAccess.make_dir_recursive_absolute(_out_dir)
	if error != OK:
		_finish("Couldn't make the folder %s (error %d)." % [_out_dir, error])
		return
	_write_settings()
	var saved := 0
	for path in _worlds:
		if not ResourceLoader.exists(path):
			push_warning("LightingShots: no world at %s; skipped." % path)
			continue
		_show("Shooting %s…" % path.get_file())
		saved += await _shoot_world(path)
	_finish("Saved %d shots of %d worlds to\n%s" % [saved, _worlds.size(), ProjectSettings.globalize_path(_out_dir)])


## Loads the world at [param path], takes its shots and frees it again. Returns the number saved.
func _shoot_world(path: String) -> int:
	var world := (load(path) as PackedScene).instantiate() as Node3D
	var keeper := world.find_child("RoundKeeper", true, false)
	if keeper:
		keeper.set(&"enabled", false)
	var director := world.find_child("ZurdDirector", true, false)
	if director:
		director.set(&"spawn_at_start", false)
	# find_children's type filter knows only engine classes, so script classes are checked with `is`.
	for node in world.find_children("*", "", true, false):
		if node is Zurd:
			node.free()
	var cloud_sky := world.find_child("CloudSky", true, false)
	if cloud_sky:
		cloud_sky.set(&"rise_time", CLOUD_RISE_TIME)
	add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame

	var ship := world.find_child("PlayerShip", true, false) as Node3D
	var ship_camera := ship.find_child("Camera3D", true, false) as Camera3D if ship else null
	if ship_camera == null:
		push_error("LightingShots: %s has no ship camera; skipped." % path)
		world.queue_free()
		return 0
	# The ship stands still and its cockpit readings hold, so the shots repeat.
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	var sun := world.find_children("*", "DirectionalLight3D", true, false)
	_sun_direction = (sun[0] as DirectionalLight3D).global_basis.z.normalized() if not sun.is_empty() else Vector3.UP
	_freeze_shader_time(world)
	for node in world.find_children("*", "", true, false):
		if node is Ocean and (node as Ocean).get_surface():
			_ocean_material = (node as Ocean).get_surface().material_override as ShaderMaterial

	_camera = Camera3D.new()
	_camera.fov = ship_camera.fov
	_camera.near = ship_camera.near
	_camera.far = ship_camera.far
	world.add_child(_camera)

	var prefix := path.get_file().get_basename()
	var eye := ship_camera.global_position
	var heading := Basis(Vector3.UP, ship_camera.global_rotation.y)
	# The cockpit stands in front of the eye: it shows only in its own shot.
	var interior := ship.find_child("Interior", true, false) as Node3D
	if interior:
		interior.visible = false
	var saved := 0
	for view in VIEWS:
		_camera.global_transform = _view_from(eye, heading, view)
		_camera.make_current()
		saved += await _capture(world, "%s_%s" % [prefix, view["name"]])

	if interior:
		interior.visible = true
	ship_camera.make_current()
	saved += await _capture(world, "%s_cockpit" % prefix)
	if interior:
		interior.visible = false

	var objects := _place_objects(world, eye, heading)
	_camera.make_current()
	saved += await _capture(world, "%s_objects" % prefix)
	objects.queue_free()

	saved += await _shoot_cloud(world, eye, heading, prefix)

	_ocean_material = null
	_cloud = null
	world.queue_free()
	await get_tree().process_frame
	return saved


## The camera for [param view], standing at [param eye] with the ship's [param heading].
func _view_from(eye: Vector3, heading: Basis, view: Dictionary) -> Transform3D:
	var sun_flat := Vector3(_sun_direction.x, 0.0, _sun_direction.z)
	var turn: Basis = heading
	if view["turn"] is StringName and sun_flat.length() > 0.001:
		var toward := sun_flat.normalized() if view["turn"] == &"sun" else -sun_flat.normalized()
		turn = Basis.looking_at(toward, Vector3.UP)
	elif view["turn"] is float:
		turn = heading * Basis(Vector3.UP, deg_to_rad(view["turn"]))
	var pitch: float = view["pitch"] if view["pitch"] is float else minf(rad_to_deg(asin(clampf(_sun_direction.y, -1.0, 1.0))), 75.0)
	return Transform3D(turn * Basis(Vector3.RIGHT, deg_to_rad(pitch)), eye)


## The first [constant SHOT_OBJECTS] catalog objects, frozen in a ring facing the camera ahead
## of [param eye], each at a fixed tilt; the camera is left looking at them.
func _place_objects(world: Node3D, eye: Vector3, heading: Basis) -> Node3D:
	var holder := Node3D.new()
	holder.name = "ShotObjects"
	world.add_child(holder)
	var catalog := load(CATALOG_PATH) as ObjectCatalog
	var bodies: Array[Node3D] = []
	var lengths: Array[float] = []
	var entries := catalog.get_usable_entries()
	for i in mini(SHOT_OBJECTS, entries.size()):
		var body := entries[i].scene.instantiate() as Node3D
		if body is RigidBody3D:
			(body as RigidBody3D).freeze = true
		holder.add_child(body)
		bodies.append(body)
		lengths.append(_bounds_of(body).get_longest_axis_size())
	var longest := 1.0
	var total := 0.0
	for length in lengths:
		longest = maxf(longest, length)
		total += length
	var radius := maxf(total * 0.8 / TAU, longest * 0.6)
	var distance := (radius + longest) * 1.8
	holder.global_transform = Transform3D(heading, eye + heading * Vector3(0.0, 0.0, -distance))
	for i in bodies.size():
		var angle := TAU * i / bodies.size()
		var tilt := Basis.from_euler(Vector3(0.6 * i, 1.1 * i, 0.4 * i))
		bodies[i].transform = Transform3D(tilt, Vector3(cos(angle), sin(angle), 0.0) * radius)
	_camera.global_transform = Transform3D(heading, eye)
	return holder


## Forms a cloud ahead of the ship, lets it rise (cut short) and settle, and shoots it side-on to
## the sun from a little below, as players look up at clouds.
func _shoot_cloud(world: Node3D, eye: Vector3, heading: Basis, prefix: String) -> int:
	var manager := world.find_child("MassManager", true, false) as MassManager
	if manager == null:
		return 0
	_cloud = manager.form_cloud_near(eye, eye + heading * Vector3(0.0, 0.0, -30.0))
	if _cloud == null:
		return 0
	_show("Waiting for the cloud in %s…" % prefix)
	await get_tree().create_timer(CLOUD_RISE_TIME + CLOUD_SETTLE_TIME + 1.0).timeout
	_camera.make_current()
	return await _capture(world, "%s_cloud" % prefix)


func _aim_at_cloud() -> void:
	var bounds := _bounds_of(_cloud)
	if bounds.size == Vector3.ZERO:
		return
	var center := bounds.get_center()
	var side := _sun_direction.cross(Vector3.UP)
	if side.length() < 0.001:
		side = Vector3.RIGHT
	var from := (side.normalized() * cos(deg_to_rad(15.0)) + Vector3.DOWN * sin(deg_to_rad(15.0))).normalized()
	_camera.global_position = center + from * bounds.get_longest_axis_size() * 1.6
	_camera.look_at(center, Vector3.UP)


## Every mesh under [param node], as one box in world space.
func _bounds_of(node: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh as MeshInstance3D
		if instance.mesh == null or not instance.is_visible_in_tree():
			continue
		var box := instance.global_transform * instance.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


func _freeze_shader_time(world: Node) -> void:
	var seen := {}
	for node in world.find_children("*", "GeometryInstance3D", true, false):
		var instance := node as GeometryInstance3D
		var materials: Array[Material] = [instance.material_override, instance.material_overlay]
		if instance is MeshInstance3D and (instance as MeshInstance3D).mesh:
			var mesh_instance := instance as MeshInstance3D
			for surface in mesh_instance.mesh.get_surface_count():
				materials.append(mesh_instance.get_surface_override_material(surface))
				materials.append(mesh_instance.mesh.surface_get_material(surface))
		elif instance is MultiMeshInstance3D:
			pass
		for material in materials:
			if material is ShaderMaterial and not seen.has(material):
				seen[material] = true
				_freeze_material(material)


func _freeze_material(material: ShaderMaterial) -> void:
	for parameter in FROZEN_PARAMETERS:
		var value: Variant = material.get_shader_parameter(parameter)
		if value is float:
			material.set_shader_parameter(parameter, 0.0)
		elif value is Vector2:
			material.set_shader_parameter(parameter, Vector2.ZERO)
		elif value == null and material.shader and _shader_has(material.shader, parameter):
			material.set_shader_parameter(parameter, 0.0)


func _shader_has(shader: Shader, parameter: StringName) -> bool:
	for uniform in shader.get_shader_uniform_list():
		if uniform["name"] == parameter:
			return true
	return false


## Saves the screen as [param shot_name].png, with the world's HUDs and this tool's text hidden.
## Returns 1 when saved, else 0.
func _capture(world: Node, shot_name: String) -> int:
	var hidden: Array[CanvasLayer] = []
	for layer in world.find_children("*", "CanvasLayer", true, false):
		if (layer as CanvasLayer).visible:
			(layer as CanvasLayer).visible = false
			hidden.append(layer)
	_ui.visible = false
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_ui.visible = true
	for layer in hidden:
		layer.visible = true
	var file := _out_dir.path_join(shot_name + ".png")
	var error := image.save_png(file)
	if error != OK:
		push_error("LightingShots: couldn't save %s (error %d)." % [file, error])
		return 0
	return 1


## settings.txt: the Performance settings, window size and Godot version the shots were taken with.
func _write_settings() -> void:
	var lines: Array[String] = [
		"Taken %s with Godot %s" % [Time.get_datetime_string_from_system(), Engine.get_version_info()["string"]],
		"Window %s" % str(get_viewport().get_visible_rect().size),
		"Preset %s" % Graphics.get_preset(),
		"Lighting %s" % Lighting.get_choice(),
	]
	for setting in Graphics.SETTINGS:
		lines.append("%s: %s" % [setting, Graphics.get_setting(setting)])
	var file := FileAccess.open(_out_dir.path_join("settings.txt"), FileAccess.WRITE)
	if file:
		file.store_string("\n".join(lines) + "\n")


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var box := VBoxContainer.new()
	box.position = Vector2(24, 24)
	_ui.add_child(box)
	_label = Label.new()
	box.add_child(_label)
	_buttons = HBoxContainer.new()
	_buttons.visible = false
	box.add_child(_buttons)
	var open := Button.new()
	open.text = "Open folder"
	open.pressed.connect(func() -> void: OS.shell_open(ProjectSettings.globalize_path(_out_dir)))
	_buttons.add_child(open)
	var back := Button.new()
	back.text = "Back to menu"
	back.pressed.connect(SceneChanger.change_scene.bind(MENU_PATH))
	_buttons.add_child(back)


func _show(text: String) -> void:
	_label.text = text


func _finish(text: String) -> void:
	_show(text)
	if not _lighting_before.is_empty():
		Lighting.set_choice(_lighting_before, false)
	if _quit_when_done:
		get_tree().quit()
		return
	_buttons.visible = true
