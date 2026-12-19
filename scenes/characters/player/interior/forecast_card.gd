@tool
class_name ForecastCard
extends Node3D

## One objective card on the cockpit's forecast board (plan
## claude/plans/2026-12-17-objective-cards-plan.md): a plain TV weather-forecast card showing one
## [ObjectiveCard]. [ShipInterior] stands three on the console's left wing and feeds each its card and
## percentage every frame ([method follow]). From the top:
## - a navy header bar with the card's name and its points as dots;
## - a big weather icon for its tier: a sun (easy), a sun behind a cloud (medium), a storm cloud with
##   a bolt (hard);
## - the recipe, by kind: a count of items; one model's picture and its count; three models' pictures
##   with a count each; a big block among small dots; three of a group's models and a count; a ring
##   diagram with the shape it builds;
## - the percentage, big, over [code]CHANCE OF CLOUD[/code], on a darker band.
## The face is [code]card_face.gdshader[/code]. Everything is laid out in card widths and fitted to
## the part of the card on screen ([member shown_height]): shrunk when it doesn't fit, the room left
## over going to the icon and the gaps. When its card is met ([method play_met]) it flashes white,
## drops out of view, and rises showing the board's new card. Pictures of models come from the board's
## [ObjectPictures] and fill in when they're ready. Without a card it stays blank.

const FONT := preload("res://assets/ui/fonts/barlow_condensed/barlow_condensed_bold.ttf")
const FaceShader := preload("res://assets/shaders/card_face.gdshader")
## A label's em height is its font size times this.
const PIXEL := 0.0005
const TEXT_COLOR := Color(1.0, 1.0, 1.0)
const PALE := Color(0.84, 0.92, 1.0)
const POINTS_COLOR := Color(1.0, 0.84, 0.22)
const SHADOW_COLOR := Color(0.02, 0.07, 0.22)
const INK := Color(0.05, 0.16, 0.4)
const SUN_TOP := Color(1.0, 0.93, 0.35)
const SUN_BOTTOM := Color(1.0, 0.6, 0.08)
const CLOUD_TOP := Color(1.0, 1.0, 1.0)
const CLOUD_BOTTOM := Color(0.78, 0.84, 0.92)
const STORM_TOP := Color(0.6, 0.63, 0.72)
const STORM_BOTTOM := Color(0.3, 0.33, 0.43)
const BOLT := Color(1.0, 0.85, 0.15)
const RING := Color(1.0, 0.85, 0.1)
## How far in front of the face each layer sits, in metres.
const FLAT_DEPTH := 0.0008
const FRONT_DEPTH := 0.0011
const TEXT_DEPTH := 0.0016
## The layout at full size, in card widths, from the top down: the header bar, the icon (it grows
## to [constant ICON_MAX] with room to spare), the gaps after the header, after the icon and before
## the band, the percentage and the caption (their em heights), and the margins in the band.
const HEADER := 0.2
const ICON := 0.42
const ICON_MAX := 0.62
const GAPS := [0.05, 0.04, 0.06]
const PERCENT := 0.34
const CAPTION := 0.1
const BAND_PAD := 0.04
const BOTTOM_MARGIN := 0.06
## The side margin, in card widths.
const SIDE := 0.06
## The met animation: the flash, then the drop and the rise, in seconds.
const FLASH_TIME := 0.2
const DROP_TIME := 0.2
const RISE_TIME := 0.25

enum Phase { IDLE, MET, DOWN }

## The card's size, in metres.
var card_size: Vector2
## How much of the card, from its top, is on screen, in metres: its contents stay in it.
var shown_height: float
## The card shown, or null.
var shown_card: ObjectiveCard
var title_label: Label3D
var percent_label: Label3D
var caption_label: Label3D

static var _font: FontFile
static var _flat_material: StandardMaterial3D

var _face: MeshInstance3D
var _face_material: ShaderMaterial
var _flash: MeshInstance3D
var _content: Node3D
var _recipe: Node3D
## A card width at the size the contents are drawn, in metres.
var _unit: float = 0.2
var _signature: String = "-"
var _phase: Phase = Phase.IDLE
var _rest_position: Vector3
var _tween: Tween
## [Sprite3D, model path] pairs waiting for their pictures.
var _pending_pictures: Array = []


## A card [param size] in metres, of which the top [param shown] metres are on screen (all of it when
## not given).
func _init(size: Vector2 = Vector2(0.2, 0.3), shown: float = -1.0) -> void:
	card_size = size
	shown_height = size.y if shown <= 0.0 else minf(shown, size.y)
	_build()
	show_card(null, null)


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


