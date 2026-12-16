extends "res://tests/test_case.gd"

## The first Zurd Augments (plan 2026-12-15-first-zurd-augments): one runs at a time, starting once the
## game runs and counting down only while it does, and each of the seven changes what it says. The world
## has no terrain; the ship hovers at a height of 100 m.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const AREA := Vector3(300.0, 100.0, 0.0)

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip
var runner: ZurdAugments


func before_each() -> void:
	Toolbox.clear()


func after_each() -> void:
	get_tree().paused = false
	Toolbox.clear()


func test_an_augment_starts_when_the_game_runs_and_its_clock_stops_while_paused() -> void:
	await _setup()
	var started := watch(EventBus.augment_started)
	var ended := watch(EventBus.augment_ended)
	get_tree().paused = true
	check(runner.queue(Toolbox.DISCO_TEC), "a used token queues its augment")
	check(not runner.queue(Toolbox.FLY_PAPER), "and no other can wait with it")
	await wait_frames(10)
	check_equal(ZurdAugments.get_active(), &"", "it waits while the game is paused")
	get_tree().paused = false
	await wait_frames(2)
	check_equal(ZurdAugments.get_active(), Toolbox.DISCO_TEC, "and starts once the game runs")
	check_equal(started.size(), 1, "once")
	var left := runner.get_time_left()
	check(left > Toolbox.get_duration(Toolbox.DISCO_TEC) - 0.2, "with its whole duration (%.2f s)" % left)
	check(not runner.queue(Toolbox.FLY_PAPER), "they don't stack: none can be used while one runs")
	get_tree().paused = true
	left = runner.get_time_left()
	await wait_frames(30)
	check_near(runner.get_time_left(), left, 0.0001, "its clock stops while the game is paused")
	get_tree().paused = false
	await wait_frames(5)
	check(runner.get_time_left() < left, "and runs on after")
	runner._time_left = 0.1
	await wait_seconds(0.3)
	check_equal(ZurdAugments.get_active(), &"", "it ends when its time is up")
	check(ended.size() == 1 and ended[0][0] == Toolbox.DISCO_TEC, "with augment_ended")
	check(runner.queue(Toolbox.FLY_PAPER), "then another can be used")


func test_f11_gives_the_next_augment_token_in_turn() -> void:
	await _setup()
	var cheats := world.find_child("DevCheats", true, false) as DevCheats
	check(InputMap.has_action(DevCheats.GRANT_AUGMENT_ACTION), "the F11 action exists")
	check_equal(cheats.grant_augment(), Toolbox.IDS[0], "the first press gives the first augment")
	check_equal(cheats.grant_augment(), Toolbox.IDS[1], "the next press the next")
	check_equal(Toolbox.get_tokens(), [Toolbox.IDS[0], Toolbox.IDS[1]] as Array[StringName], "into the Toolbox")


func test_hurried_zurd_rapid_fires_free_of_stamina() -> void:
	await _setup()
	var stamina := ship.stamina
	stamina.value = stamina.max_stamina
	stamina.is_exhausted = true
	var launched := watch(EventBus.object_launched)
	var shares: Array[float] = []
	listen(EventBus.object_launched, func(obj: Node) -> void:
		shares.append(float(obj.get_meta(LaunchObjectComponent.THREAT_SHARE_META, 1.0))))
	_start(Toolbox.HURRIED_ZURD)
	await wait_frames(1)
	check(not stamina.is_exhausted and stamina.value == 0.0, "it starts with the stamina meter empty")
	hold(&"launch_station_fire")
	await wait_seconds(1.0)
	release(&"launch_station_fire")
	check(launched.size() >= 5, "holding launch fires again and again (%d in a second)" % launched.size())
	check_equal(stamina.value, 0.0, "free of stamina")
	var share := shares[0]
	check(share > 0.0 and share < 1.0, "each counts a share of a launch toward the wanted level (%.2f)" % share)
	runner.end()
	await wait_frames(2)
	launched.clear()
	hold(&"launch_station_fire")
	await wait_seconds(0.6)
	release(&"launch_station_fire")
	check_equal(launched.size(), 1, "once it ends, holding launch fires once")
	check(stamina.value > 0.0, "and pays for it")


