class_name FashionShow
extends CanvasLayer

## The end-of-round fashion show (plan claude/plans/2026-12-05-sculpture-fashion-show-plan.md): every
## cloud the players made stands around a round, turning stage, a carousel, on a stage of its own
## (its own 3D world in a [SubViewport]) over the paused game, which isn't drawn meanwhile.
## The carousel brings each cloud in turn, in the order they were made, to the spotlit front:
## - it poses as it was built, in its objects' own colours, turning slowly about its X and Z axes,
##   with a card of its stats beside it, the objective cards it met and their points first
## - near the end of its pose it bursts into its cloud look, as it did when it formed, and stays a
##   cloud for the rest of the show
## After the last cloud, the camera pulls back over the whole carousel for the finale, with the
## round's points and totals, then the show starts again. [code]launch_station_prev[/code] /
## [code]launch_station_next[/code] step through it; the *Main menu* button, or no input for
## [member idle_return_time], asks to leave ([signal leave_requested]; the [RoundHud] goes).
## Every cloud is at one scale, so they keep their true sizes against one another ([CarouselLayout]).
## The stand-ins are plain copies of the clouds' meshes: the clouds themselves are never touched.
## Call [method setup] before adding it.

## Asks to go back to the main menu: the menu button, or nobody touched anything for a while.
signal leave_requested

const Layout := preload("res://scripts/sculpture/carousel_layout.gd")
const Stats := preload("res://scripts/sculpture/sculpture_stats.gd")
const CLOUD_MATERIAL := preload("res://assets/materials/sculpture_cloud.tres")

@export_group("Timing")
## Seconds the carousel takes to bring the next cloud to the front.
@export var carousel_time: float = 1.0
## Seconds each cloud poses at the front, its burst included.
@export var pose_time: float = 4.0
## Seconds of the pose its burst into the cloud look takes, at the end of its first pose.
@export var burst_time: float = 1.5
## Seconds of the finale, the camera's pull back included.
@export var finale_time: float = 8.0
## Seconds the camera takes to pull back for the finale.
@export var finale_pull_time: float = 2.0
## With no input for this long, the show asks to leave for the menu. 0 never does.
@export var idle_return_time: float = 180.0

@export_group("Stage")
## Seconds for one full turn of every cloud about its X, Y and Z axes; 0 doesn't turn about that one.
@export var turn_periods: Vector3 = Vector3(24.0, 0.0, 37.0)
## How much of the view's height the biggest cloud fills, at the front, as it turns.
@export_range(0.1, 1.0, 0.05) var fit_share: float = 0.6
## Least space (stage units) between neighbouring clouds, and between a cloud and the platform.
@export var gap: float = 0.4
## The carousel's smallest radius (stage units).
@export var min_ring_radius: float = 4.0
## How far the platform reaches past the clouds' ring (stage units).
@export var platform_margin: float = 1.5
## How far the camera stands from the front spot (stage units).
@export var camera_distance: float = 12.0
## How far the camera looks down at the front spot, and at the carousel in the finale (degrees).
@export var camera_pitch: float = 14.0
@export var finale_pitch: float = 32.0
## How far left the stage sits on screen, to leave room for the card: the camera's sideways shift
## ([member Camera3D.h_offset]) as a share of its distance, so it holds in the finale too.
@export var stage_shift: float = 0.26
## The finale camera's distance, times the carousel's reach.
@export var finale_distance_scale: float = 2.3
## Seconds for one turn of the carousel during the finale; 0 holds it still.
@export var finale_spin_period: float = 60.0
## The sun's energy in the finale, when the spotlight is off and every cloud is lit alike.
@export var finale_sun_energy: float = 1.2

@export_group("Burst")
## The puff-up of a cloud forming, as [SculptureFx] plays it (setup reads them from the world's).
@export var cloud_pop: float = 0.5
@export var cloud_swell: float = 0.2
@export var cloud_pop_time: float = 0.15
@export var cloud_settle_time: float = 1.2

## The clouds' stats ([SculptureStats]) in the order made, and the round's length in seconds.
var clouds: Array = []
var round_length: float = 0.0
## Where the clouds stand ([CarouselLayout]).
var layout: Layout

