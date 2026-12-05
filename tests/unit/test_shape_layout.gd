extends "res://tests/test_case.gd"

## ShapeLayout: where a sculpture's objects go in a shape (plan 2026-12-03-sculpture-shape-targets):
## shared out over the strokes by length, laid end to end in each stroke's lanes (one lane for a thin
## line, several side by side and front to back for a bold glob), centred on the sculpture, each one's
## longest edge along its stroke but leaning by its own tilt, and off its spot by its own offset. And
## the shapes in data/sculpture_shapes/ load.

const SHAPES_DIR := "res://data/sculpture_shapes/"
## The shapes the plan asks for, by name.
const SHAPE_NAMES: Array[String] = ["l", "L", "T", "X", "jack", "pyramid", "diamond"]
const ORIGIN := Vector3(3.0, -2.0, 5.0)
## How close positions must be, in metres.
const NEAR := 0.001
## The world's boldness, as SculptureShaper sets it out of the box.
const BOLDNESS := 0.7
const LAYER_SHARE := 0.75

var rng := RandomNumberGenerator.new()


func before_each() -> void:
	rng.seed = 20261203


func test_every_shape_file_loads() -> void:
	var names: Array[String] = []
	for shape in _load_shapes():
		var path := shape.resource_path
		check(shape.get_stroke_count() >= 1 and shape.strokes.size() % 2 == 0, "%s: strokes, as pairs of points" % path)
		for stroke in shape.get_stroke_count():
			check(shape.get_stroke_length(stroke) > 0.0, "%s: stroke %d has a length" % [path, stroke])
		check(not shape.shape_name.is_empty() and not names.has(shape.shape_name), "%s has a name of its own" % path)
		names.append(shape.shape_name)
	for shape_name in SHAPE_NAMES:
		check(names.has(shape_name), "the %s shape is there" % shape_name)
	check_equal(names.size(), SHAPE_NAMES.size(), "and no others")


func test_objects_are_shared_out_by_stroke_length() -> void:
	for shape in _load_shapes():
		var problems: Array[String] = []
		for count in range(0, 41):
			var counts := ShapeLayout.share(shape, count)
			var total := 0
			for stroke_count in counts:
				total += stroke_count
			if total != count:
				problems.append("%d objects: %d shared out" % [count, total])
			if count >= shape.get_stroke_count() and counts.has(0):
				problems.append("%d objects: a stroke got none" % count)
			if count < shape.get_stroke_count() and Array(counts).max() > 1:
				problems.append("%d objects: a stroke got two while another had none" % count)
			for a in shape.get_stroke_count():
				for b in shape.get_stroke_count():
					if shape.get_stroke_length(a) > shape.get_stroke_length(b) and counts[a] < counts[b]:
						problems.append("%d objects: the longer stroke %d got fewer than %d" % [count, a, b])
		check(problems.is_empty(), "%s: every object is shared out, each stroke gets one when there are enough, longer strokes get no fewer (%s)" % [shape.shape_name, problems])


func test_objects_line_up_end_to_end_along_their_strokes() -> void:
	for shape in _load_shapes():
		for count in [1, 2, 5, 8, 13, 25, 40]:
			var items := _random_items(count)
			var layout := ShapeLayout.lay_out(shape, items, ORIGIN)
			var problems := _line_up_problems(shape, items, layout, 1.0)
			check(problems.is_empty(), "%s with %d objects: one place each, in the shape's plane, touching end to end along its stroke (%s)" % [shape.shape_name, count, problems])
	var spaced := _load_shapes()[0]
	var items := _random_items(9)
	var problems := _line_up_problems(spaced, items, ShapeLayout.lay_out(spaced, items, ORIGIN, 1.5), 1.5)
	check(problems.is_empty(), "spacing 1.5 spreads them half as far again (%s)" % [problems])


func test_bold_strokes_lay_their_objects_in_lanes_end_to_end() -> void:
	for shape in _load_shapes():
		for count in [2, 5, 10, 20, 40]:
			var items := _random_items(count)
			var layout := ShapeLayout.lay_out(shape, items, ORIGIN, 0.85, BOLDNESS, LAYER_SHARE)
			var problems := _line_up_problems(shape, items, layout, 0.85)
			check(problems.is_empty(), "%s with %d objects, bold: one place each, end to end along its lane, at spacing 0.85 (%s)" % [shape.shape_name, count, problems])


