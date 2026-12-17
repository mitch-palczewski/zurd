extends "res://tests/test_case.gd"

## The end-of-round fashion show (plan 2026-12-05-sculpture-fashion-show): each cloud's stats taken as
## it forms (objects, kinds, launches, Zurd bites, its size as built, its volume, the objective cards
## it met and their points, plan 2026-12-17-objective-cards); the show opening
## over the paused game with the world hidden; every cloud on one carousel at one scale; each posing
## as built, bursting into its cloud look and staying a cloud; the finale and back to the first;
## stepping; going back to the menu when nobody touches anything; the clouds in the sky untouched;
## the cards and points on each cloud's card and the round's points in the finale; and an empty show
## without clouds. The world has no terrain or Zurds.

const RoundKeeperScript := preload("res://scenes/world/round_keeper.gd")
const ShowScript := preload("res://scenes/ui/fashion_show/fashion_show.gd")
const Stats := preload("res://scripts/sculpture/sculpture_stats.gd")

const AREA := Vector3(0.0, 100.0, 300.0)
## A box-shaped slab, 4.8 × 3 × 0.7 m.
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"

var world: Node3D
var keeper: RoundKeeperScript
var manager: MassManager
var hud: Node


func after_each() -> void:
	if keeper and is_instance_valid(keeper):
		keeper.release_pause()
	get_tree().paused = false


func test_each_cloud_keeps_its_stats() -> void:
	await _setup()
	var first := await _make_first_cloud()
	var built_size := Stats.new(first).get_size()
	_meet_cards(first)
	first.force_cloud()
	await wait_frames(2)
	check_equal(keeper.clouds.size(), 1, "the keeper takes the cloud's stats as it forms")
	var stats: Stats = keeper.clouds[0]
	check_equal(stats.cards, PackedStringArray(["FAIR", "HAIL"]), "the objective cards it met")
	check_equal(stats.points, 3, "and the points they paid")
	check_equal(stats.parts, 3, "its objects, counting parts (a combined slab lost a part to a bite)")
	check_equal(stats.pieces, 3, "and its fused objects")
	check_equal(stats.launched, 2, "the parts the players launched")
	check_equal(stats.bites, 1, "the Zurd bites it took")
	check_equal(stats.common_group, &"Architecture", "its most common kind")
	check_equal(stats.common_group_parts, 2, "with how many parts")
	check(stats.formed_at >= 0.0 and stats.formed_at < 30.0, "when in the round it formed (%.1f s)" % stats.formed_at)
	check_near(stats.get_size(), built_size, 0.01, "its size as it was built")

	var slab_volume := 0.0
	for i in stats.meshes.size():
		var piece_path := (first.pieces[stats.mesh_pieces[i]] as MassPiece).source_scene_path
		if piece_path == SLAB:
			slab_volume += Stats.get_model_volume(stats.meshes[i].mesh)
	check(slab_volume > 4.8 * 3.0 * 0.7 * 0.85 and slab_volume < 4.8 * 3.0 * 0.7 * 1.15, "the slab model holds about 10 m³ (%.2f)" % slab_volume)

	keeper.time_left = keeper.round_length - 252.0
	var second := await _make_sculpture(AREA + Vector3(0.0, 0.0, 80.0), [OTHER, THIRD], 2.0)
	second.force_cloud()
	await wait_frames(2)
	var big: Stats = keeper.clouds[1]
	check_near(big.formed_at, 252.0, 0.5, "the second formed 4:12 into the round")
	check(big.cards.is_empty() and big.points == 0, "a cloud made another way (the F9 cheat) met no card and paid nothing")
	check_near(big.get_volume(), 8.0 * (stats.get_volume() - slab_volume), 0.01 * big.get_volume(), "volume grows with size cubed: the same two objects at twice the size hold 8 times as much")


