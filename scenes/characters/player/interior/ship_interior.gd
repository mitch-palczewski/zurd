@tool
class_name ShipInterior
extends Node3D

## The cockpit's interior (plans claude/plans/2026-12-05-ship-interior-plan.md and
## 2026-12-08-simpler-ship-interior-plan.md): placeholder geometry, grey with a checker and stamped
## TEMP, until a modelled interior replaces it. Built in code from boxes around the camera (which
## sits at the cockpit's origin, looking down -Z), so it can be tuned here and shows in the editor too
## (the built parts aren't saved). It sits under the cockpit's `Interior`, so it leans into turns.
## - A dashboard across the bottom of the view: a centre box straight ahead and a wing on each side
##   turned toward the camera, a step lower and running on under the centre so the seams close. A
##   lower box at the right wing's inner end is the shelf for the object pedestal. A rail runs along
##   each box's front edge ([member rail], the ship's lockout glow).
## - Three gauge faces standing on the centre box: launch stamina (left), the round (middle: the
##   clock, clouds made and the objective cards' points) and the Threat Level (right, five pips; the
##   Zurds' level shows in it).
## - The forecast board on the left wing: the [ObjectiveBoard]'s three cards (easy, medium, hard, left
##   to right), each a [ForecastCard] square to the screen in front of the wing, from the bottom of the
##   view up, with its percentage. Without a board (a scene without GameSystems) they stay blank. In
##   the game the board hangs from the cockpit itself, not the leaning interior, so it stays level and
##   in view through turns; it shows only while the interior does.

## The render layer everything in the cockpit is on (Project Settings: Cockpit; Lighting Design
## Doc §8): in the game, every visual under the cockpit's Interior (this, the object pedestal and
## the objects it shows, as they come) goes on it alone and casts no shadows. The cockpit's own
## light lights only this layer, and the world's sun and the reflection camera leave it out, so
## the dashboard looks the same whichever way the ship turns.
const COCKPIT_LAYER := 19
const LIT := Color(0.92, 0.92, 0.92)
const UNLIT := Color(0.2, 0.2, 0.2)
const WARNING := Color(1.0, 0.22, 0.15)
const PlaceholderShader := preload("res://assets/shaders/checkerboard.gdshader")

## Distance from the camera to each box's front face, measured straight out from the face.
@export var dash_radius: float = 1.0
## How far each box reaches back from its front face.
@export var dash_depth: float = 0.3
## Height of the centre box's top, and how far below it the wings' tops sit.
@export var dash_height: float = -0.63
@export var wing_drop: float = 0.03
## Height of the boxes' bottoms (out of view).
@export var dash_bottom: float = -1.5
## How far the wings are turned from straight ahead, in degrees. The boxes meet halfway between
## facings, so every box is as wide as the angle between facings allows.
@export var wing_angle: float = 70.0
## How far each wing runs on under the box beside it, closing the seam behind their front edges.
@export var seam_overlap: float = 0.15
## The shelf at the right wing's inner end: its width along the wing, its height and its depth.
@export var shelf_width: float = 0.55
@export var shelf_height: float = -0.7
@export var shelf_depth: float = 0.4
## The rail's thickness.
@export var rail_thickness: float = 0.026
## The bar's segments in the stamina gauge.
@export var stamina_segments: int = 10
## The ship's launch stamina, shown on the left gauge.
@export var stamina: LaunchStamina
@export_group("Forecast board")
## The board's inner and outer edges, as angles to the left of straight ahead, in degrees. The three
## cards share it (easy outermost), each as wide on screen. Within about 60° the outer card shows
## whole on a 16:9 monitor.
@export var board_inner_angle: float = 33.5
@export var board_outer_angle: float = 59.5
## The gap between cards, as a share of the board's width.
@export var card_gap: float = 0.015
## How far below eye level the cards' tops are, in degrees: level on screen, so each card has the same
## room.
@export var card_top_angle: float = 21.8
## How far below eye level the cards reach, in degrees: past the bottom of the view, so they stand on
## its floor even as the cockpit leans.
@export var card_bottom_angle: float = 49.0
## How far below eye level the cards' contents may reach, in degrees: just above the bottom of the
## ship camera's view (45° below, half its 90° vertical field of view).
@export var view_bottom_angle: float = 44.0
## How close each card stands, as a share of the distance to the dashboard behind it.
@export var card_depth_share: float = 0.92
@export_group("")

