class_name ShapeLayout
extends RefCounted

## Where each object of a sculpture goes in a [SculptureShape] (plan
## claude/plans/2026-12-03-sculpture-shape-targets-plan.md). The shape is laid around a given point of
## the sculpture, centred on it (a flat shape in the X/Y plane through it), and each object gets a
## place there: where its middle goes and how it's turned, in the sculpture's own space.
## - The objects are shared out over the strokes by the strokes' lengths ([method share]), and
##   matched to spots nearest-first from where they are now, so they may trade places from one
##   layout to the next.
## - [b]Big objects[/b] (longer than [constant BIG_SHARE] times the median, such as a big combined
##   one; plan 2026-12-05-shape-arms-by-parts) go on different strokes first, biggest first, each on
##   the nearest stroke without one. Each counts for its length on its stroke, so its stroke takes
##   fewer others until the rest are as long ([method share_by_length]). In a shape that isn't an
##   outline a big object sits at its stroke's tip, centred across the bar, past the ends of every
##   lane, so no lane runs through it; in an outline it lies in the middle of its edge's line, and the
##   outline grows if it must, so the big object stays clear of the corners.
## - Each stroke is a bar of [b]lanes[/b]: side by side across the stroke (in the shape's plane) and
##   in layers front to back (along Z; for a 3D stroke, two directions square to it), as many as
##   [method get_grid] gives for the boldness asked for (times the shape's
##   [member SculptureShape.boldness_scale]), the same for every stroke. Neighbouring lanes are staggered like bricks. With no boldness
##   each stroke is a single lane, a thin line of objects.
## - Along a lane the objects are laid end to end by their longest edges, so neighbours touch or
##   nearly touch (or overlap, with a spacing under 1). It's an estimate from each object's box, not a
##   contact check.
## - Each one turns as little as it can to lay its longest edge along its stroke, leaning off it by its
##   own [member Item.tilt], and sits off its spot by its own [member Item.offset].
## - Oversized objects (longer than a given share of the median) can form the [b]core[/b] instead: they
##   sit at the point most strokes meet ([method SculptureShape.get_core_point]), stacked front to
##   back, biggest first, and the strokes are laid out from the rest. Off in the game for now
##   ([member SculptureShaper.core_size] 0): the arms were laid as if it weren't there, so a big core
##   swallowed them.
## - Joints: a stroke that starts at an earlier stroke's end begins where that stroke's objects
##   actually ended; one that starts anywhere else on an earlier stroke begins at that point. Either
##   way it leaves half a bar's width clear first, so it doesn't run into the objects there. A stroke
##   whose start no other stroke touches is centred on its own middle. In an outline
##   ([member SculptureShape.outline]) every stroke is centred on its middle and joints are ignored.
## A plain class, so the layout is unit-tested without a world.

## How close (in the shape's own units) a stroke's start must be to another stroke to share a joint.
const JOINT_DISTANCE := 0.001
## How far neighbouring lanes are staggered along their stroke, times the objects' average length.
const STAGGER := 0.5
## An object longer than this times the median longest edge is a big object (see the class
## description).
const BIG_SHARE := 1.5
## In an outline, the room kept clear at each end of an edge holding a big object, times that object's
## thickness (see [method _fit_big_in_edges]).
const BIG_CORNER_ROOM := 1.0


## One object to lay out, in the sculpture's own space.
class Item:
	## Where its middle is.
	var middle: Vector3
	## How it's turned (orthonormal).
	var basis: Basis
	## The size of its box along its own axes (the columns of [member basis]), in metres.
	var size: Vector3
	## How far its longest edge leans off its stroke: x is the angle (radians), y which way it leans
	## (radians around the stroke; 0 leans it out of the shape's plane).
	var tilt: Vector2
	## How far its place sits off its spot, times its longest edge, in the sculpture's space.
	var offset: Vector3

	func _init(p_middle := Vector3.ZERO, p_basis := Basis.IDENTITY, p_size := Vector3.ONE, p_tilt := Vector2.ZERO, p_offset := Vector3.ZERO) -> void:
		middle = p_middle
		basis = p_basis
		size = p_size
		tilt = p_tilt
		offset = p_offset

	## Its longest edge.
	func get_length() -> float:
		return maxf(size.x, maxf(size.y, size.z))

	## Its middle edge: roughly how thick it lies across a stroke.
	func get_thickness() -> float:
		return size.x + size.y + size.z - get_length() - minf(size.x, minf(size.y, size.z))

	## The direction its longest edge points (either way along it).
	func get_long_axis() -> Vector3:
		return basis[size.max_axis_index()].normalized()

	## Its place's offset off its spot, in metres.
	func get_offset() -> Vector3:
		return offset * get_length()