func test_the_show_runs_over_the_paused_game() -> void:
	await _setup()
	var first := await _make_first_cloud()
	_meet_cards(first)
	first.force_cloud()
	await wait_frames(2)
	keeper.time_left = keeper.round_length - 252.0
	var second := await _make_sculpture(AREA + Vector3(0.0, 0.0, 80.0), [OTHER, THIRD], 2.0)
	second.force_cloud()
	await wait_frames(2)
	# What the sky's clouds look like before the show.
	var looks := {}
	for stats: Stats in keeper.clouds:
		for mesh_instance in stats.meshes:
			looks[mesh_instance] = [mesh_instance.material_override, mesh_instance.get_child_count()]

	keeper.end_round()
	await wait_frames(2)
	var show := hud.get(&"fashion_show") as ShowScript
	check(show != null and show.is_inside_tree(), "the round's end opens the fashion show")
	if show == null:
		return
	check(get_tree().paused, "over the paused game")
	check(get_tree().root.disable_3d, "and the world isn't drawn")
	check(show.is_connected(&"leave_requested", Callable(hud, &"go_to_menu")), "leaving goes to the menu")
	check_equal(show.get_model_count(), 2, "every cloud is on the carousel")
	check_equal(show.get_current_index(), 0, "the first made at the front")
	var card := show.get_card_text()
	for line in ["Cloud 1 of 2", "FAIR + HAIL  ·  3 points", "3 objects", "m across", "m³", "mostly Architecture", "2 launched by you", "1 Zurd bite"]:
		check(card.contains(line), "its card says '%s' (%s)" % [line, card.replace("\n", " | ")])

	# One scale: the biggest fills its share of the view, the other keeps its true size against it.
	var small: Stats = keeper.clouds[0]
	var big: Stats = keeper.clouds[1]
	check(big.get_reach() > small.get_reach(), "set-up: the second cloud is the bigger")
	check_near(show.get_model_node(0).scale.x, show.get_model_node(1).scale.x, 0.0001, "both stand at one scale")
	var camera := show.get_node(^"Stage/Viewport/Camera") as Camera3D
	var view_height := 2.0 * show.camera_distance * tan(deg_to_rad(camera.fov) * 0.5)
	check_near(show.layout.reaches[1] * 2.0, show.fit_share * view_height, 0.001, "the biggest fills its share of the view as it turns")
	check_near(show.layout.reaches[0] / show.layout.reaches[1], small.get_reach() / big.get_reach(), 0.001, "the smaller keeps its true size")

	# Timings short enough for a test.
	show.carousel_time = 0.2
	show.pose_time = 1.0
	show.burst_time = 0.4
	show.finale_time = 0.8
	show.finale_pull_time = 0.2
	show.restart()
	# The object copies, not their ridge lines (mesh instances under them).
	var copies := show.get_model_node(0).find_children("*", "MeshInstance3D", true, false).filter(
			func(m: MeshInstance3D) -> bool: return not (m.get_parent() is MeshInstance3D))
	check(not copies.is_empty(), "the stand-in is made of mesh copies")
	check(not show.is_cloud_look(0) and copies.all(func(m: MeshInstance3D) -> bool: return m.material_override == null), "it poses as built, in its objects' own materials")
	var burst := await wait_until(func() -> bool: return show.is_cloud_look(0), 2.0)
	check(burst, "then it bursts into its cloud look")
	check(copies.all(func(m: MeshInstance3D) -> bool: return m.material_override is ShaderMaterial), "its objects wear the cloud material")
	var moved := await wait_until(func() -> bool: return show.get_current_index() == 1, 2.0)
	check(moved, "the carousel brings the second cloud round")
	check(show.get_card_text().contains("Cloud 2 of 2") and show.get_card_text().contains("made at 4:12"), "with its card")
	var finale := await wait_until(func() -> bool: return show.is_finale(), 3.0)
	check(finale, "after the last cloud, the finale")
	card = show.get_card_text()
	check(card.contains("2 clouds  ·  3 points") and card.contains("5 objects in all") and card.contains("1 Zurd bite"), "with the round's points and totals (%s)" % card.replace("\n", " | "))
	var again := await wait_until(func() -> bool: return show.get_current_index() == 0, 3.0)
	check(again, "then the show starts again")
	check(show.is_cloud_look(0), "and a cloud that has burst stays a cloud")

	show.pose_time = 100.0
	show.restart()
	show.next()
	check_equal(show.get_current_index(), 1, "next steps on at once")
	show.previous()
	check_equal(show.get_current_index(), 0, "previous steps back")
	show.previous()
	check(show.is_finale(), "before the first comes the finale")
	show.next()
	check_equal(show.get_current_index(), 0, "and after it the first")

	for mesh_instance: MeshInstance3D in looks:
		check(mesh_instance.material_override == looks[mesh_instance][0] and mesh_instance.get_child_count() == looks[mesh_instance][1], "the cloud in the sky is untouched (%s)" % mesh_instance.name)

	show.queue_free()
	await wait_frames(1)
	check(not get_tree().root.disable_3d, "once the show is gone, the world is drawn again")


