extends "res://tests/test_case.gd"

## Blend 2, "Raiders" (plan 2026-11-28-tougher-zurds-variants): Zurds that press the sculptures
## harder as the Threat Level rises. The world has no terrain; the ship hovers at a height of 100 m.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"
const THIRD := "res://scenes/objects/rigid/GEO_Stock_05_rigid.tscn"

var world: Node3D
var director: ZurdDirector
var ship: PlayerShip


func test_zurds_get_harder_to_drive_off_as_the_threat_rises() -> void:
	await _setup()
	var bold := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0))
	var timid := director.spawn_zurd(ship.global_position + Vector3(-300.0, 0.0, 0.0))
	bold.temperament.boldness = 1.0
	timid.temperament.boldness = 0.0
	await wait_physics(1)
	check_equal(bold.get_stun_time(), bold.stun_time, "at Threat 0 a swat stuns as long as ever")
	check_equal(bold.get_away_time(), bold.away_time, "and a driven-off Zurd stays away as long")
	var before := bold.temperament.get_drive_off_swats(bold.timid_below, bold.bold_swats)
	_set_threat(5)
	await wait_physics(2)
	check(bold.drive_off_swats > before, "at Threat 5 a bold Zurd takes more swats (%d, was %d)" % [bold.drive_off_swats, before])
	check_equal(timid.drive_off_swats, 1, "a timid one still flees at one")
	check(bold.get_stun_time() < bold.stun_time, "stuns are shorter")
	check(bold.get_away_time() < bold.away_time, "and driven-off Zurds come back sooner")


func test_grazers_see_and_hunt_wider_as_the_threat_rises() -> void:
	await _setup()
	var pack := director.add_pack(ship.global_position + Vector3(300.0, 0.0, 0.0))
	var grazer := director.spawn_zurd(ship.global_position + Vector3(300.0, 0.0, 0.0), director.grazer_role)
	director.join_pack(grazer, pack)
	var shadow := director.spawn_zurd(ship.global_position + Vector3(0.0, 0.0, -300.0), director.shadow_role)
	await wait_physics(1)
	var sight := grazer.sight_component.sight_radius
	var hunt := grazer.hunt_radius
	var shadow_sight := shadow.sight_component.sight_radius
	check_equal(sight, grazer.role.sight_radius, "at Threat 0 a Grazer sees as far as its role says")
	_set_threat(5)
	await wait_physics(2)
	check(grazer.sight_component.sight_radius > sight, "at Threat 5 it sees farther")
	check(grazer.hunt_radius > hunt, "and its pack hunts wider")
	check_equal(shadow.sight_component.sight_radius, shadow_sight, "other roles see as far as before")


func test_at_full_threat_a_pack_raids_its_largest_sculpture() -> void:
	await _setup()
	var area := ship.global_position + Vector3(200.0, 0.0, 0.0)
	var small := await _make_sculpture(area + Vector3(-30.0, 0.0, 20.0), 2)
	var big := await _make_sculpture(area + Vector3(30.0, 0.0, -20.0), 4)
	_set_threat(5)
	var members := _make_pack(area, 3)
	await wait_physics(2)
	members[0].anger.value = 1.0
	members[0].set_hostile(true)
	var pack := members[0].pack_index
	check(director.get_raid(pack) == big, "one Grazer turning Hostile sends its pack to raid the largest sculpture")
	check(members.all(func(zurd: Zurd) -> bool: return zurd.is_hostile and zurd.get_raid() == big), "every packmate turns Hostile and joins")
	var on_it := await wait_until(func() -> bool: return members.all(func(zurd: Zurd) -> bool: return zurd.get_target() is MassPiece and (zurd.get_target() as MassPiece).mass == big), 5.0)
	check(on_it, "each goes for a piece of it")
	check(is_instance_valid(small) and small.get_part_count() == 2, "the smaller sculpture is left alone")


func test_a_raid_ends_when_its_sculpture_is_gone() -> void:
	await _setup()
	var area := ship.global_position + Vector3(200.0, 0.0, 0.0)
	var mass := await _make_sculpture(area, 3)
	_set_threat(5)
	var members := _make_pack(area, 2)
	await wait_physics(2)
	director.start_raid(members[0].pack_index, mass)
	check(members.all(func(zurd: Zurd) -> bool: return zurd.is_raiding()), "set-up: raiding")
	mass.queue_free()
	await wait_physics(3)
	check(director.get_raid(members[0].pack_index) == null, "the raid ends")
	check(members.all(func(zurd: Zurd) -> bool: return not zurd.is_raiding()), "and its members leave it")