## Each item's place, in the order the items were given: where its middle goes and how it's turned.
var places: Array[Transform3D] = []
## The stroke each item lies on; -1 for an object in the core.
var strokes := PackedInt32Array()
## The lane of its stroke each item lies in (see [member lane_cells]); -1 for an object in the core or
## at a stroke's tip.
var lanes := PackedInt32Array()
## Each item's position along its lane: 0 is the one nearest the stroke's start. For an object at a
## stroke's tip, its position out from the lanes' ends.
var order := PackedInt32Array()
## Lanes across (x) and layers deep (y) in every stroke.
var grid := Vector2i.ONE
## Where each lane sits in the bar: x across the stroke, y front to back, from 0 to [member grid] - 1.
## The middle lanes come first, so they fill first.
var lane_cells: Array[Vector2i] = []
## Where the core sits, in the sculpture's space: the shape's core point, scaled and moved with the
## strokes.
var core := Vector3.ZERO


## Lays [param items] out in [param shape], centred on [param origin] in the X/Y plane through it.
## [param spacing] stretches the objects' room along and across the lanes: 1 lays them touching,
## less overlaps them. [param boldness] and [param layer_share] set the lanes ([method get_grid]); a 3D
## shape's strokes keep square bars (layers as many as lanes), since its arms point every way.
## An object longer than [param core_size] times the median longest edge goes to the core (0: none).
static func lay_out(shape: SculptureShape, items: Array[Item], origin: Vector3, spacing: float = 1.0, boldness: float = 0.0, layer_share: float = 0.0, core_size: float = 0.0) -> ShapeLayout:
	var core_items := get_core_items(items, core_size)
	if core_items.is_empty():
		return _lay_out_strokes(shape, items, origin, spacing, boldness, layer_share)
	var arm_items: Array[Item] = []
	var arm_indices: Array[int] = []
	for index in items.size():
		if not core_items.has(index):
			arm_items.append(items[index])
			arm_indices.append(index)
	var arms := _lay_out_strokes(shape, arm_items, origin, spacing, boldness, layer_share)
	var layout := ShapeLayout.new()
	layout.grid = arms.grid
	layout.lane_cells = arms.lane_cells
	layout.core = arms.core
	layout.places.resize(items.size())
	layout.strokes.resize(items.size())
	layout.strokes.fill(-1)
	layout.lanes.resize(items.size())
	layout.lanes.fill(-1)
	layout.order.resize(items.size())
	layout.order.fill(-1)
	for arm in arm_indices.size():
		var index := arm_indices[arm]
		layout.places[index] = arms.places[arm]
		layout.strokes[index] = arms.strokes[arm]
		layout.lanes[index] = arms.lanes[arm]
		layout.order[index] = arms.order[arm]
	# The core: biggest first in the middle, the rest stacked out front and back in turn.
	core_items.sort_custom(func(a: int, b: int) -> bool: return items[a].get_length() > items[b].get_length())
	var depth := get_side_axes(shape.get_stroke_direction(0))[1]
	var front := 0.0
	var back := 0.0
	for rank in core_items.size():
		var item := items[core_items[rank]]
		var half := item.get_thickness() * spacing * 0.5
		var at := 0.0
		if rank == 0:
			front = half
			back = -half
		elif rank % 2 == 1:
			at = front + half
			front += half * 2.0
		else:
			at = back - half
			back -= half * 2.0
		layout.places[core_items[rank]] = Transform3D(_turn(item, shape.get_stroke_direction(0)), layout.core + depth * at + item.get_offset())
	return layout


## The items longer than [param core_size] times the median longest edge (their indices); none when
## [param core_size] is 0.
static func get_core_items(items: Array[Item], core_size: float) -> Array[int]:
	var core_items: Array[int] = []
	if core_size <= 0.0 or items.size() < 2:
		return core_items
	var median := _get_median_length(items)
	for index in items.size():
		if items[index].get_length() > median * core_size:
			core_items.append(index)
	return core_items