func test_more_objects_make_more_lanes_and_layers() -> void:
	check_equal(ShapeLayout.get_grid(40, 4.0, 2.0, 0.0, LAYER_SHARE), Vector2i.ONE, "no boldness: one lane, a thin line")
	var last := Vector2i.ONE
	var problems: Array[String] = []
	for count in range(1, 61):
		var grid := ShapeLayout.get_grid(count, 4.0, 2.0, BOLDNESS, LAYER_SHARE)
		if grid.x < last.x or grid.y < last.y:
			problems.append("%d objects: %s, fewer than %s" % [count, grid, last])
		if grid.x * grid.y > maxi(count, 1):
			problems.append("%d objects: %s lanes, more than objects" % [count, grid])
		if grid.y != maxi(1, roundi(grid.x * LAYER_SHARE)):
			problems.append("%d objects: %s, layers aren't their share of the lanes" % [count, grid])
		last = grid
	check(problems.is_empty(), "lanes and layers only grow with the objects, never outnumber them, layers a share of the lanes (%s)" % [problems])
	check(last.x >= 3 and last.y >= 2, "60 objects make a bar several lanes wide and deep (%s)" % last)


func test_a_bold_shape_fills_every_stroke_across_and_front_to_back() -> void:
	for shape in _load_shapes():
		var items := _random_items(30)
		var layout := ShapeLayout.lay_out(shape, items, ORIGIN, 0.85, BOLDNESS, LAYER_SHARE)
		if is_zero_approx(shape.boldness_scale):
			check_equal(layout.grid, Vector2i.ONE, "%s keeps thin strokes, at any boldness" % shape.shape_name)
			continue
		check(layout.grid.x >= 2 and layout.grid.y >= 2, "set-up: %s with 30 objects is bold (%s)" % [shape.shape_name, layout.grid])
		if not shape.is_flat():
			check_equal(layout.grid.x, layout.grid.y, "%s, a 3D shape, keeps square arms whatever the layer share" % shape.shape_name)
		var problems: Array[String] = []
		for stroke in shape.get_stroke_count():
			var across: Dictionary = {}
			var deep: Dictionary = {}
			for index in items.size():
				if layout.strokes[index] == stroke:
					var cell := layout.lane_cells[layout.lanes[index]]
					across[cell.x] = true
					deep[cell.y] = true
			if across.size() < 2 or deep.size() < 2:
				problems.append("stroke %d fills %d lanes across and %d deep" % [stroke, across.size(), deep.size()])
		var lowest := INF
		var highest := -INF
		for place in layout.places:
			lowest = minf(lowest, place.origin.z)
			highest = maxf(highest, place.origin.z)
		if shape.is_flat() and highest - lowest < 0.5:
			problems.append("everything lies within %.2f m of one plane" % (highest - lowest))
		check(problems.is_empty(), "%s: every stroke is a bar, objects side by side and front to back, the same lanes in each (%s)" % [shape.shape_name, problems])


func test_each_object_sits_off_its_spot_by_its_offset() -> void:
	var shape := load(SHAPES_DIR + "t.tres") as SculptureShape
	var items := _random_items(12, true)
	var plain := ShapeLayout.lay_out(shape, items, ORIGIN, 0.85, BOLDNESS, LAYER_SHARE)
	for index in items.size():
		items[index].offset = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
		items[index].middle = plain.places[index].origin + items[index].get_offset()
		items[index].basis = plain.places[index].basis
	var offset := ShapeLayout.lay_out(shape, items, ORIGIN, 0.85, BOLDNESS, LAYER_SHARE)
	var off: Array[int] = []
	for index in items.size():
		if offset.places[index].origin.distance_to(plain.places[index].origin + items[index].get_offset()) > NEAR:
			off.append(index)
	check(off.is_empty(), "each object's place is its spot plus its offset, and the offset doesn't make it trade spots (off: %s)" % [off])