func test_at_threat_0_packs_dont_raid() -> void:
	await _setup()
	var area := ship.global_position + Vector3(200.0, 0.0, 0.0)
	await _make_sculpture(area, 3)
	var members := _make_pack(area, 3)
	await wait_physics(2)
	members[0].anger.value = 1.0
	members[0].set_hostile(true)
	check(director.get_raid(members[0].pack_index) == null, "no raid at Threat 0")
	check(not members[1].is_hostile and not members[2].is_hostile, "packmates stay as they were")


func test_at_full_threat_a_zurd_flanks_a_sculpture_on_screen_then_dives() -> void:
	await _setup()
	var camera := get_viewport().get_camera_3d()
	var ahead := -ship.global_basis.z
	var mass := await _make_sculpture(ship.global_position + ahead * 150.0, 3)
	check(camera.is_position_in_frustum(mass.get_global_center_of_mass()), "set-up: the sculpture is on screen")
	_set_threat(5)
	var members := _make_pack(mass.get_global_center_of_mass() + Vector3(0.0, 0.0, -150.0), 1)
	var zurd := members[0]
	zurd.anger.value = 1.0
	zurd.set_hostile(true)
	var flanked := await wait_until(func() -> bool: return zurd.is_flanking(), 5.0)
	if not check(flanked, "it flanks the sculpture"):
		return
	check(not camera.is_position_in_frustum(zurd.get_flank_point()), "by a point outside the view")
	var dove := await wait_until(func() -> bool: return not zurd.is_flanking(), 20.0)
	check(dove, "then dives in")
	check(zurd.get_target() is MassPiece, "at the sculpture")


func test_at_threat_0_zurds_fly_straight_in() -> void:
	await _setup()
	var ahead := -ship.global_basis.z
	var mass := await _make_sculpture(ship.global_position + ahead * 150.0, 3)
	var members := _make_pack(mass.get_global_center_of_mass() + Vector3(0.0, 0.0, -150.0), 1)
	var zurd := members[0]
	zurd.anger.value = 1.0
	zurd.set_hostile(true)
	var hunting := await wait_until(func() -> bool: return zurd.get_target() is MassPiece, 5.0)
	check(hunting, "set-up: it goes for the sculpture")
	await wait_physics(10)
	check(not zurd.is_flanking(), "no flanking at Threat 0")


## A pack of [param count] Grazers at [param center], held still and calm.
func _make_pack(center: Vector3, count: int) -> Array[Zurd]:
	var index := director.add_pack(center)
	var members: Array[Zurd] = []
	for i in count:
		var zurd := director.spawn_zurd(center + Vector3(i * 12.0, 0.0, 10.0), director.grazer_role)
		director.join_pack(zurd, index)
		zurd.anger.value = 0.0
		zurd.hostile_cooldown = 1000.0
		members.append(zurd)
	return members


func _make_sculpture(at: Vector3, parts: int) -> SculptureMass:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, at)
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	_hit(first, second)
	await wait_physics(2)
	var mass: SculptureMass = fused[-1][0]
	var models := [THIRD, SLAB, OTHER]
	for i in range(2, parts):
		var extra := spawn_beside(models[(i - 2) % models.size()], mass, Vector3.UP)
		_hit(extra, mass)
		await wait_physics(2)
	return mass


func _hit(body: RigidBody3D, other: Node) -> void:
	for i in get_mass_manager(world).hits_to_fuse:
		body.body_entered.emit(other)


## Puts the Threat at [param level], held there: no decay and no Pursuit waves.
func _set_threat(level: int) -> void:
	var threat := director.threat
	threat.quiet_time = 1000.0
	threat.drop_hold = 1000.0
	for i in threat.wave_sizes.size():
		threat.wave_sizes[i] = 0
	threat.reset()
	threat.add(threat.level_scores[level])


func _setup() -> void:
	Blends.set_blend(ZurdBlends.Blend.RAIDERS)
	world = await load_world(false)
	director = get_zurd_director(world)
	ship = get_ship(world)
	ship.global_position = Vector3(0.0, 100.0, 0.0)
	director.start_threat()
	await wait_physics(1)