## The big items: longer than [constant BIG_SHARE] times the median longest edge (their indices),
## biggest first.
static func get_big_items(items: Array[Item]) -> Array[int]:
	var big: Array[int] = []
	if items.size() < 2:
		return big
	var median := _get_median_length(items)
	for index in items.size():
		if items[index].get_length() > median * BIG_SHARE:
			big.append(index)
	big.sort_custom(func(a: int, b: int) -> bool:
		return items[a].get_length() > items[b].get_length() or (items[a].get_length() == items[b].get_length() and a < b))
	return big


static func _get_median_length(items: Array[Item]) -> float:
	var lengths: Array[float] = []
	for item in items:
		lengths.append(item.get_length())
	lengths.sort()
	var half := int(lengths.size() / 2.0)
	return lengths[half] if lengths.size() % 2 == 1 else (lengths[half - 1] + lengths[half]) * 0.5


## [method lay_out] without a core: every item on the strokes.
static func _lay_out_strokes(shape: SculptureShape, items: Array[Item], origin: Vector3, spacing: float, boldness: float, layer_share: float) -> ShapeLayout:
	var layout := ShapeLayout.new()
	var count := items.size()
	if count == 0 or shape == null or shape.get_stroke_count() == 0:
		return layout
	var stroke_count := shape.get_stroke_count()
	var lengths := PackedFloat32Array()
	for item in items:
		lengths.append(item.get_length() * spacing)

	# Big items get their strokes first. Outside an outline they sit at the tips, not in the lanes.
	var big := get_big_items(items)
	var big_strokes := {}
	if not big.is_empty():
		big_strokes = _assign_big_strokes(shape, items, big, origin)
	var at_tips := not shape.outline
	var lane_items: Array[int] = []
	for index in count:
		if not (at_tips and big_strokes.has(index)):
			lane_items.append(index)

	# How many lane objects each stroke takes: by stroke length, a big object counting for its length.
	var counts: PackedInt32Array
	if big.is_empty():
		counts = share(shape, count)
	else:
		var loads := PackedFloat32Array()
		loads.resize(stroke_count)
		loads.fill(0.0)
		var rest_length := 0.0
		for index in count:
			if big_strokes.has(index):
				loads[big_strokes[index]] += lengths[index]
			else:
				rest_length += lengths[index]
		var rest := count - big.size()
		counts = share_by_length(shape, loads, rest, rest_length / maxi(rest, 1))
		if not at_tips:
			for index: int in big_strokes:
				counts[big_strokes[index]] += 1

	var bar := _get_bar(shape, items, lane_items, counts, spacing, boldness, layer_share)
	if not at_tips and not big_strokes.is_empty():
		_fit_big_in_edges(shape, items, big_strokes, counts, lengths, bar)
	layout.grid = bar.grid
	layout.lane_cells = _get_lane_cells(layout.grid)
	var lane_count := layout.lane_cells.size()
	var average_length := bar.average_length

	# The objects at each stroke's tip, biggest first, and which end: true for the stroke's start end
	# (only a stroke centred on its middle uses it, for a big object nearer its start).
	var tips: Array = []
	for stroke in stroke_count:
		tips.append([[], false])
	if at_tips:
		for index in big:
			var stroke: int = big_strokes[index]
			var tip: Array = tips[stroke]
			if (tip[0] as Array).is_empty():
				var toward := items[index].middle - items[index].get_offset() - origin
				var ends := _get_big_spots(shape, stroke)
				tip[1] = ends.size() > 1 and _facing(toward, ends[1]) > _facing(toward, ends[0])
			(tip[0] as Array).append(index)

	# Spots for objects of the average length, to match the objects to: each stroke's share dealt
	# out over its lanes, the middle lanes first.
	var spot_lengths: Array = []
	for stroke in counts.size():
		var stroke_lanes: Array = []
		for lane in lane_count:
			var even: Array = []
			@warning_ignore("integer_division")
			even.resize(counts[stroke] / lane_count + (1 if lane < counts[stroke] % lane_count else 0))
			even.fill(average_length)
			stroke_lanes.append(even)
		spot_lengths.append(stroke_lanes)
	var spots := _centre(_place_along(shape, spot_lengths, layout.lane_cells, layout.grid, bar))
	var fixed := {}
	if not at_tips:
		fixed = big_strokes
	_match(layout, items, lane_items, spots, origin, fixed)
	if not fixed.is_empty():
		_move_to_lane_middles(layout, fixed.keys())

	# The real layout: each lane's objects in their matched order, laid by their own lengths, and the
	# big objects past the lanes' ends.
	var real_lengths: Array = []
	for stroke in spot_lengths.size():
		var stroke_lanes: Array = []
		for lane in lane_count:
			var list: Array = []
			list.resize((spot_lengths[stroke][lane] as Array).size())
			stroke_lanes.append(list)
		real_lengths.append(stroke_lanes)
	for index in lane_items:
		real_lengths[layout.strokes[index]][layout.lanes[index]][layout.order[index]] = lengths[index]
	var tip_lengths: Array = []
	for stroke in stroke_count:
		var at_tip: Array = []
		for index: int in tips[stroke][0]:
			at_tip.append(lengths[index])
		tip_lengths.append([at_tip, tips[stroke][1]])
	var tip_points: Array = []
	var placed := _place_along(shape, real_lengths, layout.lane_cells, layout.grid, bar, tip_lengths, tip_points)
	var middle := _get_middle(placed + [[_flatten(tip_points)]])
	layout.core = origin + shape.get_core_point() * bar.unit_scale - middle
	var centres := _centre(placed, middle)
	layout.places.resize(count)
	for index in lane_items:
		var stroke := layout.strokes[index]
		var points: PackedVector3Array = centres[stroke][layout.lanes[index]]
		var place := origin + points[layout.order[index]] + items[index].get_offset()
		layout.places[index] = Transform3D(_turn(items[index], shape.get_stroke_direction(stroke)), place)
	for stroke in stroke_count:
		var at_tip: Array = tips[stroke][0]
		for rank in at_tip.size():
			var index: int = at_tip[rank]
			layout.strokes[index] = stroke
			layout.order[index] = rank
			var place: Vector3 = origin + (tip_points[stroke] as PackedVector3Array)[rank] - middle + items[index].get_offset()
			layout.places[index] = Transform3D(_turn(items[index], shape.get_stroke_direction(stroke)), place)
	return layout