## Lays the card out for [param card] (null: blank).
func show_card(card: ObjectiveCard, board: ObjectiveBoard) -> void:
	shown_card = card
	_signature = get_signature(card)
	_pending_pictures.clear()
	if _content:
		_content.free()
	_content = Node3D.new()
	_content.name = "Content"
	add_child(_content)
	_recipe = Node3D.new()
	_recipe.name = "Recipe"
	_content.add_child(_recipe)

	var recipe_height := get_recipe_height(card.kind if card else ObjectiveCard.Kind.COUNT)
	var layout := _layout(recipe_height)
	_face_material.set_shader_parameter(&"header_height", HEADER * _unit)
	_face_material.set_shader_parameter(&"band_top", layout["band_top"] * _unit)
	_face_material.set_shader_parameter(&"corner_radius", 0.05 * card_size.x)
	_face_material.set_shader_parameter(&"border_width", 0.012 * card_size.x)
	_face_material.set_shader_parameter(&"line_width", 0.01 * card_size.x)

	var dots_left := card_size.x * 0.5 - _m(SIDE)
	if card:
		dots_left = _build_points(card.points)
	var title_left := -card_size.x * 0.5 + _m(SIDE)
	title_label = _add_text(_content, "Title", card.title if card else "", 0.14, Vector2(title_left, _y(HEADER * 0.5)),
			TEXT_COLOR, HORIZONTAL_ALIGNMENT_LEFT, dots_left - _m(0.03) - title_left)
	percent_label = _add_text(_content, "Percent", "--%", PERCENT, Vector2(0.0, _y(layout["percent"])), TEXT_COLOR,
			HORIZONTAL_ALIGNMENT_CENTER, _m(1.0 - SIDE * 2.0), "100%")
	caption_label = _add_text(_content, "Caption", "CHANCE OF CLOUD", CAPTION, Vector2(0.0, _y(layout["caption"])), PALE,
			HORIZONTAL_ALIGNMENT_CENTER, _m(1.0 - SIDE * 2.0))
	if card == null:
		return
	_build_icon(card.tier, Vector2(0.0, _y(layout["icon"])), _m(layout["icon_size"]))
	var top: float = layout["recipe"]
	match card.kind:
		ObjectiveCard.Kind.COUNT:
			_build_count(card, top)
		ObjectiveCard.Kind.ONE_MODEL:
			_build_one_model(card, top)
		ObjectiveCard.Kind.NAMED:
			_build_named(card, top)
		ObjectiveCard.Kind.BIG_AND_SMALL:
			_build_big_and_small(card, top)
		ObjectiveCard.Kind.GROUP:
			var models: PackedStringArray = board.deck.group_models.get(card.group, PackedStringArray()) if board and board.deck else PackedStringArray()
			_build_group(card, models, top)
		ObjectiveCard.Kind.RINGS:
			_build_rings(card, top)
	_fill_pictures(board)


## Shows [param percent] in whole percent; below 0, no reading.
func set_percent(percent: int) -> void:
	set_text(percent_label, "%d%%" % percent if percent >= 0 else "--%")