func test_quad_shot_fires_four_objects_for_one_launch() -> void:
	await _setup()
	var station := ship.get_node(^"Stations/StationLaunch") as LaunchStation
	var launched := watch(EventBus.object_launched)
	_start(Toolbox.QUAD_SHOT)
	await wait_frames(1)
	var shown := station.get_launch_scene()
	await tap(&"launch_station_fire")
	await wait_frames(1)
	if not check_equal(launched.size(), 4, "one launch fires four objects"):
		return
	check_near(ship.stamina.value, ship.stamina.launch_cost, 1.0, "for the stamina of one")
	var objects: Array = launched.map(func(args: Array) -> Node3D: return args[0])
	check_equal((objects[0] as Node).scene_file_path, shown.resource_path, "the first is the shown object")
	var free_extras := objects.filter(func(obj: Node) -> bool:
		return float(obj.get_meta(LaunchObjectComponent.THREAT_SHARE_META, 1.0)) == 0.0)
	check_equal(free_extras.size(), 3, "the other three don't count toward the wanted level")
	var apart := true
	for i in objects.size():
		for j in range(i + 1, objects.size()):
			apart = apart and (objects[i] as Node3D).global_position.distance_to((objects[j] as Node3D).global_position) > 0.5
	check(apart, "each starts from its own point around the view")


func test_disco_tec_flies_fast_widens_the_view_and_rumbles_the_cockpit() -> void:
	await _setup()
	var flight := ship.flight_controller
	var fx := world.find_child("SculptureFx", true, false) as SculptureFx
	var interior := ship.get_node(^"Cockpit/Interior") as Node3D
	var camera := ship.get_node(^"Cockpit/Camera3D") as Camera3D
	var camera_at := camera.position
	_start(Toolbox.DISCO_TEC)
	hold(&"ship_forward")
	await wait_seconds(2.5)
	check(flight.forward_speed > flight.disco_forward_speed - 5.0, "forward flight reaches Disco-Tec's top speed (%.0f m/s)" % flight.forward_speed)
	check(flight.disco_forward_speed > flight.dash_speed and flight.disco_forward_speed > flight.max_forward_speed * 2.0,
			"well past its usual top speed, and the dash's")
	var base_fov := flight._base_fov
	check(camera.fov > base_fov + flight.disco_fov_kick * 0.9, "the view widens (%.1f°)" % camera.fov)
	check(is_equal_approx(fx.get_payoff_saturation(), 1.0), "the world doesn't pulse")
	var moved := 0.0
	var swelled := false
	for i in 90:
		await wait_frames(1)
		moved = maxf(moved, interior.position.length())
		swelled = swelled or interior.scale.x > 1.001
	check(moved > 0.01, "the cockpit interior shakes (%.3f m)" % moved)
	check(swelled, "and pops")
	check(camera.position.is_equal_approx(camera_at), "the camera doesn't shake")
	var before_fov := camera.fov
	check(flight.dash(), "set-up: a dash starts")
	await wait_seconds(0.5)
	check(ship.velocity.length() > flight.disco_forward_speed + flight.dash_speed * 0.5,
			"a dash stacks on Disco-Tec's speed (%.0f m/s)" % ship.velocity.length())
	check(camera.fov > before_fov + flight.dash_fov_kick * 0.5, "and widens the view further (%.1f°)" % camera.fov)
	await wait_seconds(flight._get_dash_total_time())
	var zurd := director.spawn_zurd(AREA)
	await wait_physics(2)
	ship._on_flight_impact(zurd, 100.0, null)
	check(zurd.is_dispatched(), "ramming a Zurd dispatches it")
	runner.end()
	await wait_seconds(2.5)
	release(&"ship_forward")
	check(flight.forward_speed <= flight.max_forward_speed + 0.5, "once it ends the usual top speed holds again")
	check(camera.fov < base_fov + 0.5, "the view narrows back")
	check(interior.position.is_zero_approx() and interior.scale.is_equal_approx(Vector3.ONE), "and the cockpit is at rest")