var _models: Array[Model] = []
## The cloud at the front, or the cloud count during the finale.
var _index: int = 0
var _phase_time: float = 0.0
var _clock: float = 0.0
var _angle: float = 0.0
var _from_angle: float = 0.0
var _to_angle: float = 0.0
## 0 at the front spot, 1 pulled back for the finale.
var _camera_back: float = 0.0
var _camera_from: float = 0.0
var _front_view := Transform3D.IDENTITY
var _finale_view := Transform3D.IDENTITY
var _finale_distance: float = 1.0
var _spot_energy: float = 1.0
var _sun_energy: float = 1.0
var _idle: float = 0.0
var _left: bool = false
var _hid_world: bool = false

@onready var _camera: Camera3D = %Camera
@onready var _carousel: Node3D = %Carousel
@onready var _platform: Node3D = %Platform
@onready var _rim: Node3D = %Rim
@onready var _cloud_holders: Node3D = %Clouds
@onready var _spot: SpotLight3D = %Spot
@onready var _sun: DirectionalLight3D = %Sun
@onready var _title: Label = %Title
@onready var _stats: Label = %Stats
@onready var _menu_button: Button = %MenuButton


## One cloud's stand-in on the carousel.
class Model:
	var stats: Stats
	## At its place on the rim, scaled to the show's scale.
	var holder: Node3D
	## Turns about the cloud's middle.
	var pose: Node3D
	## Each object, placed as built; the burst puffs them up around their middles.
	var pieces: Array[Node3D] = []
	var piece_starts: Array[Transform3D] = []
	var piece_middles := PackedVector3Array()
	var meshes: Array[MeshInstance3D] = []
	## Its ridge lines and puffs, shown from the burst on.
	var extras: Array[Node3D] = []
	## Its own copy of the cloud material.
	var material: ShaderMaterial
	var is_cloud: bool = false
	## Seconds into its burst, or -1 when it isn't bursting.
	var burst_age: float = -1.0
	var turn_phase: float = 0.0


## Hands the show the round's clouds ([SculptureStats], in the order made), the round's length in
## seconds, and the world's [SculptureFx] for the burst's puff-up (null keeps this show's numbers).
func setup(cloud_stats: Array, length: float, fx: Node = null) -> void:
	clouds = cloud_stats.duplicate()
	round_length = length
	if fx:
		cloud_pop = fx.get(&"cloud_pop")
		cloud_swell = fx.get(&"cloud_swell")
		cloud_pop_time = fx.get(&"cloud_pop_time")
		cloud_settle_time = fx.get(&"cloud_settle_time")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := get_tree().root
	if not root.disable_3d:
		root.disable_3d = true
		_hid_world = true
	_spot_energy = _spot.light_energy
	_sun_energy = _sun.light_energy
	_build_stage()
	_menu_button.pressed.connect(leave)
	_menu_button.grab_focus()
	restart()


func _exit_tree() -> void:
	if _hid_world:
		get_tree().root.disable_3d = false
		_hid_world = false


func _process(delta: float) -> void:
	_clock += delta
	_idle += delta
	if Input.is_action_just_pressed(&"launch_station_next"):
		note_input()
		next()
	elif Input.is_action_just_pressed(&"launch_station_prev"):
		note_input()
		previous()
	if idle_return_time > 0.0 and _idle >= idle_return_time:
		leave()
	_advance(delta)
	for model in _models:
		_turn(model)
		_update_burst(model, delta)
	_place_carousel_and_camera()


func _input(event: InputEvent) -> void:
	if (event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion
			or event is InputEventJoypadButton):
		note_input()
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.3:
		note_input()


## Someone touched a control: the wait before going back to the menu starts over.
func note_input() -> void:
	_idle = 0.0


## Asks to go back to the main menu, once.
func leave() -> void:
	if _left:
		return
	_left = true
	leave_requested.emit()


## Starts the show over: the first cloud at the front, posing. Clouds that have burst stay clouds.
func restart() -> void:
	_camera_back = 0.0
	if _models.is_empty():
		_index = 0
		_update_card()
	else:
		_go_to(0, -1)
		_phase_time = carousel_time
		_angle = _to_angle
	_place_carousel_and_camera()


## Turns the carousel on to the next cloud now (or the finale after the last one).
func next() -> void:
	if not _models.is_empty():
		_go_to(_index + 1, -1)


## Turns the carousel back to the previous cloud now (or the finale before the first one).
func previous() -> void:
	if not _models.is_empty():
		_go_to(_index - 1, 1)


## The cloud at the front (0 is the first made), or the cloud count during the finale.
func get_current_index() -> int:
	return _index


