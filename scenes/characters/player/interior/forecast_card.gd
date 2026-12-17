@tool
class_name ForecastCard
extends Node3D

## One objective card on the cockpit's forecast board (plan
## claude/plans/2026-12-17-objective-cards-plan.md): a retro weather-channel card showing one
## [ObjectiveCard]. [ShipInterior] stands three on the console's left wing and feeds each its card and
## percentage every frame ([method follow]).
## - The face ([code]card_face.gdshader[/code]): indigo to magenta, scanlines, a teal header bar, a
##   neon grid at the bottom and a cyan outline.
## - The header bar: the tier's weather icon (a striped sunset sun; the sun behind a cloud; a storm
##   cloud with a bolt), the card's name, and its points as dots.
## - The recipe, by kind: a count of items; one model's picture and its count; three models' pictures
##   with a count each; a big block among small dots; three of a group's models and a count; a ring
##   diagram with the shape it builds.
## - The percentage, big and yellow, over [code]CHANCE OF CLOUD[/code].
## When its card is met ([method play_met]) it flashes white, drops into the wing, and rises showing
## the board's new card. Built at [constant SIZE]; the cockpit scales it. Pictures of models come from
## the board's [ObjectPictures] and fill in when they're ready. Without a card it stays blank.

const FONT := preload("res://assets/ui/fonts/vcr_osd_mono/vcr_osd_mono.ttf")
const FaceShader := preload("res://assets/shaders/card_face.gdshader")
## The card's size as built, in metres.
const SIZE := Vector2(0.2, 0.28)
## The header bar's height (the face shader draws it).
const HEADER := 0.044
## A label's em height is its font size times this.
const PIXEL := 0.0005
## The font's glyph advance, in ems (it's monospaced).
const ADVANCE := 0.586
const TEXT_COLOR := Color(1.0, 0.95, 0.68)
const PERCENT_COLOR := Color(1.0, 0.85, 0.12)
const SHADOW_COLOR := Color(0.1, 0.0, 0.2)
const INK := Color(0.16, 0.04, 0.36)
const SUN_TOP := Color(1.0, 0.9, 0.25)
const SUN_BOTTOM := Color(1.0, 0.28, 0.6)
const CLOUD := Color(0.97, 0.97, 1.0)
const STORM := Color(0.3, 0.3, 0.46)
const BOLT := Color(1.0, 0.86, 0.15)
const RING := Color(1.0, 0.85, 0.1)
## How far in front of the face each layer sits.
const FLAT_DEPTH := 0.0008
const FRONT_DEPTH := 0.0011
const TEXT_DEPTH := 0.0016
const SHADOW_OFFSET := Vector3(0.0013, -0.0013, -0.0004)
## The recipe's middle, and the line its counts sit on.
const RECIPE_Y := 0.048
const COUNT_Y := -0.013
## The met animation: the flash, then the drop and the rise, in seconds.
const FLASH_TIME := 0.2
const DROP_TIME := 0.2
const RISE_TIME := 0.25
## How far it drops, in card heights.
const DROP_HEIGHTS := 1.15

enum Phase { IDLE, MET, DOWN }

## The card shown, or null.
var shown_card: ObjectiveCard
var title_label: Label3D
var percent_label: Label3D
var caption_label: Label3D

static var _font: FontFile
static var _flat_material: StandardMaterial3D

var _face: MeshInstance3D
var _flash: MeshInstance3D
var _header: Node3D
var _recipe: Node3D
var _signature: String = "-"
var _phase: Phase = Phase.IDLE
var _rest_position: Vector3
var _tween: Tween
## [Sprite3D, model path] pairs waiting for their pictures.
var _pending_pictures: Array = []


func _init() -> void:
	_build()


func _ready() -> void:
	_rest_position = position


## Shows [param card] (null for none) at [param percent], unless its met animation is running; then
## the board's new card. [param board] gives the pictures and the groups' models; null in the editor.
func follow(card: ObjectiveCard, percent: int, board: ObjectiveBoard) -> void:
	match _phase:
		Phase.MET:
			return
		Phase.DOWN:
			show_card(card, board)
			_rise()
		_:
			if get_signature(card) != _signature:
				show_card(card, board)
	set_percent(percent if card else -1)
	_fill_pictures(board)