## Scales an outline up, if it has to be, so each edge holding a big object fits its objects with
## [constant BIG_CORNER_ROOM] times the big object's thickness clear at both corners, where the edges
## meeting there would otherwise run into it. [param counts] are the objects on each edge, big ones
## included.
static func _fit_big_in_edges(shape: SculptureShape, items: Array[Item], big_strokes: Dictionary, counts: PackedInt32Array, lengths: PackedFloat32Array, bar: Bar) -> void:
	var lane_count := bar.grid.x * bar.grid.y
	for stroke in shape.get_stroke_count():
		var big_length := 0.0
		var big_count := 0
		var thickest := 0.0
		for index: int in big_strokes:
			if big_strokes[index] == stroke:
				big_length += lengths[index]
				big_count += 1
				thickest = maxf(thickest, items[index].get_thickness())
		if big_count == 0:
			continue
		var rest := counts[stroke] - big_count
		var needed := big_length + ceili(float(rest) / lane_count) * bar.average_length + thickest * BIG_CORNER_ROOM * 2.0
		bar.unit_scale = maxf(bar.unit_scale, needed / maxf(shape.get_stroke_length(stroke), 0.0001))


## Moves each of [param big] (items laid in lanes, in an outline) to the middle of its lane's order, the
## others keeping theirs around it, so a big object lies mid-edge, clear of the corners where edges
## meet.
static func _move_to_lane_middles(layout: ShapeLayout, big: Array) -> void:
	var lanes_done := {}
	for index: int in big:
		var key := Vector2i(layout.strokes[index], layout.lanes[index])
		if lanes_done.has(key):
			continue
		lanes_done[key] = true
		var in_lane: Array[int] = []
		for other in layout.strokes.size():
			if layout.strokes[other] == key.x and layout.lanes[other] == key.y:
				in_lane.append(other)
		in_lane.sort_custom(func(a: int, b: int) -> bool: return layout.order[a] < layout.order[b])
		var rest := in_lane.filter(func(item: int) -> bool: return not big.has(item))
		var bigs := in_lane.filter(func(item: int) -> bool: return big.has(item))
		@warning_ignore("integer_division")
		var at := rest.size() / 2
		for offset in bigs.size():
			rest.insert(at + offset, bigs[offset])
		for position in rest.size():
			layout.order[rest[position]] = position