func is_finale() -> bool:
	return not _models.is_empty() and _index == _models.size()


func get_model_count() -> int:
	return _models.size()


## Cloud [param index]'s stand-in: its holder on the carousel.
func get_model_node(index: int) -> Node3D:
	return _models[index].holder


## True once cloud [param index]'s stand-in has burst into its cloud look.
func is_cloud_look(index: int) -> bool:
	return _models[index].is_cloud


## The card's title and stats lines for what's at the front now.
func get_card_text() -> String:
	return _title.text + "\n" + _stats.text


# ==============================================================================
# THE SHOW
# ==============================================================================

func _go_to(index: int, direction: int) -> void:
	var count := _models.size()
	_index = wrapi(index, 0, count + 1)
	_phase_time = 0.0
	_from_angle = _angle
	_camera_from = _camera_back
	if _index < count:
		_to_angle = _angle_toward(-layout.angles[_index], direction)
	_update_card()


## The carousel angle that puts [param target] at the front, turning the carousel from where it is
## the way [param direction] says (-1 brings the next cloud round, +1 the previous one).
func _angle_toward(target: float, direction: int) -> float:
	var turn := fposmod(target - _angle, TAU) if direction > 0 else fposmod(_angle - target, TAU)
	if turn > TAU - 0.0001:
		turn = 0.0
	return _angle + turn if direction > 0 else _angle - turn


func _advance(delta: float) -> void:
	var count := _models.size()
	if count == 0:
		return
	_phase_time += delta
	if _index < count:
		var move := clampf(_phase_time / carousel_time, 0.0, 1.0) if carousel_time > 0.0 else 1.0
		var eased := smoothstep(0.0, 1.0, move)
		_angle = lerpf(_from_angle, _to_angle, eased)
		_camera_back = lerpf(_camera_from, 0.0, eased)
		var model := _models[_index]
		if not model.is_cloud and _phase_time >= carousel_time + pose_time - burst_time:
			_start_burst(model)
		if _phase_time >= carousel_time + pose_time:
			_go_to(_index + 1, -1)
	else:
		if finale_spin_period > 0.0:
			_angle -= TAU / finale_spin_period * delta
		var pull := clampf(_phase_time / finale_pull_time, 0.0, 1.0) if finale_pull_time > 0.0 else 1.0
		_camera_back = lerpf(_camera_from, 1.0, smoothstep(0.0, 1.0, pull))
		if _phase_time >= finale_time:
			_go_to(0, -1)


func _turn(model: Model) -> void:
	var time := _clock + model.turn_phase
	model.pose.basis = (Basis(Vector3.RIGHT, _turn_angle(time, turn_periods.x))
			* Basis(Vector3.UP, _turn_angle(time, turn_periods.y))
			* Basis(Vector3.BACK, _turn_angle(time, turn_periods.z)))


func _turn_angle(time: float, period: float) -> float:
	return TAU * time / period if period > 0.0 else 0.0


## The cloud look from now on: its own cloud material in a white burst, its ridges and puffs, and
## every object puffing up as it did when the cloud formed.
func _start_burst(model: Model) -> void:
	model.is_cloud = true
	model.burst_age = 0.0
	for mesh_instance in model.meshes:
		mesh_instance.material_override = model.material
	for extra in model.extras:
		extra.visible = true
	model.material.set_shader_parameter(&"burst", 1.0)


func _update_burst(model: Model, delta: float) -> void:
	if model.burst_age < 0.0:
		return
	model.burst_age += delta
	var age := model.burst_age
	# Exponential, as the cloud's own: a short white-hot flash, then a long soft settle.
	var burst := pow(2.0, -10.0 * age / maxf(burst_time, 0.01)) if age < burst_time else 0.0
	model.material.set_shader_parameter(&"burst", burst)
	var factor := 1.0 + cloud_swell
	if age < cloud_pop_time:
		factor = lerpf(1.0, 1.0 + cloud_pop, ease(age / cloud_pop_time, 0.5))
	elif age < cloud_pop_time + cloud_settle_time:
		var settle := (age - cloud_pop_time) / cloud_settle_time
		factor = lerpf(1.0 + cloud_pop, 1.0 + cloud_swell, smoothstep(0.0, 1.0, settle))
	for i in model.pieces.size():
		var start := model.piece_starts[i]
		var middle := model.piece_middles[i]
		model.pieces[i].transform = Transform3D(start.basis * factor, middle + (start.origin - middle) * factor)
	if age >= maxf(burst_time, cloud_pop_time + cloud_settle_time):
		model.burst_age = -1.0