## Builds the header and the recipe for [param card] (null: blank).
func show_card(card: ObjectiveCard, board: ObjectiveBoard) -> void:
	shown_card = card
	_signature = get_signature(card)
	_pending_pictures.clear()
	for node: Node3D in [_header, _recipe]:
		for child in node.get_children():
			child.free()
	if card == null:
		set_text(title_label, "")
		return
	_build_icon(card.tier)
	var dots_left := _build_points(card.points)
	set_text(title_label, card.title)
	title_label.font_size = fit_font_size(card.title, dots_left - 0.006 - title_label.position.x, 44)
	(title_label.get_child(0) as Label3D).font_size = title_label.font_size
	match card.kind:
		ObjectiveCard.Kind.COUNT:
			_build_count(card)
		ObjectiveCard.Kind.ONE_MODEL:
			_build_one_model(card)
		ObjectiveCard.Kind.NAMED:
			_build_named(card)
		ObjectiveCard.Kind.BIG_AND_SMALL:
			_build_big_and_small(card)
		ObjectiveCard.Kind.GROUP:
			var models: PackedStringArray = board.deck.group_models.get(card.group, PackedStringArray()) if board and board.deck else PackedStringArray()
			_build_group(card, models)
		ObjectiveCard.Kind.RINGS:
			_build_rings(card)
	_fill_pictures(board)


## Shows [param percent] in whole percent; below 0, no reading.
func set_percent(percent: int) -> void:
	set_text(percent_label, "%d%%" % percent if percent >= 0 else "--%")


## Flashes white, drops into the wing, then rises with the board's new card at the next [method follow].
func play_met() -> void:
	if Engine.is_editor_hint():
		return
	_phase = Phase.MET
	set_percent(100)
	if _tween:
		_tween.kill()
	position = _rest_position
	var flash_material := _flash.material_override as StandardMaterial3D
	_flash.visible = true
	_tween = create_tween()
	_tween.tween_property(flash_material, ^"albedo_color:a", 0.95, FLASH_TIME * 0.3)
	_tween.tween_property(flash_material, ^"albedo_color:a", 0.0, FLASH_TIME * 0.7)
	_tween.tween_property(self, ^"position:y", _rest_position.y - SIZE.y * scale.y * DROP_HEIGHTS, DROP_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(func() -> void:
		_flash.visible = false
		_phase = Phase.DOWN)


## True while the met animation runs (the flash and the drop, not the rise).
func is_playing_met() -> bool:
	return _phase != Phase.IDLE


## The texts of the recipe's labels, in order.
func get_recipe_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for node in _recipe.get_children():
		if node is Label3D:
			texts.append((node as Label3D).text)
	return texts


## The model of each picture in the recipe, in order.
func get_picture_models() -> PackedStringArray:
	var models := PackedStringArray()
	for node in _recipe.get_children():
		if node is Sprite3D:
			models.append(node.get_meta(&"model", ""))
	return models


## What the card shows, as text: a change means it must be rebuilt.
static func get_signature(card: ObjectiveCard) -> String:
	if card == null:
		return ""
	return "%d|%d|%d|%d|%s|%s|%d|%s|%s|%s" % [card.get_instance_id(), card.tier, card.kind, card.count,
			",".join(card.models), str(card.counts), card.singles, card.group, card.title,
			card.shape.resource_path if card.shape else ""]


## The biggest font size up to [param base] at which [param text] fits in [param width] metres.
static func fit_font_size(text: String, width: float, base: int) -> int:
	if text.is_empty():
		return base
	return clampi(floori(width / (text.length() * ADVANCE * PIXEL)), 8, base)


## Sets the text of [param label] and of its drop shadow.
static func set_text(label: Label3D, text: String) -> void:
	label.text = text
	if label.get_child_count() > 0:
		(label.get_child(0) as Label3D).text = text


## The card's font: VCR OSD Mono as a multichannel signed distance field, so it stays sharp at any
## size and angle.
static func get_font() -> FontFile:
	if _font == null:
		_font = FONT.duplicate() as FontFile
		_font.multichannel_signed_distance_field = true
	return _font


# ==============================================================================
# BUILDING
# ==============================================================================

func _build() -> void:
	_face = MeshInstance3D.new()
	_face.name = "Face"
	var quad := QuadMesh.new()
	quad.size = SIZE
	_face.mesh = quad
	var face_material := ShaderMaterial.new()
	face_material.shader = FaceShader
	face_material.set_shader_parameter(&"card_size", SIZE)
	face_material.set_shader_parameter(&"header_height", HEADER)
	_face.material_override = face_material
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_face)

	_header = Node3D.new()
	_header.name = "Header"
	add_child(_header)
	_recipe = Node3D.new()
	_recipe.name = "Recipe"
	add_child(_recipe)
	var header_y := SIZE.y * 0.5 - HEADER * 0.5
	title_label = _add_text(self, "Title", "", 44, Vector2(-0.054, header_y), TEXT_COLOR, HORIZONTAL_ALIGNMENT_LEFT)
	percent_label = _add_text(self, "Percent", "--%", 116, Vector2(0.0, -0.068), PERCENT_COLOR)
	caption_label = _add_text(self, "Caption", "CHANCE OF CLOUD", 31, Vector2(0.0, -0.118), Color.WHITE)

	_flash = MeshInstance3D.new()
	_flash.name = "Flash"
	_flash.mesh = quad
	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_material.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	flash_material.render_priority = 1
	_flash.material_override = flash_material
	_flash.position.z = 0.003
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)