func test_an_outline_centres_each_edge_and_leaves_its_corners_clear() -> void:
	for shape in _load_shapes():
		if not shape.outline:
			continue
		var items := _random_items(16, true)
		var layout := ShapeLayout.lay_out(shape, items, ORIGIN)
		# Equal objects: each edge's objects are centred on the edge's middle, scaled and moved alike
		# for every edge.
		var problems: Array[String] = []
		var spread := _common_scale(shape, layout, items.size())
		for stroke in shape.get_stroke_count():
			var middle: Variant = _stroke_middle(layout, stroke, items.size())
			if middle == null:
				continue
			var edge_middle := (shape.get_stroke_start(stroke) + shape.get_stroke_end(stroke)) * 0.5
			var expected: Vector3 = ORIGIN + spread[1] + edge_middle * spread[0]
			if (middle as Vector3).distance_to(expected) > 0.01:
				problems.append("edge %d's objects centre on %s, not %s" % [stroke, middle, expected])
			# The objects stop short of the edge's ends, leaving the corners clear.
			var half_edge: float = shape.get_stroke_length(stroke) * spread[0] * 0.5
			for index in items.size():
				if layout.strokes[index] == stroke:
					var reach := absf((layout.places[index].origin - expected).dot(shape.get_stroke_direction(stroke))) + items[index].get_length() * 0.5
					if reach > half_edge + 0.01:
						problems.append("edge %d: object %d reaches %.2f m past the middle, the edge only %.2f m" % [stroke, index, reach, half_edge])
		check(problems.is_empty(), "%s: each edge's objects are centred on the edge, short of its corners (%s)" % [shape.shape_name, problems])


func test_oversized_objects_form_the_core() -> void:
	var shape := load(SHAPES_DIR + "t.tres") as SculptureShape
	var arms := _random_items(8, true)
	var items: Array[ShapeLayout.Item] = arms.duplicate()
	var huge := ShapeLayout.Item.new(ORIGIN + Vector3(5.0, 5.0, 5.0), Basis.IDENTITY, Vector3(20.0, 4.0, 2.0))
	var big := ShapeLayout.Item.new(ORIGIN + Vector3(-5.0, 5.0, 5.0), Basis.IDENTITY, Vector3(14.0, 3.0, 2.0))
	items.insert(3, huge)
	items.append(big)
	check(ShapeLayout.get_core_items(items, 0.0).is_empty(), "with core_size 0 nothing goes to the core")
	check_equal(ShapeLayout.get_core_items(items, 2.0), [3, 9], "objects over twice the median length go to the core")
	var layout := ShapeLayout.lay_out(shape, items, ORIGIN, 1.0, 0.0, 0.0, 2.0)
	var alone := ShapeLayout.lay_out(shape, arms, ORIGIN, 1.0, 0.0, 0.0, 2.0)
	var same := true
	for arm in arms.size():
		var index := items.find(arms[arm])
		same = same and layout.strokes[index] >= 0 and layout.places[index].origin.distance_to(alone.places[arm].origin) < NEAR
	check(same, "the arms are laid out from the other objects, just as without the oversized ones")
	check(layout.strokes[3] == -1 and layout.strokes[9] == -1, "the oversized ones lie on no stroke")
	check_near(layout.places[3].origin, layout.core, NEAR, "the biggest sits at the core")
	# The T's core is where its bar and stem meet: on the bar's line and on the stem's.
	for stroke in shape.get_stroke_count():
		var on_stroke: Array[int] = []
		for index in items.size():
			if layout.strokes[index] == stroke:
				on_stroke.append(index)
		if on_stroke.size() < 2:
			continue
		var a := layout.places[on_stroke[0]].origin
		var b := layout.places[on_stroke[1]].origin
		var off := (layout.core - a).cross((b - a).normalized()).length()
		check(off < 0.01, "the core lies on stroke %d's line (%.3f m off)" % [stroke, off])
	var apart := (layout.places[9].origin - layout.places[3].origin)
	check(absf(apart.normalized().z) > 0.999 and apart.length() >= (huge.get_thickness() + big.get_thickness()) * 0.5 - NEAR, "the next one stacks front to back beside it, not inside it")


func test_the_shape_is_centred_on_the_sculpture() -> void:
	for shape in _load_shapes():
		var layout := ShapeLayout.lay_out(shape, _random_items(11), ORIGIN)
		var sum := Vector3.ZERO
		for place in layout.places:
			sum += place.origin
		check_near(sum / layout.places.size(), ORIGIN, NEAR, "%s: the objects' middles average to the point it's laid around" % shape.shape_name)