func test_hurried_zurd_quad_shot_and_fly_paper_tint_the_screen_and_blink_near_the_end() -> void:
	await _setup()
	var hud := ship.get_node(^"ShipHud") as ShipHud
	for id: StringName in [Toolbox.HURRIED_ZURD, Toolbox.QUAD_SHOT, Toolbox.FLY_PAPER]:
		_start(id)
		await wait_seconds(hud.augment_tint_fade_time + 0.2)
		check_near(hud.get_tint_alpha(), hud.augment_tint_alpha, 0.001, "%s washes the screen" % id)
		var colour := hud.get_tint_color()
		check(colour.is_equal_approx(hud.get_augment_tint(id)), "in its colour")
		var low := 1.0
		var high := 0.0
		for i in 30:
			await wait_frames(1)
			low = minf(low, hud.get_tint_alpha())
			high = maxf(high, hud.get_tint_alpha())
		check(high - low < 0.001, "steady before its last seconds")
		runner._time_left = hud.augment_warn_time - 0.1
		low = 1.0
		high = 0.0
		for i in 40:
			await wait_frames(1)
			low = minf(low, hud.get_tint_alpha())
			high = maxf(high, hud.get_tint_alpha())
		check(low < hud.augment_tint_alpha * 0.6 and high > hud.augment_tint_alpha * 0.9,
				"and blinks in its last %.0f s (%.3f to %.3f)" % [hud.augment_warn_time, low, high])
		runner.end()
		await wait_seconds(hud.augment_tint_fade_time + 0.2)
		check_equal(hud.get_tint_alpha(), 0.0, "gone once it ends")
	check(hud.get_augment_tint(Toolbox.HURRIED_ZURD).is_equal_approx(hud.get_augment_tint(Toolbox.QUAD_SHOT)),
			"Hurried Zurd and Quad Shot share a colour")
	check(not hud.get_augment_tint(Toolbox.FLY_PAPER).is_equal_approx(hud.get_augment_tint(Toolbox.QUAD_SHOT)), "Fly Paper has its own")
	_start(Toolbox.DISCO_TEC)
	await wait_seconds(0.5)
	check_equal(hud.get_tint_alpha(), 0.0, "the other augments have none")
	runner.end()


func test_deflation_shrinks_slows_and_weakens_every_zurd() -> void:
	await _setup()
	var zurd := director.spawn_zurd(AREA)
	var latched := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -40.0))
	await wait_physics(2)
	var radius := zurd.get_body_radius()
	latched._latch(ship)
	_start(Toolbox.DEFLATION)
	await wait_seconds(zurd.deflate_time + 0.2)
	check_near(zurd.get_body_radius(), radius * zurd.deflate_scale, 0.05, "it shrinks")
	check(zurd.movement_component.speed_scale < 1.0, "it moves slower")
	check(not latched.is_latched(), "a latched one lets go")
	var grown := zurd.size
	zurd.set_size(zurd.size + 0.5)
	check_near(zurd.get_body_radius(), radius / grown * (grown + 0.5) * zurd.deflate_scale, 0.05, "it still grows underneath")
	zurd.set_size(grown)
	var other := director.spawn_zurd(AREA + Vector3(0.0, 0.0, 60.0))
	await wait_physics(2)
	other.take_swat(Vector3.RIGHT * 50.0)
	check(other.is_dispatched(), "one swat dispatches it")
	runner.end()
	await wait_seconds(zurd.deflate_time + 0.2)
	check_near(zurd.get_body_radius(), radius, 0.05, "once it ends it's its own size again")
	check_equal(zurd.movement_component.speed_scale, 1.0, "and speed")