func _place_carousel_and_camera() -> void:
	_carousel.rotation.y = _angle
	_camera.global_transform = _front_view.interpolate_with(_finale_view, _camera_back)
	_camera.h_offset = stage_shift * lerpf(camera_distance, _finale_distance, _camera_back)
	_spot.light_energy = _spot_energy * (1.0 - _camera_back)
	_sun.light_energy = lerpf(_sun_energy, finale_sun_energy, _camera_back)


# ==============================================================================
# THE CARD
# ==============================================================================

func _update_card() -> void:
	var count := _models.size()
	if count == 0:
		_title.text = "No clouds this time"
		_stats.text = ""
	elif _index >= count:
		var points := 0
		for model in _models:
			points += model.stats.points
		_title.text = "%s  ·  %s" % [_plural(count, "cloud"), _plural(points, "point")]
		_stats.text = "\n".join(_get_total_lines())
	else:
		var stats: Stats = _models[_index].stats
		_title.text = "Cloud %d of %d" % [_index + 1, count]
		if not stats.shape_name.is_empty():
			_title.text += "  ·  %s" % stats.shape_name
		_stats.text = "\n".join(_get_cloud_lines(stats))


func _get_cloud_lines(stats: Stats) -> PackedStringArray:
	var lines := PackedStringArray()
	if not stats.cards.is_empty():
		lines.append("%s  ·  %s" % [" + ".join(stats.cards), _plural(stats.points, "point")])
	lines.append(_plural(stats.parts, "object"))
	lines.append("%s m across" % _number(stats.get_size()))
	lines.append("%s m³" % _number(stats.get_volume()))
	if not String(stats.common_group).is_empty():
		lines.append("mostly %s" % stats.common_group)
	lines.append("made at %s" % _clock_text(stats.formed_at))
	lines.append(_plural(stats.target_hits, "target hit"))
	lines.append("%d launched by you" % stats.launched)
	lines.append(_plural(stats.bites, "Zurd bite"))
	return lines


func _get_total_lines() -> PackedStringArray:
	var parts := 0
	var volume := 0.0
	var bites := 0
	for model in _models:
		parts += model.stats.parts
		volume += model.stats.get_volume()
		bites += model.stats.bites
	var lines := PackedStringArray()
	lines.append("%s in all" % _plural(parts, "object"))
	lines.append("%s m³ in all" % _number(volume))
	lines.append(_plural(bites, "Zurd bite"))
	if round_length > 0.0:
		lines.append("a %d-minute round" % roundi(round_length / 60.0))
	return lines


static func _plural(count: int, noun: String) -> String:
	return "%d %s%s" % [count, noun, "" if count == 1 else "s"]


static func _number(value: float) -> String:
	return "%d" % roundi(value) if value >= 100.0 else "%.1f" % value


static func _clock_text(seconds: float) -> String:
	var whole := floori(maxf(seconds, 0.0))
	return "%d:%02d" % [floori(whole / 60.0), whole % 60]


# ==============================================================================
# BUILDING THE STAGE
# ==============================================================================

func _build_stage() -> void:
	var reaches := PackedFloat32Array()
	for stats: Stats in clouds:
		# Room for the burst's swell.
		reaches.append(stats.get_reach() * (1.0 + cloud_swell))
	var view_height := 2.0 * camera_distance * tan(deg_to_rad(_camera.fov) * 0.5)
	layout = Layout.new(reaches, fit_share * view_height, gap, min_ring_radius)
	var radius := layout.ring_radius
	_carousel.position = Vector3(0.0, 0.0, -radius)
	var platform_radius := radius + platform_margin
	for disc: Node3D in [_platform, _rim]:
		disc.scale = Vector3(platform_radius, 1.0, platform_radius)
	for i in clouds.size():
		_models.append(_build_model(clouds[i], i))

	var look_height := 0.0
	var biggest := 0.0
	for i in layout.lifts.size():
		look_height = maxf(look_height, layout.lifts[i])
		biggest = maxf(biggest, layout.reaches[i])
	if layout.lifts.is_empty():
		look_height = 2.0
	var target := Vector3(0.0, look_height, 0.0)
	var pitch := deg_to_rad(camera_pitch)
	_front_view = _view_from(target, pitch, camera_distance)
	var finale_target := Vector3(0.0, look_height * 0.5, -radius)
	var finale_reach := radius + biggest + platform_margin
	_finale_distance = finale_reach * finale_distance_scale
	_finale_view = _view_from(finale_target, deg_to_rad(finale_pitch), _finale_distance)
	# The spotlight hangs over the front spot, wide enough for the biggest cloud.
	var spot_from := target + Vector3(0.0, camera_distance, camera_distance * 0.25)
	_spot.global_transform = Transform3D(Basis.looking_at(target - spot_from, Vector3.UP), spot_from)
	var spot_reach := spot_from.distance_to(target)
	_spot.spot_range = spot_reach * 2.0
	_spot.spot_angle = rad_to_deg(atan((biggest + gap) / spot_reach)) + 4.0 if biggest > 0.0 else 20.0


