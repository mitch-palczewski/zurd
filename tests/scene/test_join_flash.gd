extends "res://tests/test_case.gd"

## Join feedback (plan 2026-11-25-fewer-hostiles-and-fuse-flash): when an object the players launched
## joins a sculpture, by fusing on or by combining with a matching piece, the whole sculpture flashes
## yellow for a moment. Objects the players didn't launch join without it; one they launched keeps
## its mark when it's knocked loose (plan 2026-12-01-pre-merge-prune), so it flashes again if it
## rejoins. The world has no terrain.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"

var world: Node3D
var fx: SculptureFx


func before_each() -> void:
	world = await load_world(false)
	fx = world.find_child("SculptureFx", true, false) as SculptureFx
	await wait_physics(2)


func test_a_launched_object_fusing_on_flashes_the_sculpture_yellow() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	check_equal(mass.get_flash_amount(), 0.0, "set-up: objects that weren't launched fuse without a flash")
	var joined := watch(EventBus.launched_object_joined)
	var body := spawn_beside(THIRD, mass, Vector3.UP)
	body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	_hit(body, mass)
	await wait_physics(1)
	check_equal(joined.size(), 1, "a launched object joining is announced")
	check_equal(mass.get_flash_amount(), 1.0, "the whole sculpture flashes")
	await wait_seconds(fx.join_flash_time + 0.1)
	check_equal(mass.get_flash_amount(), 0.0, "for a moment, then it's back")


func test_a_launched_object_combining_with_a_match_flashes_too() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	var joined := watch(EventBus.launched_object_joined)
	var combined := watch(EventBus.objects_combined)
	var flashed: Array[bool] = [false]
	# The growing match may knock the sculpture apart within the frame, so look at the flash as it's
	# announced. SculptureFx connected first, so it has flashed by then.
	listen(EventBus.launched_object_joined, func(joined_mass: SculptureMass) -> void:
		flashed[0] = joined_mass == mass and mass.get_flash_amount() == 1.0)
	var body := spawn_beside(SLAB, mass, Vector3.UP)
	body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
	_hit(body, mass)
	await wait_physics(1)
	check(not combined.is_empty(), "set-up: it combined with its match")
	check_equal(joined.size(), 1, "a launched object combining is announced")
	check(flashed[0], "and its sculpture flashes")


func test_an_object_that_wasnt_launched_joins_without_a_flash() -> void:
	var mass := await _make_sculpture(Vector3(0.0, 100.0, -60.0))
	var joined := watch(EventBus.launched_object_joined)
	_hit(spawn_beside(THIRD, mass, Vector3.UP), mass)
	await wait_physics(1)
	check(mass.pieces.size() >= 3, "set-up: it fused on")
	check(joined.is_empty() and mass.get_flash_amount() == 0.0, "no flash")


func test_launched_objects_carry_the_mark() -> void:
	var ship := get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	var launched := watch(EventBus.object_launched)
	(ship.get_node(^"LaunchMuzzle") as LaunchObjectComponent).launch_object(null)
	check_equal(launched.size(), 1, "set-up: one launch")
	check(launched[0][0].has_meta(LaunchObjectComponent.LAUNCHED_META), "the launched object is marked")


func _make_sculpture(at: Vector3) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	return fused[-1][0]


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in get_mass_manager(world).hits_to_fuse:
		body.body_entered.emit(other)