## The bar for laying [param lane_items] (indices into [param items]) out over the strokes, [param counts]
## of them on each: lanes, thickness, stagger and scale, from those items alone.
static func _get_bar(shape: SculptureShape, items: Array[Item], lane_items: Array, counts: PackedInt32Array, spacing: float, boldness: float, layer_share: float) -> Bar:
	var total_length := 0.0
	var total_thickness := 0.0
	for index: int in lane_items:
		total_length += items[index].get_length() * spacing
		total_thickness += items[index].get_thickness() * spacing
	var lane_count_items := maxi(lane_items.size(), 1)
	var bar := Bar.new()
	bar.average_length = total_length / lane_count_items
	bar.thickness = total_thickness / lane_count_items
	var layers := layer_share if shape.is_flat() else 1.0
	bar.grid = get_grid(int(Array(counts).max()), bar.average_length, bar.thickness, boldness * shape.boldness_scale, layers)
	var lane_count := bar.grid.x * bar.grid.y
	bar.gap = bar.grid.x * bar.thickness * 0.5
	bar.stagger = bar.average_length * STAGGER if lane_count > 1 else 0.0
	bar.unit_scale = total_length / lane_count / maxf(shape.get_total_length(), 0.0001)
	if shape.outline:
		bar.unit_scale *= shape.corner_room
	return bar


## Gives each of [param big] (biggest first) a stroke: the one it lies most toward, out from
## [param origin], among those holding no big item yet, or once every stroke holds one, among those
## holding the least big-item length. Item index -> stroke. Directions, not distances, so a layout at
## another scale (an outline grown to fit a big object) chooses the same.
static func _assign_big_strokes(shape: SculptureShape, items: Array[Item], big: Array[int], origin: Vector3) -> Dictionary:
	var stroke_count := shape.get_stroke_count()
	var loads := PackedFloat32Array()
	loads.resize(stroke_count)
	loads.fill(0.0)
	var held := PackedInt32Array()
	held.resize(stroke_count)
	held.fill(0)
	var assigned := {}
	for index in big:
		var fewest: int = Array(held).min()
		var least := INF
		for stroke in stroke_count:
			if held[stroke] == fewest:
				least = minf(least, loads[stroke])
		var best := -1
		var best_facing := -INF
		var toward := items[index].middle - items[index].get_offset() - origin
		for stroke in stroke_count:
			if held[stroke] != fewest or loads[stroke] > least + 0.0001:
				continue
			for spot in _get_big_spots(shape, stroke):
				var facing := _facing(toward, spot)
				if facing > best_facing + 0.0001:
					best_facing = facing
					best = stroke
		assigned[index] = best
		held[best] += 1
		loads[best] += items[index].get_length()
	return assigned


## Where on [param stroke] a big object goes, in the shape's units around the middle of its strokes'
## midpoints: an outline's edge middle; otherwise the stroke's far end, and for a stroke centred on its
## middle its start too (index 1).
static func _get_big_spots(shape: SculptureShape, stroke: int) -> Array[Vector3]:
	var middle := Vector3.ZERO
	for other in shape.get_stroke_count():
		middle += (shape.get_stroke_start(other) + shape.get_stroke_end(other)) * 0.5
	middle /= maxi(shape.get_stroke_count(), 1)
	var start := shape.get_stroke_start(stroke) - middle
	var end := shape.get_stroke_end(stroke) - middle
	if shape.outline:
		return [(start + end) * 0.5]
	if _is_centred(shape, stroke):
		return [end, start]
	return [end]


## How much [param toward] points the way of [param spot]: the cosine between them, or 0 when either
## is nowhere.
static func _facing(toward: Vector3, spot: Vector3) -> float:
	if toward.is_zero_approx() or spot.is_zero_approx():
		return 0.0
	return toward.normalized().dot(spot.normalized())


## True when [param stroke] is laid centred on its own middle: in an outline, or when its start touches
## no other stroke (see the class description).
static func _is_centred(shape: SculptureShape, stroke: int) -> bool:
	if shape.outline:
		return true
	var start := shape.get_stroke_start(stroke)
	if _find_joined_end(shape, stroke) >= 0 or _lies_on_strokes(shape, start, 0, stroke):
		return false
	return not _lies_on_strokes(shape, start, stroke + 1, shape.get_stroke_count())