func _rise() -> void:
	_phase = Phase.IDLE
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"position:y", _rest_position.y, RISE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## The tier's weather icon at the header's left.
func _build_icon(tier: ObjectiveCard.Tier) -> void:
	var center := Vector2(-0.076, SIZE.y * 0.5 - HEADER * 0.5)
	var s := 0.032
	match tier:
		ObjectiveCard.Tier.EASY:
			_add_sun(_header, center, s * 0.5)
		ObjectiveCard.Tier.MEDIUM:
			_add_sun(_header, center + Vector2(0.18, 0.15) * s, s * 0.36)
			_add_cloud(_header, center + Vector2(-0.06, -0.1) * s, s * 0.8, CLOUD, FRONT_DEPTH)
		ObjectiveCard.Tier.HARD:
			_add_cloud(_header, center + Vector2(0.0, 0.14) * s, s * 0.9, STORM, FLAT_DEPTH)
			var bolt := PackedVector2Array()
			for point: Vector2 in [Vector2(-0.02, 0.12), Vector2(0.14, 0.12), Vector2(0.02, -0.08),
					Vector2(-0.02, 0.12), Vector2(0.02, -0.08), Vector2(-0.14, -0.08),
					Vector2(-0.06, -0.03), Vector2(0.14, -0.03), Vector2(-0.1, -0.44)]:
				bolt.append(center + point * s)
			_add_flat(_header, "Bolt", bolt, BOLT, FRONT_DEPTH)


## The points as dots at the header's right. Returns the dots' left edge.
func _build_points(points: int) -> float:
	var right := SIZE.x * 0.5 - 0.012
	var step := 0.012
	var y := SIZE.y * 0.5 - HEADER * 0.5
	var triangles := PackedVector2Array()
	for i in points:
		triangles.append_array(_disc(Vector2(right - 0.0045 - i * step, y), 0.0042, 16))
	_add_flat(_header, "Points", triangles, TEXT_COLOR, FLAT_DEPTH)
	return right - points * step


func _build_count(card: ObjectiveCard) -> void:
	var number := str(card.count)
	_add_text(_recipe, "Count", number, fit_font_size(number, 0.16, 116), Vector2(0.0, RECIPE_Y - 0.002), Color.WHITE)
	_add_text(_recipe, "Items", "ITEMS", 40, Vector2(0.0, COUNT_Y), TEXT_COLOR)