func test_grounded_zurds_fall_bounce_hop_and_fly_again() -> void:
	await _setup()
	var ground := _make_ground(AREA + Vector3(0.0, -50.0, 0.0))
	var top := ground.global_position.y + 1.0
	var zurd := director.spawn_zurd(AREA + Vector3(0.0, -10.0, 0.0))
	var latched := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -40.0))
	await wait_physics(2)
	latched._latch(ship)
	_start(Toolbox.GROUNDED_ZURD)
	var landed := await wait_until(func() -> bool: return zurd.is_on_ground(), 6.0)
	check(landed and zurd.global_position.y < top + zurd.get_body_radius() + 2.0, "it falls to the ground")
	var lowest := zurd.global_position.y
	var bounced := false
	for i in 90:
		await wait_physics(1)
		lowest = minf(lowest, zurd.global_position.y)
		bounced = bounced or zurd.global_position.y > lowest + 0.5
	check(bounced, "and bounces off it")
	check(latched.is_latched(), "a latched Zurd stays latched")
	latched._end_ship_attack()
	var fall_from := latched.global_position.y
	await wait_seconds(1.0)
	check(latched.global_position.y < fall_from - 3.0, "until shaken off, then it falls too")
	var settled := await wait_until(func() -> bool: return zurd.is_on_ground() and zurd.velocity.length() < 1.0, 12.0)
	check(settled, "it comes to rest")
	var rest := zurd.global_position.y
	var hopped := false
	for i in 150:
		await wait_physics(1)
		hopped = hopped or zurd.global_position.y > rest + 1.0
	check(hopped, "on the ground it gets about by hopping")
	# One hop by hand, and no more: its landing bounces.
	zurd.hop_interval = 1000.0
	await wait_until(func() -> bool: return zurd.is_on_ground(), 4.0)
	zurd._hop()
	var touched := await wait_until(func() -> bool: return zurd.is_on_ground(), 4.0)
	var touch_y := zurd.global_position.y
	var rose := false
	for i in 60:
		await wait_physics(1)
		rose = rose or zurd.global_position.y > touch_y + 0.2
	check(touched and rose, "a hop's landing bounces too")
	await wait_until(func() -> bool: return zurd.is_on_ground() and zurd.velocity.length() < 1.0, 6.0)
	var radius := zurd.get_body_radius()
	var low := INF
	var high := -INF
	for i in 60:
		await wait_physics(1)
		low = minf(low, zurd.body_mesh.scale.y)
		high = maxf(high, zurd.body_mesh.scale.y)
	check(high - low > 0.01 * zurd.get_shown_size(), "resting on the ground it's never still: its mesh wobbles")
	check_equal(zurd.get_body_radius(), radius, "while its body keeps its size")
	runner.end()
	await wait_physics(2)
	check(not zurd.is_on_ground(), "once it ends it flies again")


func test_heavy_clouds_turns_sculptures_chrome_sinks_them_and_keeps_them_whole() -> void:
	await _setup()
	var manager := get_mass_manager(world)
	var a := spawn_object(SLAB, AREA)
	var b := spawn_beside(SLAB, a, Vector3.RIGHT)
	manager._start_mass(a, b)
	await wait_physics(2)
	var mass := get_tree().get_first_node_in_group(SculptureMass.GROUP) as SculptureMass
	if not check(mass != null and mass.pieces.size() == 2, "set-up: a sculpture of two objects"):
		return
	mass.linear_velocity = Vector3.ZERO
	var home := mass.global_position.y
	_start(Toolbox.HEAVY_CLOUDS)
	await wait_seconds(mass.heavy_turn_time + 0.2)
	check(mass.is_heavy(), "it's heavy")
	check_near(SculptureMass.get_chrome(mass.pieces[0]), 1.0, 0.01, "its objects turn chrome")
	await wait_seconds(1.0)
	check(mass.global_position.y < home - 1.0, "it sinks")
	var zurd := director.spawn_zurd(mass.pieces[0].get_center() + Vector3(10.0, 0.0, 0.0))
	await wait_physics(2)
	var found := zurd.sight_component.find_target(zurd.global_position)
	check(not found is MassPiece, "Zurds don't go for its pieces")
	EventBus.eat_requested.emit(zurd, mass.pieces[0])
	await wait_physics(3)
	check_equal(mass.pieces.size(), 2, "and can't eat them")
	var c := spawn_object(SLAB, mass.pieces[1].get_center() + Vector3(4.0, 0.0, 0.0))
	manager._fuse(c, mass, mass.pieces[1])
	await wait_seconds(mass.heavy_turn_time + 0.2)
	check_near(SculptureMass.get_chrome(mass.pieces[2]), 1.0, 0.01, "an object joining it turns chrome too")
	runner.end()
	await wait_seconds(mass.heavy_turn_time + 0.2)
	check_near(SculptureMass.get_chrome(mass.pieces[0]), 0.0, 0.01, "once it ends it takes its own look back")
	check(mass.is_rising(), "and rises")
	var back := await wait_until(func() -> bool: return not mass.is_rising(), 6.0)
	check(back and mass.global_position.y >= home - 0.5, "to the height it sank from")
	_start(Toolbox.HEAVY_CLOUDS)
	await wait_seconds(mass.heavy_turn_time + 0.2)
	mass.force_cloud()
	check(not mass.is_heavy() and SculptureMass.get_chrome(mass.pieces[0]) == 0.0, "becoming a cloud drops the chrome at once")


