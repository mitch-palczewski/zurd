extends "res://tests/test_case.gd"

## Ship Ability Bricks and the ship ability card (plan 2026-12-15-powerup-bricks): the EK Test world scatters
## bricks over its floor; the ship flies into one, a card spins through the augments' icons and names, lands on the
## rolled ship ability, which goes into the Toolbox, blinks, and then X closes it.

const EK_TEST := "res://scenes/world/ek_test.tscn"
const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"

var world: Node3D
var card: ShipAbilityCard


func before_each() -> void:
	Toolbox.clear()


func after_each() -> void:
	if card and is_instance_valid(card):
		card.close()
	get_tree().paused = false
	Toolbox.clear()


func test_ek_test_scatters_bricks_over_the_play_area() -> void:
	world = await _load_ek()
	await wait_physics(2)
	var bricks := world.find_child("ShipAbilityBricks", true, false) as ShipAbilityBricks
	if not check(bricks != null, "set-up: EK Test has Ship Ability Bricks"):
		return
	var list := bricks.get_bricks()
	check_equal(list.size(), bricks.brick_count, "it places brick_count bricks")
	var director := get_zurd_director(world)
	var inside := true
	var apart := true
	var above := true
	var space := world.get_world_3d().direct_space_state
	for i in list.size():
		var at := list[i].global_position
		inside = inside and Vector2(at.x, at.z).distance_to(director.grazing_center) <= director.grazing_radius
		for j in range(i + 1, list.size()):
			var other := list[j].global_position
			apart = apart and Vector2(at.x - other.x, at.z - other.z).length() >= bricks.brick_spacing - 0.01
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2000.0, at + Vector3.DOWN * 4000.0, 1)
		var hit := space.intersect_ray(query)
		above = above and not hit.is_empty() and at.y - list[i].size * 0.5 > hit["position"].y + 0.5
	check(inside, "every brick is inside the play area")
	check(apart, "at least brick_spacing apart")
	check(above, "each hovering above the floor")

	# Plan 2026-12-15-brick-heights: a random height in the range, never inside scenery.
	var in_range := true
	var clear := true
	var heights: Array[float] = []
	var box := BoxShape3D.new()
	for brick in list:
		var at := brick.global_position
		# Its bottom at the lowest point of its bob.
		var gap := at.y - brick.size * 0.5 - brick.bob_height - bricks.get_floor_height(at)
		heights.append(gap)
		in_range = in_range and gap >= bricks.min_height - 0.01 and gap <= bricks.max_height + 0.01
		box.size = Vector3.ONE * brick.size + Vector3.UP * brick.bob_height * 2.0
		var shape_query := PhysicsShapeQueryParameters3D.new()
		shape_query.shape = box
		shape_query.transform = Transform3D(Basis.IDENTITY, at)
		shape_query.collision_mask = 1
		clear = clear and space.intersect_shape(shape_query, 1).is_empty()
	check(in_range, "each between min_height and max_height above the floor (%s)" % str(heights))
	check(clear, "none inside scenery, the whole way it rises and falls")
	check(heights.max() - heights.min() > 10.0, "the heights vary")

	# 2026-12-15: it slowly rises and falls, its pickup area with it.
	var visual := list[0].get_node(^"Visual") as Node3D
	check(visual.is_ancestor_of(list[0].find_child("Pickup", true, false)), "its pickup area rises and falls with it")
	var low := INF
	var high := -INF
	for i in ceili(list[0].bob_period * 60.0):
		await wait_frames(1)
		low = minf(low, visual.position.y)
		high = maxf(high, visual.position.y)
	check(high - low > list[0].bob_height * 1.5, "it rises and falls about bob_height each way (%.1f m in all)" % (high - low))


func test_world_01_has_no_bricks() -> void:
	world = await load_world(false)
	check(world.find_child("ShipAbilityBricks", true, false) == null, "World 01 has none: bricks are in EK Test only")


