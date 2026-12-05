class_name SculptureShape
extends Resource

## A simple shape a sculpture can arrange itself into when the players hit its targets (plan
## claude/plans/2026-12-03-sculpture-shape-targets-plan.md): a bar, an L, a T, an X, or a 3D one (a
## jack, a pyramid, a diamond). The shapes live in data/sculpture_shapes/. Only the strokes'
## directions, proportions and joints matter: [ShapeLayout] sizes the shape to the objects the
## sculpture holds.

## The shape's name, shown in the sculpture debug labels.
@export var shape_name: String = ""
## The shape's line segments (x right, y up, z out of the sculpture's plane: a flat shape keeps z at 0),
## as pairs of points: stroke i runs from point 2i to point 2i + 1, and its objects are laid from its
## start. A stroke that starts on an earlier stroke (at its start, end or anywhere along it) shares
## that joint and begins just past the objects there; see [ShapeLayout].
@export var strokes: PackedVector3Array = PackedVector3Array()
## An outline (the pyramid, the diamond): its strokes are edges meeting at corners, so each stroke's
## objects are centred on its middle, and the edges are [member corner_room] times as long as their
## objects so the corners don't pile up. Joints are ignored.
@export var outline: bool = false
## How much longer than its objects each edge of an outline is.
@export var corner_room: float = 1.25
## Times the [SculptureShaper]'s stroke boldness: under 1 keeps a shape thinner (a single bar would
## otherwise be barely longer than wide), 0 makes its strokes thin lines of objects.
@export_range(0.0, 2.0, 0.05) var boldness_scale: float = 1.0
## The colour of this shape's targets. Every shape is yellow for now; the hook for letting the players
## pick a shape by its target colour later.
@export var target_color: Color = Color(1.0, 0.85, 0.1)


func get_stroke_count() -> int:
	@warning_ignore("integer_division")
	return strokes.size() / 2


func get_stroke_start(index: int) -> Vector3:
	return strokes[index * 2]


func get_stroke_end(index: int) -> Vector3:
	return strokes[index * 2 + 1]


func get_stroke_direction(index: int) -> Vector3:
	return (get_stroke_end(index) - get_stroke_start(index)).normalized()


## Where oversized objects gather (see [ShapeLayout]): the point the most strokes meet at (the T's
## crossing, the L's corner), or, in an outline or a shape whose strokes don't meet, the middle of all
## the strokes.
func get_core_point() -> Vector3:
	var middle := Vector3.ZERO
	for index in get_stroke_count():
		middle += (get_stroke_start(index) + get_stroke_end(index)) * 0.5
	middle /= maxi(get_stroke_count(), 1)
	if outline:
		return middle
	var best := middle
	var most := 1
	for point in strokes:
		var meeting := 0
		for index in get_stroke_count():
			if Geometry3D.get_closest_point_to_segment(point, get_stroke_start(index), get_stroke_end(index)).distance_to(point) <= 0.001:
				meeting += 1
		if meeting > most:
			most = meeting
			best = point
	return best


## True when every point lies in the sculpture's plane (z = 0).
func is_flat() -> bool:
	for point in strokes:
		if not is_zero_approx(point.z):
			return false
	return true


func get_stroke_length(index: int) -> float:
	return get_stroke_start(index).distance_to(get_stroke_end(index))


## The sum of every stroke's length, in the shape's own units.
func get_total_length() -> float:
	var total := 0.0
	for index in get_stroke_count():
		total += get_stroke_length(index)
	return total