func test_nobody_touching_anything_goes_back_to_the_menu() -> void:
	await _setup()
	keeper.end_round()
	await wait_frames(2)
	var show := hud.get(&"fashion_show") as ShowScript
	show.disconnect(&"leave_requested", Callable(hud, &"go_to_menu"))
	var left := watch(show.leave_requested)
	show.idle_return_time = 0.5
	show.note_input()
	await wait_seconds(0.3)
	show.note_input()
	await wait_seconds(0.3)
	check(left.is_empty(), "any input starts the wait over")
	await wait_seconds(0.4)
	check_equal(left.size(), 1, "with no input for its time, the show asks to go back to the menu, once")


func test_with_no_clouds_the_show_is_empty() -> void:
	await _setup()
	keeper.end_round()
	await wait_frames(2)
	var show := hud.get(&"fashion_show") as ShowScript
	check_equal(show.get_model_count(), 0, "nothing on the carousel")
	check(show.get_card_text().contains("No clouds this time"), "its card says so")
	show.next()
	await wait_frames(3)
	check_equal(show.get_current_index(), 0, "and stepping does nothing")


func _setup() -> void:
	world = await load_world(false, false, true)
	keeper = world.find_child("RoundKeeper", true, false) as RoundKeeperScript
	manager = get_mass_manager(world)
	hud = keeper.get_node(^"RoundHud")
	manager.cloud_threshold_count = 1000
	keeper.mass_manager = null


## Notes on [param mass] the objective cards it meets, as the board does just before a sculpture becomes
## a cloud: an easy card (1 point) and a medium one (2).
func _meet_cards(mass: SculptureMass) -> void:
	var met: Array[ObjectiveCard] = [ObjectiveDeck.make_count(3), ObjectiveDeck.make_one_model(SLAB, 2)]
	mass.set_meta(ObjectiveBoard.CARDS_META, met)


## The first cloud: a slab (launched, Animals), two more (one launched; both Architecture), and a
## loose slab combined into the first, then bitten off by a Zurd.
func _make_first_cloud() -> SculptureMass:
	var mass := await _make_sculpture(AREA, [SLAB, OTHER, THIRD], 1.0, 2, [&"Animals", &"Architecture", &"Architecture"])
	var slab: MassPiece = null
	for piece in mass.pieces:
		if piece.source_scene_path == SLAB:
			slab = piece
	var loose := spawn_object(SLAB, mass.global_position + Vector3(0.0, 0.0, 30.0))
	for i in PhysicsServer3D.body_get_shape_count(mass.get_rid()):
		if mass.get_piece_for_shape_index(i) == slab:
			loose.body_shape_entered.emit(mass.get_rid(), mass, i, 0)
	for hit in manager.hits_to_fuse:
		loose.body_entered.emit(mass)
	await wait_physics(2)
	check_equal(slab.parts.count(), 2, "set-up: the slab combined")
	var eater := Node3D.new()
	add_child(eater)
	EventBus.eat_requested.emit(eater, slab)
	await wait_physics(2)
	eater.free()
	check_equal(slab.parts.count(), 1, "set-up: a Zurd bit a part off")
	return mass


## A sculpture of the objects at [param paths], fused in a row from [param at], each at [param size];
## the first [param launched] marked as launched by the players, each in its group from [param groups].
func _make_sculpture(at: Vector3, paths: Array, size := 1.0, launched := 0, groups: Array = []) -> SculptureMass:
	var bodies: Array[RigidBody3D] = []
	for i in paths.size():
		var body := spawn_object(paths[i], at + Vector3(i * 8.0 * size, 0.0, 0.0), size)
		if i < launched:
			body.set_meta(LaunchObjectComponent.LAUNCHED_META, true)
		if i < groups.size():
			body.set_meta(ObjectCatalog.GROUP_META, groups[i])
		bodies.append(body)
	var fused := watch(EventBus.object_fused)
	for hit in manager.hits_to_fuse:
		bodies[1].body_entered.emit(bodies[0])
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	for i in range(2, bodies.size()):
		for hit in manager.hits_to_fuse:
			bodies[i].body_entered.emit(mass)
		await wait_physics(2)
	check_equal(mass.pieces.size(), paths.size(), "set-up: a sculpture of %d objects" % paths.size())
	return mass