## Drops out of view (a met card flashing white first), then rises with the board's new card at the next
## [method follow].
## [param met]: true for a card that was met, which shows 100% and flashes first; the board's other
## cards, reset with it, drop with it without the flash.
func play_met(met := true) -> void:
	if Engine.is_editor_hint():
		return
	_phase = Phase.MET
	if met:
		set_percent(100)
	if _tween:
		_tween.kill()
	position = _rest_position
	_tween = create_tween()
	if met:
		var flash_material := _flash.material_override as StandardMaterial3D
		_flash.visible = true
		_tween.tween_property(flash_material, ^"albedo_color:a", 0.95, FLASH_TIME * 0.3)
		_tween.tween_property(flash_material, ^"albedo_color:a", 0.0, FLASH_TIME * 0.7)
	else:
		# Waits out the met card's flash, so the board's cards drop together.
		_tween.tween_interval(FLASH_TIME)
	_tween.tween_property(self, ^"position:y", _rest_position.y - shown_height * 1.1, DROP_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_tween.tween_callback(func() -> void:
		_flash.visible = false
		_phase = Phase.DOWN)


## True while the met animation runs (the flash and the drop, not the rise).
func is_playing_met() -> bool:
	return _phase != Phase.IDLE


## True while it flashes white, as a met card does before it drops.
func is_flashing() -> bool:
	return _flash.visible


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


## How tall a recipe of [param kind] is, in card widths.
static func get_recipe_height(kind: ObjectiveCard.Kind) -> float:
	match kind:
		ObjectiveCard.Kind.COUNT:
			return 0.4
		ObjectiveCard.Kind.ONE_MODEL:
			return 0.56
		ObjectiveCard.Kind.NAMED:
			return 0.42
	return 0.44


## What the card shows, as text: a change means it must be rebuilt.
static func get_signature(card: ObjectiveCard) -> String:
	if card == null:
		return ""
	return "%d|%d|%d|%d|%s|%s|%d|%s|%s|%s" % [card.get_instance_id(), card.tier, card.kind, card.count,
			",".join(card.models), str(card.counts), card.singles, card.group, card.title,
			card.shape.resource_path if card.shape else ""]


## The font size for an em height of [param em] metres, smaller if [param text] would be wider than
## [param width] metres (0: no limit).
static func fit_font_size(text: String, em: float, width: float = 0.0) -> int:
	var size := maxi(roundi(em / PIXEL), 1)
	if text.is_empty() or width <= 0.0:
		return size
	var per_size := get_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * PIXEL / 100.0
	return clampi(floori(width / maxf(per_size, 1e-6)), 1, size)


## Sets the text of [param label] and of its drop shadow.
static func set_text(label: Label3D, text: String) -> void:
	label.text = text
	if label.get_child_count() > 0:
		(label.get_child(0) as Label3D).text = text


## The card's font: Barlow Condensed Bold as a multichannel signed distance field, so it stays sharp
## at any size.
static func get_font() -> FontFile:
	if _font == null:
		_font = FONT.duplicate() as FontFile
		_font.multichannel_signed_distance_field = true
	return _font


# ==============================================================================
# LAYOUT
# ==============================================================================

## Where the parts go for a recipe [param recipe] card widths tall, in card widths from the top at
## the drawn size: the icon's middle and size, the recipe's top, the band's top, and the middles of
## the percentage and the caption. Sets [member _unit]: shrunk to fit the part on screen, or full
## size with the room left over shared by the icon and the gaps.
func _layout(recipe: float) -> Dictionary:
	var band := BAND_PAD + PERCENT + 0.02 + CAPTION + BOTTOM_MARGIN
	var natural: float = HEADER + ICON + recipe + band + GAPS[0] + GAPS[1] + GAPS[2]
	var room := shown_height / card_size.x
	var fit := minf(room / natural, 1.0)
	_unit = card_size.x * fit
	var extra := maxf(room - natural, 0.0)
	var icon := ICON + minf(extra * 0.5, ICON_MAX - ICON)
	var gap := (extra - (icon - ICON)) / 3.0
	var icon_top: float = HEADER + GAPS[0] + gap
	var recipe_top: float = icon_top + icon + GAPS[1] + gap
	var band_top: float = recipe_top + recipe + GAPS[2] + gap
	return {
		"icon": icon_top + icon * 0.5,
		"icon_size": icon,
		"recipe": recipe_top,
		"band_top": band_top,
		"percent": band_top + BAND_PAD + PERCENT * 0.5,
		"caption": band_top + BAND_PAD + PERCENT + 0.02 + CAPTION * 0.5,
	}


## [param widths] card widths at the drawn size, in metres.
func _m(widths: float) -> float:
	return widths * _unit


## The height on the card of a point [param from_top] card widths below its top.
func _y(from_top: float) -> float:
	return card_size.y * 0.5 - from_top * _unit


## A point [param x] card widths right of the middle and [param from_top] below the top.
func _at(x: float, from_top: float) -> Vector2:
	return Vector2(_m(x), _y(from_top))


# ==============================================================================
# BUILDING
# ==============================================================================

func _build() -> void:
	var quad := QuadMesh.new()
	quad.size = card_size
	_face = MeshInstance3D.new()
	_face.name = "Face"
	_face.mesh = quad
	_face_material = ShaderMaterial.new()
	_face_material.shader = FaceShader
	_face_material.set_shader_parameter(&"card_size", card_size)
	_face.material_override = _face_material
	_face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_face)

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


## The points as dots at the header's right. Returns the dots' left edge.
func _build_points(points: int) -> float:
	var right := card_size.x * 0.5 - _m(SIDE)
	var radius := _m(0.026)
	var step := _m(0.07)
	var triangles := PackedVector2Array()
	for i in points:
		triangles.append_array(_disc(Vector2(right - radius - i * step, _y(HEADER * 0.5)), radius, 16))
	_add_flat(_content, "Points", triangles, POINTS_COLOR, FLAT_DEPTH)
	return right - points * step