func test_fly_paper_sticks_zurds_to_launched_objects_until_dispatched() -> void:
	await _setup()
	var station := ship.get_node(^"Stations/StationLaunch") as LaunchStation
	_start(Toolbox.FLY_PAPER)
	var obj := station.launcher.launch_object()
	if not check(obj != null and FlyPaper.is_sticky(obj), "objects launched while it runs are sticky"):
		return
	check(FlyPaper.get_aura(obj) != null, "with a green aura")
	obj.linear_velocity = Vector3.ZERO
	obj.global_position = AREA
	var zurd := director.spawn_zurd(AREA + Vector3(6.0, 0.0, 0.0))
	zurd.dispatch_swats = 3
	var stuck := watch(EventBus.zurd_stuck)
	await wait_physics(2)
	zurd.catch_object(obj)
	check(zurd.is_stuck() and zurd.get_stuck_to() == obj, "a Zurd it hits is stuck to it")
	check_equal(stuck.size(), 1, "and the object flashes green")
	await wait_physics(1)
	var offset := obj.to_local(zurd.global_position)
	obj.global_position += Vector3(15.0, 0.0, 0.0)
	await wait_physics(2)
	check(obj.to_local(zurd.global_position).distance_to(offset) < 0.5, "it rides along with the object")
	EventBus.eat_requested.emit(zurd, obj)
	await wait_physics(3)
	check(is_instance_valid(obj) and ObjectTracker.is_trackable(obj), "sticky objects can't be eaten")
	zurd.take_swat(Vector3.RIGHT * 80.0)
	await wait_physics(5)
	check(zurd.is_stunned() and zurd.is_stuck(), "a swat stuns it, still stuck")
	check(obj.to_local(zurd.global_position).distance_to(offset) < 0.5, "where it was")
	var other := spawn_beside(SLAB, obj, Vector3.RIGHT)
	get_mass_manager(world)._start_mass(obj, other)
	await wait_physics(2)
	check(zurd.get_stuck_to() is MassPiece, "fused into a sculpture, it stays stuck to its object there")
	var piece := zurd.get_stuck_to() as MassPiece
	check(FlyPaper.is_sticky(piece), "which stays sticky")
	runner.end()
	await wait_physics(1)
	check(zurd.is_trapped() and not director.get_zurds().has(zurd), "once it ends, a Zurd still stuck is trapped: out of the cast")
	check(director.get_respawns_due() >= 1, "and a replacement is due")
	check(FlyPaper.is_sticky(piece), "its object stays uneatable")
	var later := station.launcher.launch_object()
	check(not FlyPaper.is_sticky(later), "new launches aren't sticky")
	var score := director.threat.score
	var dispatched := director.zurds_dispatched
	await wait_until(func() -> bool: return not zurd.is_swat_immune(), 5.0)
	zurd.dispatch_swats = zurd.swats + 1
	zurd.take_swat(Vector3.RIGHT * 80.0)
	check(zurd.is_dispatched() and not zurd.is_stuck(), "only a dispatch frees it")
	check_equal(director.zurds_dispatched, dispatched + 1, "it counts toward the stamina reward")
	check_near(director.threat.score, score, 0.001, "but not toward the wanted level")
	check(not FlyPaper.is_sticky(piece), "and its object is ordinary again")


func test_a_zurd_stuck_to_a_sculpture_is_dispatched_when_it_becomes_a_cloud() -> void:
	await _setup()
	_start(Toolbox.FLY_PAPER)
	var a := spawn_object(SLAB, AREA)
	FlyPaper.make_sticky(a)
	var b := spawn_beside(SLAB, a, Vector3.RIGHT)
	var zurd := director.spawn_zurd(AREA + Vector3(0.0, 8.0, 0.0))
	await wait_physics(2)
	zurd.stick_to(a)
	get_mass_manager(world)._start_mass(a, b)
	await wait_physics(2)
	var mass := get_tree().get_first_node_in_group(SculptureMass.GROUP) as SculptureMass
	mass.force_cloud()
	await wait_physics(3)
	check(zurd.is_dispatched() and not zurd.is_stuck(), "the cloud's blast dispatches it")


func _setup() -> void:
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	runner = world.find_child("ZurdAugments", true, false) as ZurdAugments
	director.start_threat()
	await wait_physics(1)


func _start(id: StringName) -> void:
	runner.queue(id)
	runner.start()


## A wide, flat floor on the Environment layer, its top 1 m above [param at].
func _make_ground(at: Vector3) -> StaticBody3D:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600.0, 2.0, 600.0)
	shape.shape = box
	ground.add_child(shape)
	world.add_child(ground)
	ground.global_position = at
	return ground