func test_objects_never_pile_onto_one_spot() -> void:
	for shape in _load_shapes():
		var items := _random_items(12)
		var layout := ShapeLayout.lay_out(shape, items, ORIGIN)
		var problems: Array[String] = []
		for a in items.size():
			for b in range(a + 1, items.size()):
				var apart := layout.places[a].origin.distance_to(layout.places[b].origin)
				if apart < minf(items[a].get_length(), items[b].get_length()) * 0.5:
					problems.append("%d and %d are %.2f m apart" % [a, b, apart])
		check(problems.is_empty(), "%s: no two objects share a spot, joints included (%s)" % [shape.shape_name, problems])
		# Bold, neighbours in lanes side by side are a thickness apart, not a length.
		items = _random_items(30)
		layout = ShapeLayout.lay_out(shape, items, ORIGIN, 0.85, BOLDNESS, LAYER_SHARE)
		var thinnest := INF
		for item in items:
			thinnest = minf(thinnest, item.get_thickness())
		problems.clear()
		for a in items.size():
			for b in range(a + 1, items.size()):
				var apart := layout.places[a].origin.distance_to(layout.places[b].origin)
				if apart < thinnest * 0.25:
					problems.append("%d and %d are %.2f m apart" % [a, b, apart])
		check(problems.is_empty(), "%s, bold: no two objects share a spot, joints included (%s)" % [shape.shape_name, problems])


func test_a_longer_object_takes_more_room() -> void:
	var line := SculptureShape.new()
	line.shape_name = "line"
	line.strokes = PackedVector3Array([Vector3(-1.0, 0.0, 0.0), Vector3(1.0, 0.0, 0.0)])
	var items: Array[ShapeLayout.Item] = []
	for x: float in [-10.0, 0.0, 10.0]:
		items.append(ShapeLayout.Item.new(ORIGIN + Vector3(x, 0.0, 0.0), Basis.IDENTITY, Vector3(2.0, 1.0, 1.0)))
	items[1].size = Vector3(6.0, 1.0, 1.0)
	var layout := ShapeLayout.lay_out(line, items, ORIGIN)
	check_equal(Array(layout.order), [0, 1, 2], "matched in the order they lie along the line")
	check_near(layout.places[0].origin.distance_to(layout.places[1].origin), 4.0, NEAR, "the 6 m object's 2 m neighbour sits 3 + 1 = 4 m from it")
	check_near(layout.places[1].origin.distance_to(layout.places[2].origin), 4.0, NEAR, "on both sides")
	check_near(layout.places[1].origin, ORIGIN, NEAR, "so the long one sits in the middle")


func test_each_longest_edge_follows_its_stroke_leaning_by_its_tilt() -> void:
	for shape in _load_shapes():
		var items := _random_items(9)
		items[0].tilt = Vector2.ZERO
		var layout := ShapeLayout.lay_out(shape, items, ORIGIN)
		var problems: Array[String] = []
		for index in items.size():
			var place := layout.places[index]
			var long_axis := place.basis[items[index].size.max_axis_index()].normalized()
			var off := acos(clampf(absf(long_axis.dot(shape.get_stroke_direction(layout.strokes[index]))), 0.0, 1.0))
			if absf(off - items[index].tilt.x) > 0.01:
				problems.append("%d leans %.3f, its tilt is %.3f" % [index, off, items[index].tilt.x])
			if not place.basis.is_equal_approx(place.basis.orthonormalized()):
				problems.append("%d is stretched, not only turned" % index)
		check(problems.is_empty(), "%s: each object's longest edge lies along its stroke, off it by exactly its tilt (%s)" % [shape.shape_name, problems])


func test_objects_already_in_their_places_stay_there() -> void:
	for shape in _load_shapes():
		var items := _random_items(7, true)
		var first := ShapeLayout.lay_out(shape, items, ORIGIN)
		for index in items.size():
			items[index].middle = first.places[index].origin
			items[index].basis = first.places[index].basis
		var second := ShapeLayout.lay_out(shape, items, ORIGIN)
		var moved: Array[int] = []
		for index in items.size():
			if second.places[index].origin.distance_to(first.places[index].origin) > NEAR or not second.places[index].basis.is_equal_approx(first.places[index].basis):
				moved.append(index)
		check(moved.is_empty(), "%s: laid out again, objects already in their places keep them, turned the same way (moved: %s)" % [shape.shape_name, moved])


## [param count] objects around [constant ORIGIN], turned any way, with tilts of up to 0.4 rad. With
## [param equal], they're all the same size.
func _random_items(count: int, equal := false) -> Array[ShapeLayout.Item]:
	var items: Array[ShapeLayout.Item] = []
	for index in count:
		var size := Vector3(4.0, 2.0, 1.0)
		if not equal:
			size = Vector3(rng.randf_range(1.0, 8.0), rng.randf_range(0.5, 4.0), rng.randf_range(0.5, 4.0))
		var basis := Basis.from_euler(Vector3(rng.randf_range(-PI, PI), rng.randf_range(-PI, PI), rng.randf_range(-PI, PI)))
		var middle := ORIGIN + Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0), rng.randf_range(-10.0, 10.0))
		var tilt := Vector2(rng.randf_range(0.0, 0.4), rng.randf_range(0.0, TAU))
		items.append(ShapeLayout.Item.new(middle, basis, size, tilt))
	return items