## How many of [param count] objects of [param length] each stroke of [param shape] takes, when
## [param loads] (metres per stroke) are already on the strokes (big objects): each stroke ends up
## holding its length's share of everything, but never less than its load, then rounded to whole
## objects by the largest remainder, earlier strokes first. With no loads, [method share].
static func share_by_length(shape: SculptureShape, loads: PackedFloat32Array, count: int, length: float) -> PackedInt32Array:
	var stroke_count := shape.get_stroke_count()
	var counts := PackedInt32Array()
	counts.resize(stroke_count)
	counts.fill(0)
	if count <= 0 or stroke_count == 0:
		return counts
	if Array(loads).max() <= 0.0:
		return share(shape, count)
	var total := length * count
	for load in loads:
		total += load
	# The level (metres held per metre of stroke) at which the strokes hold everything.
	var low := 0.0
	var high := total / 0.0001
	for stroke in stroke_count:
		high = minf(high, total / maxf(shape.get_stroke_length(stroke), 0.0001))
	for step in 60:
		var level := (low + high) * 0.5
		var held := 0.0
		for stroke in stroke_count:
			held += maxf(loads[stroke], level * shape.get_stroke_length(stroke))
		if held > total:
			high = level
		else:
			low = level
	var given := 0
	var remainders: Array[Vector2] = []
	for stroke in stroke_count:
		var quota := maxf(loads[stroke], low * shape.get_stroke_length(stroke)) - loads[stroke]
		quota /= maxf(length, 0.0001)
		var whole := floori(quota + 0.0001)
		counts[stroke] = whole
		given += whole
		remainders.append(Vector2(whole - quota, stroke))
	remainders.sort()
	var index := 0
	while given < count:
		counts[int(remainders[index % stroke_count].y)] += 1
		given += 1
		index += 1
	# Rounding can overshoot by a hair; take the extra off the strokes with the most.
	while given > count:
		var most := 0
		for stroke in stroke_count:
			if counts[stroke] > counts[most]:
				most = stroke
		counts[most] -= 1
		given -= 1
	return counts


## How many objects of [param count] each stroke of [param shape] gets: by the strokes' lengths, and
## at least one each when there are enough objects (otherwise one each for the longest strokes).
static func share(shape: SculptureShape, count: int) -> PackedInt32Array:
	var stroke_count := shape.get_stroke_count()
	var counts := PackedInt32Array()
	counts.resize(stroke_count)
	counts.fill(0)
	if count <= 0 or stroke_count == 0:
		return counts
	if count < stroke_count:
		var longest: Array = range(stroke_count)
		longest.sort_custom(func(a: int, b: int) -> bool:
			var length_a := shape.get_stroke_length(a)
			var length_b := shape.get_stroke_length(b)
			return length_a > length_b or (length_a == length_b and a < b))
		for index in count:
			counts[longest[index]] = 1
		return counts
	# One each, then the rest by length; leftovers go to the largest remainders, earlier strokes first.
	var rest := count - stroke_count
	var total := maxf(shape.get_total_length(), 0.0001)
	var given := 0
	var remainders: Array[Vector2] = []
	for stroke in stroke_count:
		var quota := rest * shape.get_stroke_length(stroke) / total
		var whole := floori(quota)
		counts[stroke] = 1 + whole
		given += whole
		remainders.append(Vector2(whole - quota, stroke))
	remainders.sort()
	for index in rest - given:
		counts[int(remainders[index].y)] += 1
	return counts


## Lanes across (x) and layers deep (y) for a bar holding [param count] objects of [param length]
## and [param thickness]: the fewest lanes that make the bar at least [param boldness] as wide as it
## is long, with layers [param layer_share] of the lanes (at least one), never more lanes than
## objects. A boldness of 0 gives one lane.
static func get_grid(count: int, length: float, thickness: float, boldness: float, layer_share: float) -> Vector2i:
	var grid := Vector2i.ONE
	if boldness <= 0.0 or count <= 1:
		return grid
	var across := 1
	while true:
		var deep := maxi(1, roundi(across * layer_share))
		if across * deep > count:
			break
		grid = Vector2i(across, deep)
		var bar_length := ceilf(float(count) / (across * deep)) * length
		if across * thickness >= boldness * bar_length:
			break
		across += 1
	return grid


## How a bar's lanes are spaced, in metres.
class Bar:
	## Lanes across (x) and layers deep (y).
	var grid := Vector2i.ONE
	## The average length of the objects in the lanes.
	var average_length: float = 1.0
	var thickness: float = 1.0
	## Clear room left at a joint, before a stroke's objects start.
	var gap: float = 0.0
	## How far odd lanes are shifted along the stroke.
	var stagger: float = 0.0
	## Metres per unit of the shape's own frame.
	var unit_scale: float = 1.0