## The rail along the dashboard's front edges. The ship's [LaunchStamina] pulses it red while
## launching is locked out.
@onready var rail: MeshInstance3D = $Rail

var clock_label: Label3D
var round_label: Label3D
var stamina_cells: Array[MeshInstance3D] = []
var threat_pips: Array[MeshInstance3D] = []
## The forecast board's cards: easy, medium, hard.
var forecast_cards: Array[ForecastCard] = []

var _built: Node3D
# The cockpit's Interior, whose visuals go on the cockpit layer (in the game).
var _cockpit: Node3D
var _keeper: Node
var _director: Node
var _board: ObjectiveBoard
# The forecast board's node: moved to the cockpit in the game.
var _forecast: Node3D
var _time: float = 0.0
var _materials: Dictionary = {}


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		# Not in the editor: the saved nodes (the rail, the pedestal) would be saved with the layer.
		return
	_cockpit = get_parent() as Node3D if get_parent() is Node3D else self
	put_on_cockpit_layer(_cockpit)
	get_tree().node_added.connect(_on_node_added)
	EventBus.objective_met.connect(_on_objective_met)
	# Deferred: the cockpit is still readying its children.
	_hold_forecast_level.call_deferred()


## Puts every visual in [param root]'s subtree (itself included) on the cockpit layer alone, casting
## no shadows.
static func put_on_cockpit_layer(root: Node) -> void:
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "VisualInstance3D", true, false))
	for node in nodes:
		_put_on_cockpit_layer(node)


