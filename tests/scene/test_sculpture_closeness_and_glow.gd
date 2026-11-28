extends "res://tests/test_case.gd"

## Tighter sculptures and the sculpture glow (plan 2026-11-27-controls-closeness-toughness-glow):
## - An object that fuses on moves 10% closer, centre to centre, to the object it touched.
## - Every sculpture has a soft halo around all its objects, pulsing slowly between 12% and 20%
##   opacity, hidden once it's a cloud.
## The world has no terrain.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"

var world: Node3D
var manager: MassManager


func before_each() -> void:
	world = await load_world(false)
	manager = get_mass_manager(world)
	await wait_physics(2)


func test_an_object_fusing_on_moves_closer_to_what_it_touched() -> void:
	var first := spawn_object(SLAB, Vector3(0.0, 100.0, -60.0))
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	var before := MassManager.get_body_center(first).distance_to(MassManager.get_body_center(second))
	var fused := watch(EventBus.object_fused)
	_hit(first, second)
	await wait_physics(2)
	if not check_equal(fused.size(), 2, "set-up: both fused into one sculpture"):
		return
	var a: MassPiece = fused[0][1]
	var b: MassPiece = fused[1][1]
	var after := a.get_center().distance_to(b.get_center())
	check_near(after / before, 1.0 - manager.fuse_closeness, 0.02, "they sit 10% closer, centre to centre")


func test_a_new_sculpture_glows_around_all_its_objects() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	_hit(spawn_beside(THIRD, mass, Vector3.UP), mass)
	await wait_frames(3)
	var glow := mass.glow
	if not check(glow != null and glow.visible, "the sculpture glows"):
		return
	check(mass.pieces.size() >= 3, "set-up: three objects")
	for piece in mass.pieces:
		check(glow.contains(piece.get_center()), "the glow holds %s" % piece.name)
		for box in piece.get_boxes(piece.parts.get_size()):
			check(glow.contains(box * Vector3.ONE) and glow.contains(box * -Vector3.ONE), "and its corners (%s)" % piece.name)


func test_the_glow_pulses_slowly_between_12_and_20_percent() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	var glow := mass.glow
	var low := 1.0
	var high := 0.0
	for i in 40:
		await wait_seconds(glow.pulse_time / 40.0)
		low = minf(low, glow.get_opacity())
		high = maxf(high, glow.get_opacity())
	check(low >= 0.12 - 0.001 and high <= 0.2 + 0.001, "it stays between 12% and 20%")
	check(high - low > 0.06, "and swings across most of that over one pulse")
	check(glow.pulse_time >= 3.0, "slowly")


func test_the_glow_goes_when_the_sculpture_becomes_a_cloud() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	await wait_frames(2)
	check(mass.glow.visible, "set-up: it glows")
	mass.force_cloud()
	await wait_frames(2)
	check(not mass.glow.visible, "a cloud doesn't")


func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	return fused[-1][0]


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in manager.hits_to_fuse:
		body.body_entered.emit(other)