## Every lane's place in a bar of [param grid], the middle ones first.
static func _get_lane_cells(grid: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for across in grid.x:
		for deep in grid.y:
			cells.append(Vector2i(across, deep))
	var middle := Vector2(grid - Vector2i.ONE) * 0.5
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var to_a := Vector2(a).distance_squared_to(middle)
		var to_b := Vector2(b).distance_squared_to(middle)
		return to_a < to_b or (to_a == to_b and (a.x < b.x or (a.x == b.x and a.y < b.y))))
	return cells


## The middles of objects laid end to end in each lane of each stroke, in metres around the shape's
## middle (Z is front to back). [param lengths] holds each stroke's lanes' objects' lengths, in order
## from the stroke's start (see the class description for the joints).
## [param tips] holds, per stroke, [lengths of the objects at its tip, whether at its start end]: they
## are laid end to end out from the lanes' far ends (or, at the start end of a stroke centred on its
## middle, out from the lanes' near ends), centred across the bar. Their middles go in
## [param tip_points], one [PackedVector3Array] per stroke, in the same frame.
static func _place_along(shape: SculptureShape, lengths: Array, cells: Array[Vector2i], grid: Vector2i, bar: Bar, tips: Array = [], tip_points: Array = []) -> Array:
	var centres: Array = []
	var ends := PackedVector3Array()
	var middle := Vector2(grid - Vector2i.ONE) * 0.5
	for stroke in shape.get_stroke_count():
		var start := shape.get_stroke_start(stroke)
		var end := shape.get_stroke_end(stroke)
		var direction := shape.get_stroke_direction(stroke)
		var sides := get_side_axes(direction)
		var from := start * bar.unit_scale
		var base := 0.0
		var centred := _is_centred(shape, stroke)
		var joined := -1 if shape.outline else _find_joined_end(shape, stroke)
		if centred:
			pass
		elif joined >= 0:
			from = ends[joined]
			base = bar.gap
		elif _lies_on_strokes(shape, start, 0, stroke):
			base = bar.gap
		var stroke_lanes: Array = lengths[stroke]
		var lanes: Array = []
		var furthest := -INF
		var nearest := INF
		for lane in stroke_lanes.size():
			var lane_lengths: Array = stroke_lanes[lane]
			var total := 0.0
			for length: float in lane_lengths:
				total += length
			var cell := cells[lane]
			var shift := bar.stagger * ((cell.x + cell.y) % 2)
			var along := base + shift
			if centred:
				# A stroke on its own is centred on its middle.
				along = (start.distance_to(end) * bar.unit_scale - total) * 0.5 + shift - bar.stagger * 0.5
			var side := sides[0] * (cell.x - middle.x) * bar.thickness + sides[1] * (cell.y - middle.y) * bar.thickness
			var points := PackedVector3Array()
			if not lane_lengths.is_empty():
				nearest = minf(nearest, along)
			for length: float in lane_lengths:
				points.append(from + direction * (along + length * 0.5) + side)
				along += length
			if not lane_lengths.is_empty():
				furthest = maxf(furthest, along)
			lanes.append(points)
		centres.append(lanes)
		if furthest == -INF:
			furthest = start.distance_to(end) * bar.unit_scale * 0.5 if centred else base
			nearest = furthest
		var tip_middles := PackedVector3Array()
		if stroke < tips.size():
			var tip: Array = tips[stroke]
			var backward: bool = tip[1] and centred
			var reach := nearest if backward else furthest
			for length: float in tip[0]:
				var step := -length if backward else length
				tip_middles.append(from + direction * (reach + step * 0.5))
				reach += step
			if not backward:
				furthest = reach
		tip_points.append(tip_middles)
		ends.append(from + direction * furthest)
	return centres


## The two directions square to [param direction] that a stroke's lanes spread along: across it (in
## the sculpture's plane for a flat stroke) and front to back (Z for a flat stroke).
static func get_side_axes(direction: Vector3) -> Array[Vector3]:
	var across := Vector3.BACK.cross(direction)
	if across.length_squared() < 0.0001:
		across = Vector3.UP.cross(direction)
	across = across.normalized()
	return [across, direction.cross(across).normalized()]


## The earlier stroke that ends where [param stroke] starts, or -1.
static func _find_joined_end(shape: SculptureShape, stroke: int) -> int:
	for other in stroke:
		if shape.get_stroke_end(other).distance_to(shape.get_stroke_start(stroke)) <= JOINT_DISTANCE:
			return other
	return -1