func _build_one_model(card: ObjectiveCard) -> void:
	if not card.models.is_empty():
		_add_picture(card.models[0], Vector2(0.0, RECIPE_Y), 0.072)
	_add_text(_recipe, "Count", "x%d" % card.count, 48, Vector2(0.0, COUNT_Y), Color.WHITE)


func _build_named(card: ObjectiveCard) -> void:
	for i in card.models.size():
		var x := (i - (card.models.size() - 1) * 0.5) * 0.062
		_add_picture(card.models[i], Vector2(x, RECIPE_Y), 0.056)
		var wanted := card.counts[i] if i < card.counts.size() else 0
		_add_text(_recipe, "Count%d" % i, "x%d" % wanted, 40, Vector2(x, COUNT_Y), Color.WHITE)


func _build_big_and_small(card: ObjectiveCard) -> void:
	var block_center := Vector2(-0.05, RECIPE_Y)
	var block := 0.046
	_add_flat(_recipe, "Block", _rect(block_center, Vector2(block, block)), TEXT_COLOR, FLAT_DEPTH)
	var number := str(card.count)
	var on_block := _add_text(_recipe, "BigCount", number, fit_font_size(number, block - 0.008, 56), block_center, INK)
	(on_block.get_child(0) as Label3D).visible = false
	_add_text(_recipe, "Plus", "+", 52, Vector2(-0.007, RECIPE_Y), TEXT_COLOR)
	var dot := 0.009
	var gap := 0.005
	var per_row := 5
	var shown := mini(card.singles, per_row * 2)
	var rows := ceili(shown / float(per_row))
	var dots := PackedVector2Array()
	for i in shown:
		var column := i % per_row
		@warning_ignore("integer_division")
		var row := i / per_row
		var x := 0.052 + (column - (per_row - 1) * 0.5) * (dot + gap)
		var y := RECIPE_Y + ((rows - 1) * 0.5 - row) * (dot + gap)
		dots.append_array(_rect(Vector2(x, y), Vector2(dot, dot)))
	_add_flat(_recipe, "Singles", dots, TEXT_COLOR, FLAT_DEPTH)
	_add_text(_recipe, "Big", "BIG", 36, Vector2(block_center.x, COUNT_Y), Color.WHITE)
	_add_text(_recipe, "Count", "x%d" % card.singles, 40, Vector2(0.052, COUNT_Y), Color.WHITE)


func _build_group(card: ObjectiveCard, models: PackedStringArray) -> void:
	var shown := mini(models.size(), 3)
	for i in shown:
		var model := models[floori(i * models.size() / float(shown))]
		_add_picture(model, Vector2((i - (shown - 1) * 0.5) * 0.06, RECIPE_Y + 0.002), 0.054)
	_add_text(_recipe, "Count", "x%d" % card.count, 48, Vector2(0.0, COUNT_Y), Color.WHITE)


## The ring diagram (an object flying through a ring) and the shape the hits build.
func _build_rings(card: ObjectiveCard) -> void:
	var streaks := PackedVector2Array()
	for i in 3:
		var y := RECIPE_Y + (i - 1) * 0.0065
		streaks.append_array(_bar(Vector2(-0.094 + absf(i - 1) * 0.004, y), Vector2(-0.079, y), 0.0018))
	_add_flat(_recipe, "Streaks", streaks, TEXT_COLOR, FLAT_DEPTH)
	var object := _rect(Vector2.ZERO, Vector2(0.013, 0.013))
	for i in object.size():
		object[i] = Vector2(-0.067, RECIPE_Y) + object[i].rotated(0.35)
	_add_flat(_recipe, "Object", object, Color.WHITE, FLAT_DEPTH)
	_add_flat(_recipe, "Ring", _ring(Vector2(-0.03, RECIPE_Y), 0.017, 0.022, 0.42, 28), RING, FLAT_DEPTH)
	if card.shape:
		_add_shape(card.shape, Vector2(0.052, RECIPE_Y), 0.046, card.shape.target_color)
	_add_text(_recipe, "Count", "x%d" % card.count, 48, Vector2(0.0, COUNT_Y), Color.WHITE)