func test_flying_into_a_brick_spins_the_card_and_stores_the_ship_ability() -> void:
	world = await _load_ek()
	await wait_physics(2)
	card = world.get_node(^"ShipAbilityCard") as ShipAbilityCard
	var brick := (world.find_child("ShipAbilityBricks", true, false) as ShipAbilityBricks).get_bricks()[0]
	var letters := watch(card.letter_shown)
	var ship := get_ship(world)
	ship.global_position = brick.global_position
	var opened := await wait_until(func() -> bool: return card.is_open(), 2.0)
	if not check(opened, "flying into a brick opens the ship ability card"):
		return
	check(not brick.is_active(), "the brick is collected")
	check_equal(card.get_title(), "ZURD AUGMENT!", "the card's title (plan 2026-12-15-zurd-augments)")
	check(get_tree().paused, "the game pauses")
	var result := card.get_result()
	check(Toolbox.IDS.has(result), "a ship ability was rolled: %s" % result)
	check(Toolbox.get_total() == 0, "it isn't stored until the letter lands")
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	var brightest := 1.0
	for i in 40:
		await wait_frames(1)
		brightest = maxf(brightest, fx.get_payoff_saturation())
	check(brightest > 1.5, "the world pulses super-saturated behind the spinning card, as for a cloud")
	await tap(ShipAbilityCard.CLOSE_ACTION)
	await wait_frames(1)
	check(card.is_open(), "X during the spin doesn't close it")
	var frames := 41
	while not card.can_close() and frames < 1000:
		await wait_frames(1)
		frames += 1
	check(frames >= ceili((card.spin_time + card.blink_time) * 60.0) - 2, "it spins and blinks before it can close (%d frames)" % frames)
	check_equal(Toolbox.get_count(result), 1, "the landed ship ability is in the Tool Box")
	var shown: Array = letters.map(func(args: Array) -> StringName: return args[0])
	var repeats := 0
	for i in range(1, shown.size()):
		if shown[i] == shown[i - 1]:
			repeats += 1
	check(shown.size() >= 8, "it cycles through many letters (%d)" % shown.size())
	check_equal(repeats, 0, "never the same letter twice in a row")
	check_equal(shown[-1], result, "and lands on the rolled one")
	var icon := card.get_icon()
	check(icon != null and icon.name == "Icon_%s" % result, "the card shows the landed augment's icon (plan 2026-12-15-first-zurd-augments)")
	var name_label := card.find_child("Letter", true, false) as Label
	check(name_label != null and name_label.text == Toolbox.get_display_name(result), "and its name")
	await tap(ShipAbilityCard.CLOSE_ACTION)
	await wait_frames(2)
	check(not card.is_open() and not get_tree().paused, "after the blinks X closes it and the game carries on")


func test_only_the_ship_collects_a_brick() -> void:
	world = await _load_ek()
	await wait_physics(2)
	var brick := (world.find_child("ShipAbilityBricks", true, false) as ShipAbilityBricks).get_bricks()[0]
	spawn_object(SLAB, brick.global_position)
	await wait_physics(10)
	check(brick.is_active(), "an object passing through doesn't collect it")


func test_a_collected_brick_comes_back_elsewhere_out_of_view() -> void:
	world = await _load_ek()
	await wait_physics(2)
	card = world.get_node(^"ShipAbilityCard") as ShipAbilityCard
	var bricks := world.find_child("ShipAbilityBricks", true, false) as ShipAbilityBricks
	bricks.brick_respawn_delay = 0.5
	var brick := bricks.get_bricks()[0]
	var was := brick.global_position
	brick.collect()
	check(not brick.is_active(), "set-up: collected")
	await wait_until(func() -> bool: return card.is_open(), 1.0)
	card.close()
	await wait_frames(2)
	# Plan 2026-12-15-ship-abilities-cap: it stays away until a token is used.
	check(bricks.is_away(brick), "it stays away while its token is held")
	await wait_frames(_frames_for(bricks.brick_respawn_delay * 2.0))
	check(not brick.is_active() and not brick.visible, "even after brick_respawn_delay")
	Toolbox.add(&"hurried_zurd")
	Toolbox.use_at(0)
	check(not bricks.is_away(brick) and bricks.get_return_left(brick) > 0.0, "a token used sends it back")
	var back := await wait_until(func() -> bool: return brick.is_active(), 3.0)
	if not check(back, "it comes back after brick_respawn_delay"):
		return
	var at := brick.global_position
	check(Vector2(at.x - was.x, at.z - was.z).length() >= bricks.brick_spacing - 0.01, "somewhere else")
	var ship := get_ship(world)
	check(Vector2(at.x - ship.global_position.x, at.z - ship.global_position.z).length() >= bricks.respawn_min_distance - 0.01,
			"away from the ship")
	var camera := world.get_viewport().get_camera_3d()
	var in_view := true
	for plane in camera.get_frustum():
		in_view = in_view and plane.distance_to(at) <= 10.0
	check(not in_view, "out of its view")