## True when [param point] lies on one of the strokes from [param first] up to (not including)
## [param last].
static func _lies_on_strokes(shape: SculptureShape, point: Vector3, first: int, last: int) -> bool:
	for other in range(first, last):
		var closest := Geometry3D.get_closest_point_to_segment(point, shape.get_stroke_start(other), shape.get_stroke_end(other))
		if closest.distance_to(point) <= JOINT_DISTANCE:
			return true
	return false


## Every point of [param per_stroke] (one [PackedVector3Array] per stroke) in one array.
static func _flatten(per_stroke: Array) -> PackedVector3Array:
	var all := PackedVector3Array()
	for points: PackedVector3Array in per_stroke:
		all.append_array(points)
	return all


## The average of every point.
static func _get_middle(centres: Array) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for lanes: Array in centres:
		for points: PackedVector3Array in lanes:
			for point in points:
				sum += point
				count += 1
	return sum / count if count > 0 else Vector3.ZERO


## Moves every point by [param middle] (by default their average), so that lands on the shape's
## middle (0, 0, 0).
static func _centre(centres: Array, middle: Variant = null) -> Array:
	if middle == null:
		middle = _get_middle(centres)
	var moved: Array = []
	for lanes: Array in centres:
		var moved_lanes: Array = []
		for points: PackedVector3Array in lanes:
			var shifted := PackedVector3Array()
			for point in points:
				shifted.append(point - middle)
			moved_lanes.append(shifted)
		moved.append(moved_lanes)
	return moved


## Gives each of [param indices] (items to lay in the lanes) one of [param spots] (per stroke and lane,
## around [param origin]), nearest pairs first (from where the item would be without its offset), and
## notes its stroke, lane and position along it in [param layout]. Items in [param fixed] (item index
## -> stroke) are matched first, each to a spot on its own stroke.
static func _match(layout: ShapeLayout, items: Array[Item], indices: Array[int], spots: Array, origin: Vector3, fixed: Dictionary = {}) -> void:
	var spot_positions: Array[Vector3] = []
	var spot_slots: Array[Vector3i] = []
	for stroke in spots.size():
		var stroke_lanes: Array = spots[stroke]
		for lane in stroke_lanes.size():
			var points: PackedVector3Array = stroke_lanes[lane]
			for index in points.size():
				spot_positions.append(origin + points[index])
				spot_slots.append(Vector3i(stroke, lane, index))
	# Each pair as (distance², item, spot), so the built-in sort orders them nearest first.
	var pairs: Array[Vector3] = []
	for item_index in indices:
		var middle := items[item_index].middle - items[item_index].get_offset()
		for spot_index in spot_positions.size():
			pairs.append(Vector3(middle.distance_squared_to(spot_positions[spot_index]), item_index, spot_index))
	pairs.sort()
	# Packed arrays are copied when passed around, so each is filled where it lives.
	layout.strokes.resize(items.size())
	layout.strokes.fill(-1)
	layout.lanes.resize(items.size())
	layout.lanes.fill(-1)
	layout.order.resize(items.size())
	layout.order.fill(-1)
	var taken := PackedByteArray()
	taken.resize(spot_positions.size())
	taken.fill(0)
	# The fixed items first, on their own strokes; then the rest.
	for fixed_pass in [true, false]:
		for pair in pairs:
			var item_index := int(pair.y)
			var spot_index := int(pair.z)
			if fixed.has(item_index) != fixed_pass or layout.strokes[item_index] >= 0 or taken[spot_index] != 0:
				continue
			var slot := spot_slots[spot_index]
			if fixed_pass and slot.x != fixed[item_index]:
				continue
			layout.strokes[item_index] = slot.x
			layout.lanes[item_index] = slot.y
			layout.order[item_index] = slot.z
			taken[spot_index] = 1


## [param item]'s rotation with its longest edge along [param stroke] (its stroke's direction),
## leaning off it by the item's tilt, turned as little as it can from how it is now.
static func _turn(item: Item, stroke: Vector3) -> Basis:
	var lean_axis := get_side_axes(stroke)[1].rotated(stroke, item.tilt.y)
	var aim := stroke.rotated(lean_axis, item.tilt.x)
	var long_axis := item.get_long_axis()
	if long_axis.dot(aim) < 0.0:
		aim = -aim
	return Basis(Quaternion(long_axis, aim)) * item.basis