## [param shape]'s strokes drawn as bars, fitted into a square [param box] wide at [param center]; a 3D
## shape is seen from a little above and to the side.
func _add_shape(shape: SculptureShape, center: Vector2, box: float, color: Color) -> void:
	var view := Basis.IDENTITY if shape.is_flat() else Basis(Vector3.RIGHT, deg_to_rad(22.0)) * Basis(Vector3.UP, deg_to_rad(32.0))
	var points := PackedVector2Array()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in shape.strokes:
		var seen := view * point
		points.append(Vector2(seen.x, seen.y))
		low = low.min(points[-1])
		high = high.max(points[-1])
	var fit := box / maxf(maxf(high.x - low.x, high.y - low.y), 0.001)
	var middle := (low + high) * 0.5
	var bars := PackedVector2Array()
	for i in shape.get_stroke_count():
		bars.append_array(_bar(center + (points[i * 2] - middle) * fit, center + (points[i * 2 + 1] - middle) * fit, 0.0048))
	_add_flat(_recipe, "Shape", bars, color, FLAT_DEPTH)


## A picture of [param model], [param size] across at [param center], filled in when it's ready.
func _add_picture(model: String, center: Vector2, size: float) -> void:
	var sprite := Sprite3D.new()
	sprite.name = "Picture"
	sprite.set_meta(&"model", model)
	sprite.set_meta(&"size", size)
	sprite.position = Vector3(center.x, center.y, TEXT_DEPTH)
	sprite.shaded = false
	sprite.double_sided = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_recipe.add_child(sprite)
	_pending_pictures.append([sprite, model])


func _fill_pictures(board: ObjectiveBoard) -> void:
	if _pending_pictures.is_empty() or board == null:
		return
	var pictures := board.get_pictures()
	for pending: Array in _pending_pictures.duplicate():
		var sprite := pending[0] as Sprite3D
		var picture := pictures.get_picture(pending[1])
		if picture and is_instance_valid(sprite):
			sprite.texture = picture
			sprite.pixel_size = float(sprite.get_meta(&"size")) / maxf(picture.get_width(), 1.0)
			_pending_pictures.erase(pending)