static func _view_from(target: Vector3, pitch: float, distance: float) -> Transform3D:
	var eye := target + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	return Transform3D(Basis.looking_at(target - eye, Vector3.UP), eye)


## A stand-in for the cloud in [param stats], the [param index]th made: plain copies of its object
## meshes placed as built, around its middle, at its place on the rim.
func _build_model(stats: Stats, index: int) -> Model:
	var model := Model.new()
	model.stats = stats
	model.turn_phase = index * 7.3
	model.holder = Node3D.new()
	model.holder.name = "Cloud%d" % (index + 1)
	_cloud_holders.add_child(model.holder)
	model.holder.position = layout.get_position(index)
	model.holder.scale = Vector3.ONE * layout.scale
	model.pose = Node3D.new()
	model.pose.name = "Pose"
	model.holder.add_child(model.pose)
	var body := Node3D.new()
	body.name = "Body"
	body.position = -stats.bounds.get_center()
	model.pose.add_child(body)
	for i in stats.piece_poses.size():
		var piece := Node3D.new()
		piece.transform = stats.piece_poses[i]
		body.add_child(piece)
		model.pieces.append(piece)
		model.piece_starts.append(stats.piece_poses[i])
	model.piece_middles = stats.piece_middles

	var template: ShaderMaterial = null
	for i in stats.meshes.size():
		var source: MeshInstance3D = stats.meshes[i]
		if not is_instance_valid(source):
			continue
		if template == null:
			template = source.material_override as ShaderMaterial
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		copy.transform = stats.mesh_locals[i]
		for surface in source.get_surface_override_material_count():
			copy.set_surface_override_material(surface, source.get_surface_override_material(surface))
		var tint: Variant = source.get_instance_shader_parameter(&"base_tint")
		if tint != null:
			copy.set_instance_shader_parameter(&"base_tint", tint)
		model.pieces[stats.mesh_pieces[i]].add_child(copy)
		model.meshes.append(copy)
		for child in source.get_children():
			var extra := _copy_extra(child)
			if extra:
				extra.visible = false
				copy.add_child(extra)
				model.extras.append(extra)

	model.material = (template if template else CLOUD_MATERIAL).duplicate() as ShaderMaterial
	model.material.set_shader_parameter(&"burst", 0.0)
	# For its darker base: where its middle is in this stage's world, and its reach.
	model.material.set_shader_parameter(&"cloud_middle_y", layout.lifts[index])
	model.material.set_shader_parameter(&"cloud_radius", layout.reaches[index])
	return model


## A plain copy of a cloud's ridge lines or puffs ([CloudSky]), or null for anything else.
static func _copy_extra(node: Node) -> Node3D:
	if node.name == Stats.PUFFS_NAME and node is MultiMeshInstance3D:
		var puffs := node as MultiMeshInstance3D
		var puffs_copy := MultiMeshInstance3D.new()
		puffs_copy.multimesh = puffs.multimesh
		puffs_copy.material_override = puffs.material_override
		puffs_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puffs_copy.transform = puffs.transform
		return puffs_copy
	if node.name == Stats.RIDGES_NAME and node is MeshInstance3D:
		var ridges := node as MeshInstance3D
		var ridges_copy := MeshInstance3D.new()
		ridges_copy.mesh = ridges.mesh
		ridges_copy.material_override = ridges.material_override
		ridges_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ridges_copy.extra_cull_margin = ridges.extra_cull_margin
		ridges_copy.transform = ridges.transform
		return ridges_copy
	return null
