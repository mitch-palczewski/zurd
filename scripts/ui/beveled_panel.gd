class_name BeveledPanel
extends PanelContainer
## A darker, see-through backing with cut (beveled) corners: a light edge along the top and left and a
## dark one along the bottom and right, so it reads as raised. It frames text over a bright view: the
## progress overlay's tab bar and the pause menu's Controls page (2026-12-15). Its children sit
## [member padding] inside it.

## The fill: dark and partly see-through, so the blurred view still shows through.
@export var fill_color: Color = Color(0.03, 0.03, 0.06, 0.6)
## The lit edge (top and left) and the shaded edge (bottom and right).
@export var light_color: Color = Color(1.0, 1.0, 1.0, 0.3)
@export var shade_color: Color = Color(0.0, 0.0, 0.0, 0.7)
## How far each corner is cut, and the edges' width, in pixels on a 1080-pixel-high screen.
@export var bevel: float = 14.0
@export var edge_width: float = 2.0
## The space between the edge and the children, in pixels on a 1080-pixel-high screen.
@export var padding: Vector2 = Vector2(24.0, 12.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_update_padding()
	get_viewport().size_changed.connect(_update_padding)


## The screen's scale against a 1080-pixel-high screen.
func get_screen_scale() -> float:
	return get_viewport().get_visible_rect().size.y / 1080.0 if is_inside_tree() else 1.0


func _update_padding() -> void:
	var box := StyleBoxEmpty.new()
	var pad := padding * get_screen_scale()
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y
	box.content_margin_bottom = pad.y
	add_theme_stylebox_override(&"panel", box)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var scale := get_screen_scale()
	var cut := minf(bevel * scale, minf(size.x, size.y) * 0.5)
	var w := maxf(edge_width * scale, 1.0)
	var x1 := size.x
	var y1 := size.y
	# Clockwise from the top edge's left end.
	var points := PackedVector2Array([
		Vector2(cut, 0.0), Vector2(x1 - cut, 0.0), Vector2(x1, cut), Vector2(x1, y1 - cut),
		Vector2(x1 - cut, y1), Vector2(cut, y1), Vector2(0.0, y1 - cut), Vector2(0.0, cut),
	])
	draw_colored_polygon(points, fill_color)
	# Lit: bottom-left cut, left, top-left cut, top, top-right cut. Shaded: the rest.
	var inset := w * 0.5
	var lit := PackedVector2Array([
		Vector2(inset, y1 - cut), Vector2(inset, cut), Vector2(cut, inset),
		Vector2(x1 - cut, inset), Vector2(x1 - inset, cut),
	])
	var shaded := PackedVector2Array([
		Vector2(x1 - inset, cut), Vector2(x1 - inset, y1 - cut), Vector2(x1 - cut, y1 - inset),
		Vector2(cut, y1 - inset), Vector2(inset, y1 - cut),
	])
	draw_polyline(lit, light_color, w, true)
	draw_polyline(shaded, shade_color, w, true)