## A label with a drop shadow (a dark copy just behind it), [param font_size] at [param at].
func _add_text(parent: Node3D, label_name: String, text: String, font_size: int, at: Vector2, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var label := _make_label(label_name, text, font_size, color, align)
	label.position = Vector3(at.x, at.y, TEXT_DEPTH)
	var shadow := _make_label("Shadow", text, font_size, SHADOW_COLOR, align)
	shadow.position = SHADOW_OFFSET
	label.add_child(shadow)
	parent.add_child(label)
	return label


func _make_label(label_name: String, text: String, font_size: int, color: Color, align: HorizontalAlignment) -> Label3D:
	var label := Label3D.new()
	label.name = label_name
	label.text = text
	label.font = get_font()
	label.font_size = font_size
	label.pixel_size = PIXEL
	label.outline_size = 0
	label.modulate = color
	label.horizontal_alignment = align
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return label


## A flat shape on the card from [param triangles] (three points each, in card metres) in one colour,
## or in [param colors] per point, [param depth] in front of the face.
func _add_flat(parent: Node3D, flat_name: String, triangles: PackedVector2Array, color: Color, depth: float,
		colors: PackedColorArray = PackedColorArray()) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = flat_name
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	if triangles.is_empty():
		return instance
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for point in triangles:
		vertices.append(Vector3(point.x, point.y, depth))
		normals.append(Vector3.BACK)
	if colors.size() != triangles.size():
		colors = PackedColorArray()
		colors.resize(triangles.size())
		colors.fill(color)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	instance.mesh = mesh
	instance.material_override = _get_flat_material()
	return instance


## A striped sunset sun: a disc, yellow at the top to pink at the bottom, cut by gaps that widen
## toward its bottom.
func _add_sun(parent: Node3D, center: Vector2, radius: float) -> void:
	# The gaps, as (top, bottom) in radii from the middle, downward.
	var gaps: Array[Vector2] = [Vector2(-0.12, -0.2), Vector2(-0.36, -0.48), Vector2(-0.62, -0.78)]
	var triangles := PackedVector2Array()
	var colors := PackedColorArray()
	var strips := 24
	for i in strips:
		var top := 1.0 - i * 2.0 / strips
		var bottom := top - 2.0 / strips
		var middle := (top + bottom) * 0.5
		if gaps.any(func(gap: Vector2) -> bool: return middle < gap.x and middle > gap.y):
			continue
		var top_half := sqrt(maxf(1.0 - top * top, 0.0))
		var bottom_half := sqrt(maxf(1.0 - bottom * bottom, 0.0))
		var corners := [Vector2(-top_half, top), Vector2(top_half, top), Vector2(bottom_half, bottom),
				Vector2(-top_half, top), Vector2(bottom_half, bottom), Vector2(-bottom_half, bottom)]
		for corner: Vector2 in corners:
			triangles.append(center + corner * radius)
			colors.append(SUN_BOTTOM.lerp(SUN_TOP, (corner.y + 1.0) * 0.5))
	_add_flat(parent, "Sun", triangles, Color.WHITE, FLAT_DEPTH, colors)


## A cartoon cloud [param width] wide: three puffs on a flat bottom.
func _add_cloud(parent: Node3D, center: Vector2, width: float, color: Color, depth: float) -> void:
	var triangles := PackedVector2Array()
	triangles.append_array(_disc(center + Vector2(-0.24, -0.04) * width, 0.2 * width, 20))
	triangles.append_array(_disc(center + Vector2(0.03, 0.08) * width, 0.27 * width, 20))
	triangles.append_array(_disc(center + Vector2(0.27, -0.04) * width, 0.19 * width, 20))
	triangles.append_array(_rect(center + Vector2(0.01, -0.12) * width, Vector2(0.54, 0.16) * width))
	_add_flat(parent, "Cloud", triangles, color, depth)


static func _get_flat_material() -> StandardMaterial3D:
	if _flat_material == null:
		_flat_material = StandardMaterial3D.new()
		_flat_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flat_material.vertex_color_use_as_albedo = true
		_flat_material.vertex_color_is_srgb = true
		_flat_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flat_material


static func _rect(center: Vector2, size: Vector2) -> PackedVector2Array:
	var h := size * 0.5
	return PackedVector2Array([center + Vector2(-h.x, h.y), center + Vector2(h.x, h.y), center + Vector2(h.x, -h.y),
			center + Vector2(-h.x, h.y), center + Vector2(h.x, -h.y), center + Vector2(-h.x, -h.y)])


static func _disc(center: Vector2, radius: float, segments: int) -> PackedVector2Array:
	var triangles := PackedVector2Array()
	for i in segments:
		triangles.append(center)
		triangles.append(center + Vector2.from_angle(TAU * i / segments) * radius)
		triangles.append(center + Vector2.from_angle(TAU * (i + 1) / segments) * radius)
	return triangles


## A ring from [param inner] to [param outer] radius, squashed sideways to [param squash], so it
## looks like a hoop seen from the side.
static func _ring(center: Vector2, inner: float, outer: float, squash: float, segments: int) -> PackedVector2Array:
	var triangles := PackedVector2Array()
	var scale_x := Vector2(squash, 1.0)
	for i in segments:
		var a := Vector2.from_angle(TAU * i / segments) * scale_x
		var b := Vector2.from_angle(TAU * (i + 1) / segments) * scale_x
		triangles.append_array([center + a * inner, center + a * outer, center + b * outer,
				center + a * inner, center + b * outer, center + b * inner])
	return triangles


## A bar [param width] wide from [param from] to [param to], running half its width past each end so
## bars meeting at a joint close it.
static func _bar(from: Vector2, to: Vector2, width: float) -> PackedVector2Array:
	var along := (to - from).normalized() * width * 0.5
	var side := along.orthogonal()
	var a := from - along
	var b := to + along
	return PackedVector2Array([a + side, b + side, b - side, a + side, b - side, a - side])