## The tier's weather icon, [param size] across at [param center].
func _build_icon(tier: ObjectiveCard.Tier, center: Vector2, size: float) -> void:
	match tier:
		ObjectiveCard.Tier.EASY:
			_add_sun(center, size * 0.3, size * 0.5)
		ObjectiveCard.Tier.MEDIUM:
			_add_sun(center + Vector2(0.17, 0.15) * size, size * 0.21, size * 0.33)
			_add_cloud(center + Vector2(-0.06, -0.12) * size, size * 0.8, CLOUD_TOP, CLOUD_BOTTOM, FRONT_DEPTH)
		ObjectiveCard.Tier.HARD:
			_add_cloud(center + Vector2(0.0, 0.14) * size, size * 0.95, STORM_TOP, STORM_BOTTOM, FLAT_DEPTH)
			var bolt := PackedVector2Array()
			for point: Vector2 in [Vector2(-0.02, 0.1), Vector2(0.13, 0.1), Vector2(0.02, -0.08),
					Vector2(-0.02, 0.1), Vector2(0.02, -0.08), Vector2(-0.13, -0.08),
					Vector2(-0.05, -0.03), Vector2(0.13, -0.03), Vector2(-0.09, -0.42)]:
				bolt.append(center + point * size)
			_add_flat(_content, "Bolt", bolt, BOLT, FRONT_DEPTH)


func _build_count(card: ObjectiveCard, top: float) -> void:
	var number := str(card.count)
	_add_text(_recipe, "Count", number, 0.3, _at(0.0, top + 0.15), TEXT_COLOR, HORIZONTAL_ALIGNMENT_CENTER, _m(0.85))
	_add_text(_recipe, "Items", "ITEMS", 0.12, _at(0.0, top + 0.35), PALE)


func _build_one_model(card: ObjectiveCard, top: float) -> void:
	if not card.models.is_empty():
		_add_picture(card.models[0], _at(0.0, top + 0.21), _m(0.42))
	_add_text(_recipe, "Count", "×%d" % card.count, 0.15, _at(0.0, top + 0.49), TEXT_COLOR)


func _build_named(card: ObjectiveCard, top: float) -> void:
	for i in card.models.size():
		var x := (i - (card.models.size() - 1) * 0.5) * 0.31
		_add_picture(card.models[i], _at(x, top + 0.14), _m(0.28))
		var wanted := card.counts[i] if i < card.counts.size() else 0
		_add_text(_recipe, "Count%d" % i, "×%d" % wanted, 0.14, _at(x, top + 0.37), TEXT_COLOR)


func _build_big_and_small(card: ObjectiveCard, top: float) -> void:
	var block_center := _at(-0.24, top + 0.15)
	var block := _m(0.28)
	_add_flat(_recipe, "Block", _rect(block_center, Vector2(block, block)), TEXT_COLOR, FLAT_DEPTH)
	var number := str(card.count)
	var on_block := _add_text(_recipe, "BigCount", number, 0.2, block_center, INK, HORIZONTAL_ALIGNMENT_CENTER, block * 0.85)
	(on_block.get_child(0) as Label3D).visible = false
	_add_text(_recipe, "Plus", "+", 0.18, _at(-0.03, top + 0.15), TEXT_COLOR)
	var dot := _m(0.045)
	var gap := _m(0.025)
	var per_row := 5
	var shown := mini(card.singles, per_row * 2)
	var rows := ceili(shown / float(per_row))
	var dots := PackedVector2Array()
	var middle := _at(0.25, top + 0.15)
	for i in shown:
		var column := i % per_row
		@warning_ignore("integer_division")
		var row := i / per_row
		var offset := Vector2((column - (per_row - 1) * 0.5) * (dot + gap), ((rows - 1) * 0.5 - row) * (dot + gap))
		dots.append_array(_rect(middle + offset, Vector2(dot, dot)))
	_add_flat(_recipe, "Singles", dots, TEXT_COLOR, FLAT_DEPTH)
	_add_text(_recipe, "Big", "BIG", 0.12, _at(-0.24, top + 0.38), PALE)
	_add_text(_recipe, "Count", "×%d" % card.singles, 0.14, _at(0.25, top + 0.38), TEXT_COLOR)