func test_the_bricks_on_the_map_and_the_tokens_held_add_up_to_six() -> void:
	# Plan 2026-12-15-ship-abilities-cap.
	Toolbox.add(&"hurried_zurd", 2)
	world = await _load_ek()
	await wait_physics(2)
	var bricks := world.find_child("ShipAbilityBricks", true, false) as ShipAbilityBricks
	check_equal(bricks.brick_count, Toolbox.MAX_TOKENS, "as many bricks as tokens can be held")
	var on_map := func() -> int:
		return bricks.get_bricks().filter(func(brick: ShipAbilityBrick) -> bool: return brick.is_active()).size()
	check_equal(on_map.call(), 4, "with two tokens held, four bricks are on the map")
	Toolbox.add(&"fly_paper", 4)
	for brick in bricks.get_bricks():
		if brick.is_active():
			brick.collect()
	check_equal(on_map.call(), 0, "with six held, none")
	# The cards the collections queued would pause the game; they aren't what this checks.
	card = world.get_node(^"ShipAbilityCard") as ShipAbilityCard
	card.get_pending().clear()
	card.close()
	get_tree().paused = false
	check_equal(Toolbox.add(&"heavy_clouds"), 0, "and no seventh token")
	bricks.brick_respawn_delay = 0.2
	Toolbox.use_at(0)
	Toolbox.use_at(0)
	await wait_until(func() -> bool: return on_map.call() == 2, 3.0)
	check_equal(on_map.call(), 2, "two used, two come back")
	await wait_frames(_frames_for(0.6))
	check_equal(on_map.call(), 2, "and no more")


func test_the_card_waits_while_paused_and_nothing_opens_over_it() -> void:
	world = await load_world(false)
	card = world.get_node(^"ShipAbilityCard") as ShipAbilityCard
	var pause_screen := world.get_node(^"PauseScreen") as PauseScreen
	var overlay := world.get_node(^"ProgressOverlay") as ProgressOverlay
	pause_screen.open()
	EventBus.ship_ability_brick_collected.emit(null)
	EventBus.ship_ability_brick_collected.emit(null)
	await wait_frames(5)
	check(not card.is_open(), "a brick's card waits while the pause menu is open")
	pause_screen.close()
	var opened := await wait_until(func() -> bool: return card.is_open(), 2.0)
	check(opened, "and opens once the game carries on")
	await tap(PauseScreen.PAUSE_ACTION)
	await wait_frames(2)
	check(not pause_screen.is_open(), "the pause button does nothing while the card is open")
	await tap(ProgressOverlay.OPEN_ACTION)
	await wait_frames(2)
	check(not overlay.is_open(), "nor does the progress button")
	card.close()
	var second := await wait_until(func() -> bool: return card.is_open(), 2.0)
	check(second, "a second brick's card follows the first")
	card.close()
	await wait_frames(2)
	check_equal(Toolbox.get_total(), 2,
			"both ship abilities are stored")


func _load_ek() -> Node3D:
	var ek := (load(EK_TEST) as PackedScene).instantiate() as Node3D
	var director := ek.find_child("ZurdDirector", true, false)
	if director:
		director.set(&"spawn_at_start", false)
	get_tree().root.add_child(ek)
	_worlds.append(ek)
	await get_tree().process_frame
	await get_tree().physics_frame
	return ek


func _frames_for(seconds: float) -> int:
	return ceili(seconds * 60.0)