## What's wrong with [param layout] as a lay-out of [param items] end to end along the lanes of the
## strokes of [param shape] at [param spacing]; empty when nothing is. A thin layout (one lane) also
## lies in the shape's plane.
func _line_up_problems(shape: SculptureShape, items: Array[ShapeLayout.Item], layout: ShapeLayout, spacing: float) -> Array[String]:
	var problems: Array[String] = []
	var count := items.size()
	if layout.places.size() != count or layout.strokes.size() != count or layout.lanes.size() != count or layout.order.size() != count:
		problems.append("%d places for %d objects" % [layout.places.size(), count])
		return problems
	if layout.lane_cells.size() != layout.grid.x * layout.grid.y:
		problems.append("%d lanes for a grid of %s" % [layout.lane_cells.size(), layout.grid])
	var counts := ShapeLayout.share(shape, count)
	for stroke in shape.get_stroke_count():
		var on_stroke := 0
		for index in count:
			if layout.strokes[index] == stroke:
				on_stroke += 1
		if on_stroke != counts[stroke]:
			problems.append("stroke %d has %d objects, its share is %d" % [stroke, on_stroke, counts[stroke]])
		var direction := shape.get_stroke_direction(stroke)
		for lane in layout.lane_cells.size():
			var in_lane: Array[int] = []
			for index in count:
				if layout.strokes[index] == stroke and layout.lanes[index] == lane:
					in_lane.append(index)
			in_lane.sort_custom(func(a: int, b: int) -> bool: return layout.order[a] < layout.order[b])
			for position in in_lane.size():
				if layout.order[in_lane[position]] != position:
					problems.append("stroke %d lane %d: positions aren't 0 to %d" % [stroke, lane, in_lane.size() - 1])
					break
			for position in range(1, in_lane.size()):
				var a := in_lane[position - 1]
				var b := in_lane[position]
				var step := layout.places[b].origin - layout.places[a].origin
				var expected := (items[a].get_length() + items[b].get_length()) * 0.5 * spacing
				if absf(step.length() - expected) > NEAR or step.normalized().dot(direction) < 0.9999:
					problems.append("stroke %d lane %d: %d to %d is %s, expected %.3f m along %s" % [stroke, lane, a, b, step, expected, direction])
	if layout.grid == Vector2i.ONE and shape.is_flat():
		for index in count:
			if absf(layout.places[index].origin.z - ORIGIN.z) > NEAR:
				problems.append("%d is off the shape's plane" % index)
	return problems


## The scale and shift that map [param layout]'s shape points to the sculpture: from the middles of the
## objects on two edges whose middles differ. [scale, shift].
func _common_scale(shape: SculptureShape, layout: ShapeLayout, count: int) -> Array:
	var known: Array = []
	for stroke in shape.get_stroke_count():
		var middle: Variant = _stroke_middle(layout, stroke, count)
		if middle != null:
			known.append([middle, (shape.get_stroke_start(stroke) + shape.get_stroke_end(stroke)) * 0.5])
	for a in known.size():
		for b in range(a + 1, known.size()):
			var shape_gap: Vector3 = known[b][1] - known[a][1]
			if shape_gap.length() > 0.1:
				var scale: float = (known[b][0] - known[a][0]).length() / shape_gap.length()
				return [scale, known[a][0] - ORIGIN - known[a][1] * scale]
	return [1.0, Vector3.ZERO]


## The middle of the places of the objects on [param stroke], or null when it holds none.
func _stroke_middle(layout: ShapeLayout, stroke: int, count: int) -> Variant:
	var middle := Vector3.ZERO
	var on_stroke := 0
	for index in count:
		if layout.strokes[index] == stroke:
			middle += layout.places[index].origin
			on_stroke += 1
	return middle / on_stroke if on_stroke > 0 else null


func _load_shapes() -> Array[SculptureShape]:
	var shapes: Array[SculptureShape] = []
	for file in DirAccess.get_files_at(SHAPES_DIR):
		if file.get_extension() == "tres":
			var shape := load(SHAPES_DIR.path_join(file)) as SculptureShape
			if check(shape != null, "%s is a SculptureShape" % file):
				shapes.append(shape)
	return shapes