static func _put_on_cockpit_layer(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = 1 << (COCKPIT_LAYER - 1)
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _on_node_added(node: Node) -> void:
	if not node is VisualInstance3D or not is_instance_valid(_cockpit):
		return
	if _cockpit.is_ancestor_of(node) or (is_instance_valid(_forecast) and _forecast.is_ancestor_of(node)):
		_put_on_cockpit_layer(node)


## Moves the forecast board from the leaning interior to the cockpit itself (the interior's parent,
## which carries the camera), so the interior's lean into turns doesn't tip it out of view. It stays on
## the cockpit layer and shows only while the interior does.
func _hold_forecast_level() -> void:
	var holder := _cockpit.get_parent() as Node3D if _cockpit != self else null
	if holder == null or not is_instance_valid(_forecast):
		return
	_forecast.reparent(holder, false)
	put_on_cockpit_layer(_forecast)
	_on_interior_visibility_changed()
	_cockpit.visibility_changed.connect(_on_interior_visibility_changed)


func _on_interior_visibility_changed() -> void:
	if is_instance_valid(_forecast):
		_forecast.visible = _cockpit.visible


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_time += delta
	_update_stamina()
	_update_round()
	_update_threat()
	_update_forecast()


## Lit cells of the stamina bar.
func get_stamina_lit() -> int:
	return stamina_cells.filter(func(cell: MeshInstance3D) -> bool: return cell.material_override != _material(&"cell_off")).size()


## Lit pips of the Threat gauge.
func get_threat_lit() -> int:
	return threat_pips.filter(func(pip: MeshInstance3D) -> bool: return pip.material_override != _material(&"cell_off")).size()


# ==============================================================================
# READINGS
# ==============================================================================

func _update_stamina() -> void:
	if stamina == null or stamina_cells.is_empty():
		return
	var fill := clampf(stamina.display_value / maxf(stamina.max_stamina, 0.001), 0.0, 1.0)
	var lit := ceili(fill * stamina_cells.size() - 0.001)
	var lit_material := _material(&"cell_on")
	if stamina.is_exhausted:
		lit = stamina_cells.size()
		lit_material = _material(&"cell_warning") if stamina.get_lockout_pulse() > 0.5 else _material(&"cell_on")
	for i in stamina_cells.size():
		stamina_cells[i].material_override = lit_material if i < lit else _material(&"cell_off")


func _update_round() -> void:
	if clock_label == null:
		return
	if _keeper == null or not is_instance_valid(_keeper):
		_keeper = get_tree().get_first_node_in_group(&"round_keeper")
	if _keeper == null:
		clock_label.text = "--:--"
		clock_label.modulate = LIT
		round_label.text = "free flight"
		return
	clock_label.text = _keeper.call(&"get_clock_text")
	round_label.text = "clouds %d  ·  %d pts" % [_keeper.get(&"clouds_made"), _keeper.call(&"get_points")]
	var ending: bool = _keeper.call(&"is_ending")
	clock_label.modulate = LIT.lerp(WARNING, 0.5 + 0.5 * sin(_time * TAU * 1.5)) if ending else LIT


func _update_threat() -> void:
	if threat_pips.is_empty():
		return
	if _director == null or not is_instance_valid(_director):
		_director = get_tree().get_first_node_in_group(&"zurd_director")
	var level: int = _director.call(&"get_threat_level") if _director else 0
	for i in threat_pips.size():
		var on := i < level
		threat_pips[i].material_override = (_material(&"cell_warning") if level >= 4 else _material(&"cell_on")) if on else _material(&"cell_off")


func _update_forecast() -> void:
	if forecast_cards.is_empty():
		return
	if _board == null or not is_instance_valid(_board):
		_board = get_tree().get_first_node_in_group(ObjectiveBoard.GROUP) as ObjectiveBoard
	for tier in forecast_cards.size():
		var card: ObjectiveCard = _board.get_card(tier) if _board else null
		forecast_cards[tier].follow(card, _board.get_percent(tier) if _board else 0, _board)


## Every card the board reset drops away for its new one; the met ones flash first. A card already
## dropping (the second of two clouds in a frame) carries on.
func _on_objective_met(_mass: SculptureMass, cards: Array) -> void:
	if _board == null or not is_instance_valid(_board):
		_board = get_tree().get_first_node_in_group(ObjectiveBoard.GROUP) as ObjectiveBoard
	for tier in forecast_cards.size():
		var forecast := forecast_cards[tier]
		var now: ObjectiveCard = _board.get_card(tier) if _board else null
		if forecast.is_playing_met() or now == forecast.shown_card:
			continue
		forecast.play_met(cards.any(func(card: ObjectiveCard) -> bool: return card != null and card.tier == tier))


# ==============================================================================
# BUILDING
# ==============================================================================

func _build() -> void:
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	_built.name = "Built"
	add_child(_built)
	stamina_cells.clear()
	threat_pips.clear()
	forecast_cards.clear()

	# Each box spans from one seam to the next, measured along its front face from straight in
	# front of the camera. The wings run on under the centre, and the shelf under the centre too.
	var half := dash_radius * tan(deg_to_rad(wing_angle * 0.5))
	var wing_height := dash_height - wing_drop
	var rail_surface := SurfaceTool.new()
	rail_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_panel("Centre", 0.0, -half, half, dash_height, dash_depth, rail_surface)
	_add_panel("LeftWing", -wing_angle, -half, half + seam_overlap, wing_height, dash_depth, rail_surface)
	_add_panel("Shelf", wing_angle, -half - seam_overlap, -half + shelf_width, shelf_height, shelf_depth, rail_surface)
	_add_panel("RightWing", wing_angle, -half + shelf_width, half, wing_height, dash_depth, rail_surface)
	rail_surface.set_material(_material(&"rail"))
	var rail_mesh := rail_surface.commit()
	if Engine.is_editor_hint():
		# Not on the saved Rail node: the built mesh would be saved into the scene.
		_add_mesh("RailPreview", rail_mesh)
	elif rail:
		rail.mesh = rail_mesh
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_build_stamina_gauge(_add_gauge("StaminaGauge", -0.47, Vector2(0.36, 0.14)))
	_build_round_gauge(_add_gauge("RoundGauge", 0.0, Vector2(0.48, 0.16)))
	_build_threat_gauge(_add_gauge("ThreatGauge", 0.44, Vector2(0.29, 0.14)))
	_build_forecast()
	_stamp_temp()


## The frame of a box facing [param angle] degrees from straight ahead (positive to the right): X
## runs along its front face to the right, Z toward the camera, and the origin is the point of its
## front face straight in front of the camera, at the height [param top].
func _panel_frame(angle: float, top: float) -> Transform3D:
	var facing := Basis(Vector3.UP, -deg_to_rad(angle))
	return Transform3D(facing, facing * Vector3(0.0, top, -dash_radius))


## A box facing [param angle], from [param from] to [param to] along its front face, its top at
## [param top], reaching [param depth] back; its rail goes into [param rail_surface].
func _add_panel(panel_name: String, angle: float, from: float, to: float, top: float, depth: float, rail_surface: SurfaceTool) -> void:
	var frame := _panel_frame(angle, top)
	var middle := (from + to) * 0.5
	var box := _add_box(_built, panel_name, Vector3(to - from, top - dash_bottom, depth), Vector3.ZERO, _material(&"placeholder"))
	box.transform = frame * Transform3D(Basis.IDENTITY, Vector3(middle, (dash_bottom - top) * 0.5, -depth * 0.5))
	var bar := BoxMesh.new()
	bar.size = Vector3(to - from, rail_thickness, rail_thickness)
	rail_surface.append_from(bar, 0, frame * Transform3D(Basis.IDENTITY, Vector3(middle, 0.0, 0.0)))


## A gauge face standing on the centre box, [param x] to the right of the middle, facing the camera,
## [param size] across. Its contents go on the returned node, at z 0 on the face.
func _add_gauge(gauge_name: String, x: float, size: Vector2) -> Node3D:
	var at := Vector3(x, dash_height + size.y * 0.45, -dash_radius - 0.1)
	var gauge := Node3D.new()
	gauge.name = gauge_name
	gauge.transform = Transform3D(Basis.looking_at(at, Vector3.UP), at)
	_built.add_child(gauge)
	_add_box(gauge, "Face", Vector3(size.x, size.y, 0.02), Vector3(0.0, 0.0, -0.01), _material(&"face"))
	var contents := Node3D.new()
	contents.name = "Contents"
	contents.position.z = 0.002
	gauge.add_child(contents)
	return contents


func _build_stamina_gauge(gauge: Node3D) -> void:
	gauge.add_child(_label("Title", "STAMINA", 28, Vector3(0.0, 0.035, 0.0)))
	var width := 0.3
	var gap := 0.006
	var cell := (width - gap * (stamina_segments - 1)) / stamina_segments
	for i in stamina_segments:
		var x := -width * 0.5 + cell * 0.5 + i * (cell + gap)
		stamina_cells.append(_add_box(gauge, "Cell%d" % i, Vector3(cell, 0.035, 0.003), Vector3(x, -0.018, 0.0), _material(&"cell_off")))


func _build_round_gauge(gauge: Node3D) -> void:
	clock_label = _label("Clock", "--:--", 72, Vector3(0.0, 0.02, 0.0))
	gauge.add_child(clock_label)
	round_label = _label("Round", "free flight", 26, Vector3(0.0, -0.045, 0.0))
	gauge.add_child(round_label)


func _build_threat_gauge(gauge: Node3D) -> void:
	gauge.add_child(_label("Title", "THREAT", 28, Vector3(0.0, 0.035, 0.0)))
	for i in 5:
		var pip := MeshInstance3D.new()
		pip.name = "Pip%d" % i
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.016
		mesh.bottom_radius = 0.016
		mesh.height = 0.004
		mesh.radial_segments = 16
		mesh.rings = 0
		pip.mesh = mesh
		pip.rotation.x = PI * 0.5
		pip.position = Vector3(-0.088 + i * 0.044, -0.018, 0.0)
		pip.material_override = _material(&"cell_off")
		pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gauge.add_child(pip)
		threat_pips.append(pip)


## The forecast board's three cards on the left wing, square to the screen (so the wide view doesn't
## skew them) and just in front of the dashboard: each from [member card_top_angle] below eye level
## down past the bottom of the view ([member card_bottom_angle]), sharing the board's width on screen
## ([member board_inner_angle] to [member board_outer_angle]). A met card drops out of view.
func _build_forecast() -> void:
	var forecast := Node3D.new()
	forecast.name = "Forecast"
	_built.add_child(forecast)
	_forecast = forecast
	var inner := tan(deg_to_rad(board_inner_angle))
	var outer := tan(deg_to_rad(board_outer_angle))
	var gap := (outer - inner) * card_gap
	var width := (outer - inner - gap * 2.0) / 3.0
	var top := tan(deg_to_rad(card_top_angle))
	var bottom := tan(deg_to_rad(card_bottom_angle))
	var contents_bottom := minf(tan(deg_to_rad(view_bottom_angle)), bottom)
	for tier in 3:
		# Slopes: how far left of straight ahead, per metre ahead.
		var far := outer - tier * (width + gap)
		var near := far - width
		var depth := minf(_dashboard_depth(far), dash_radius) * card_depth_share
		var card := ForecastCard.new(Vector2(width, bottom - top) * depth, (contents_bottom - top) * depth)
		card.name = "Card%d" % tier
		card.position = Vector3(-(far + near) * 0.5, -(top + bottom) * 0.5, -1.0) * depth
		forecast.add_child(card)
		forecast_cards.append(card)


## How far ahead of the camera the left wing's front face is where it's seen at [param slope] to the
## left (metres left per metre ahead).
func _dashboard_depth(slope: float) -> float:
	var frame := _panel_frame(-wing_angle, 0.0)
	var origin := Vector2(frame.origin.x, -frame.origin.z)
	var along := Vector2(frame.basis.x.x, -frame.basis.x.z)
	var s := -(origin.x + slope * origin.y) / (along.x + slope * along.y)
	return origin.y + along.y * s


## "TEMP" stamped along the boxes' fronts, to mark them as placeholder art: at each angle, on the
## box seen there.
func _stamp_temp() -> void:
	var stamps := Node3D.new()
	stamps.name = "TempStamps"
	_built.add_child(stamps)
	var half_angle := wing_angle * 0.5
	var shelf_end := -dash_radius * tan(deg_to_rad(half_angle)) + shelf_width
	for angle: float in [-80.0, -50.0, -15.0, 15.0, 48.0, 75.0]:
		var facing := -wing_angle if angle < -half_angle else (wing_angle if angle > half_angle else 0.0)
		var x := dash_radius * tan(deg_to_rad(angle - facing))
		var top := dash_height if facing == 0.0 else dash_height - wing_drop
		if facing > 0.0 and x < shelf_end:
			top = shelf_height
		var stamp := _label("Temp", "TEMP", 64, Vector3.ZERO)
		stamp.modulate = Color(0.08, 0.08, 0.08, 0.8)
		stamp.transform = _panel_frame(facing, top) * Transform3D(Basis.IDENTITY, Vector3(x, -0.07, 0.003))
		stamps.add_child(stamp)


func _label(label_name: String, text: String, font_size: int, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.0009
	label.outline_size = 0
	label.modulate = LIT
	label.position = at
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label


func _add_mesh(mesh_name: String, mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_built.add_child(instance)
	return instance


func _add_box(parent: Node3D, box_name: String, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = box_name
	var box := BoxMesh.new()
	box.size = size
	instance.mesh = box
	instance.material_override = material
	instance.position = at
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _material(material_name: StringName) -> Material:
	if _materials.has(material_name):
		return _materials[material_name]
	var material: Material
	match material_name:
		&"placeholder":
			# A grey checker, the usual look of placeholder geometry.
			var checker := ShaderMaterial.new()
			checker.shader = PlaceholderShader
			checker.set_shader_parameter(&"color_a", Color(0.34, 0.34, 0.36))
			checker.set_shader_parameter(&"color_b", Color(0.42, 0.42, 0.44))
			checker.set_shader_parameter(&"square_size", 0.1)
			checker.set_shader_parameter(&"roughness", 0.8)
			material = checker
		&"rail":
			# Plain, so the ship's lockout glow can copy it.
			var plain := StandardMaterial3D.new()
			plain.albedo_color = Color(0.55, 0.55, 0.57)
			material = plain
		&"face":
			var face := StandardMaterial3D.new()
			face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			face.albedo_color = Color(0.06, 0.06, 0.06)
			material = face
		&"cell_on", &"cell_warning", &"cell_off":
			var cell := StandardMaterial3D.new()
			cell.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var colors := {&"cell_on": LIT, &"cell_warning": WARNING, &"cell_off": UNLIT}
			cell.albedo_color = colors[material_name]
			material = cell
	_materials[material_name] = material
	return material
