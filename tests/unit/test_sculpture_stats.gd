extends "res://tests/test_case.gd"

## The fashion show's numbers (plan 2026-12-05-sculpture-fashion-show): a model's volume from its
## triangles, kept on the mesh; and the carousel's layout: one scale for every cloud with the biggest
## filling its share, the clouds spaced evenly in order, never touching each other or the platform.
## A cloud's own stats are checked on real clouds in tests/scene/test_fashion_show.gd.

const Stats := preload("res://scripts/sculpture/sculpture_stats.gd")
const Layout := preload("res://scripts/sculpture/carousel_layout.gd")


func test_a_model_volume_comes_from_its_triangles() -> void:
	var cube := BoxMesh.new()
	check_near(Stats.get_model_volume(cube), 1.0, 0.001, "a 1 m cube holds 1 m³")
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 3.0, 4.0)
	check_near(Stats.get_model_volume(box), 24.0, 0.01, "a 2 × 3 × 4 m box holds 24 m³")
	var ball := SphereMesh.new()
	var ball_volume := Stats.get_model_volume(ball)
	check(ball_volume < 4.0 / 3.0 * PI * 0.125 and ball_volume > 0.45, "a ball of 0.5 m radius holds a bit under 0.52 m³ (%.3f)" % ball_volume)
	check(cube.has_meta(Stats.VOLUME_META), "the volume is kept on the mesh")
	cube.set_meta(Stats.VOLUME_META, 7.0)
	check_near(Stats.get_model_volume(cube), 7.0, 0.0001, "so each model is read once")


func test_an_open_mesh_counts_as_its_box() -> void:
	var surfaces := [[PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(0, 0, 2)]), PackedInt32Array([0, 1, 2])]]
	check_near(Stats.volume_from_surfaces(surfaces), 0.0, 0.0001, "a flat triangle has an empty box: no volume")
	var tilted := [[PackedVector3Array([Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(0, 1, 2)]), PackedInt32Array([0, 1, 2])]]
	check_near(Stats.volume_from_surfaces(tilted), 4.0, 0.0001, "a single tilted triangle closes nothing in, so it counts as its 2 × 1 × 2 box")
	check_near(Stats.volume_from_surfaces([]), 0.0, 0.0001, "no triangles, no volume")


func test_one_scale_with_the_biggest_filling_its_share() -> void:
	var layout := Layout.new(PackedFloat32Array([1.0, 4.0, 2.0]), 6.0, 0.5, 3.0)
	check_near(layout.scale, 0.75, 0.0001, "the biggest (reach 4 m) is 6 units across as it turns")
	check_near(layout.reaches[1], 3.0, 0.0001, "its reach on stage")
	check_near(layout.reaches[0] / layout.reaches[1], 0.25, 0.0001, "the others keep their true size against it")
	check_near(layout.reaches[2] / layout.reaches[1], 0.5, 0.0001, "every one of them")
	for i in 3:
		check_near(layout.lifts[i], layout.reaches[i] + 0.5, 0.0001, "cloud %d floats its reach plus the gap over the platform" % i)


func test_clouds_stand_evenly_in_order_and_never_touch() -> void:
	var reaches := PackedFloat32Array([1.0, 4.0, 2.0, 3.0, 0.5, 4.0, 1.5])
	var layout := Layout.new(reaches, 6.0, 0.5, 3.0)
	var count := reaches.size()
	for i in count:
		check_near(layout.angles[i], TAU * i / count, 0.0001, "cloud %d stands at its even share of the turn, in order" % i)
		var spot := layout.get_position(i)
		check_near(Vector2(spot.x, spot.z).length(), layout.ring_radius, 0.001, "on the rim")
	for i in count:
		var j := (i + 1) % count
		var apart := layout.get_position(i).distance_to(layout.get_position(j))
		check(apart >= layout.reaches[i] + layout.reaches[j] + 0.5 - 0.001, "neighbours %d and %d never touch, however they turn" % [i, j])
	check(layout.ring_radius >= 3.0, "the ring is never smaller than its least radius")
	var few := Layout.new(PackedFloat32Array([0.1, 0.1]), 6.0, 0.5, 3.0)
	check_near(few.ring_radius, maxf(3.0, few.reaches[0] + 0.5), 0.001, "two clouds: the least radius, or room for the biggest to turn")
	var one := Layout.new(PackedFloat32Array([2.0]), 6.0, 0.5, 3.0)
	check_equal(one.angles.size(), 1, "one cloud stands alone")
	check_near(one.angles[0], 0.0, 0.0001, "at the front")
	var none := Layout.new(PackedFloat32Array(), 6.0, 0.5, 3.0)
	check(none.angles.is_empty() and none.ring_radius >= 3.0, "no clouds: an empty carousel")