func _build_group(card: ObjectiveCard, models: PackedStringArray, top: float) -> void:
	var shown := mini(models.size(), 3)
	for i in shown:
		var model := models[floori(i * models.size() / float(shown))]
		_add_picture(model, _at((i - (shown - 1) * 0.5) * 0.31, top + 0.15), _m(0.28))
	_add_text(_recipe, "Count", "×%d" % card.count, 0.15, _at(0.0, top + 0.38), TEXT_COLOR)


## The ring diagram (an object flying through a ring) and the shape the hits build.
func _build_rings(card: ObjectiveCard, top: float) -> void:
	var y := top + 0.15
	var streaks := PackedVector2Array()
	for i in 3:
		var at := y + (i - 1) * 0.035
		streaks.append_array(_bar(_at(-0.46 + absf(i - 1) * 0.02, at), _at(-0.375, at), _m(0.01)))
	_add_flat(_recipe, "Streaks", streaks, PALE, FLAT_DEPTH)
	var object := _rect(Vector2.ZERO, Vector2(_m(0.065), _m(0.065)))
	for i in object.size():
		object[i] = _at(-0.31, y) + object[i].rotated(0.35)
	_add_flat(_recipe, "Object", object, TEXT_COLOR, FLAT_DEPTH)
	_add_flat(_recipe, "Ring", _ring(_at(-0.13, y), _m(0.085), _m(0.11), 0.42, 28), RING, FLAT_DEPTH)
	if card.shape:
		_add_shape(card.shape, _at(0.26, y), _m(0.26), card.shape.target_color)
	_add_text(_recipe, "Count", "×%d" % card.count, 0.15, _at(0.0, top + 0.38), TEXT_COLOR)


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
		bars.append_array(_bar(center + (points[i * 2] - middle) * fit, center + (points[i * 2 + 1] - middle) * fit, box * 0.1))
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


## A label with a drop shadow (a dark copy just behind it), [param em] card widths high at [param at],
## made smaller if [param fit_text] (its text when not given) would be wider than [param width] metres.
func _add_text(parent: Node3D, label_name: String, text: String, em: float, at: Vector2, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, width: float = 0.0, fit_text: String = "") -> Label3D:
	var font_size := fit_font_size(fit_text if not fit_text.is_empty() else text, _m(em), width)
	var label := _make_label(label_name, text, font_size, color, align)
	label.position = Vector3(at.x, at.y, TEXT_DEPTH)
	var shadow := _make_label("Shadow", text, font_size, SHADOW_COLOR, align)
	var offset := font_size * PIXEL * 0.05
	shadow.position = Vector3(offset, -offset, -0.0004)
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


## A sun: a disc of [param radius], yellow at the top to orange at the bottom, with eight short rays
## out to [param reach].
func _add_sun(center: Vector2, radius: float, reach: float) -> void:
	var triangles := _disc(Vector2.ZERO, radius, 32)
	for i in 8:
		var direction := Vector2.from_angle(TAU * i / 8.0)
		var side := direction.orthogonal() * radius * 0.2
		var base := direction * radius * 1.18
		triangles.append_array([base + side, direction * reach, base - side])
	var colors := PackedColorArray()
	for i in triangles.size():
		colors.append(SUN_BOTTOM.lerp(SUN_TOP, clampf((triangles[i].y / reach + 1.0) * 0.5, 0.0, 1.0)))
		triangles[i] += center
	_add_flat(_content, "Sun", triangles, Color.WHITE, FLAT_DEPTH, colors)


## A cloud [param width] wide (three puffs on a flat bottom), [param top] at its top to [param bottom]
## at its bottom.
func _add_cloud(center: Vector2, width: float, top: Color, bottom: Color, depth: float) -> void:
	var triangles := PackedVector2Array()
	triangles.append_array(_disc(Vector2(-0.24, -0.04) * width, 0.2 * width, 24))
	triangles.append_array(_disc(Vector2(0.03, 0.08) * width, 0.27 * width, 24))
	triangles.append_array(_disc(Vector2(0.27, -0.04) * width, 0.19 * width, 24))
	triangles.append_array(_rect(Vector2(0.01, -0.12) * width, Vector2(0.54, 0.16) * width))
	var colors := PackedColorArray()
	for i in triangles.size():
		colors.append(bottom.lerp(top, clampf((triangles[i].y / width + 0.2) / 0.55, 0.0, 1.0)))
		triangles[i] += center
	_add_flat(_content, "Cloud", triangles, Color.WHITE, depth, colors)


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
