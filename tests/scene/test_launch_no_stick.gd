extends "res://tests/test_case.gd"

## A launched object can't stick to anything for its first moments, so a fast burst spreads out
## instead of fusing at the ship (plan 2026-11-23-launch-stamina). The world has no terrain.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

var world: Node3D
var manager: MassManager


func before_each() -> void:
	world = await load_world(false)
	manager = get_mass_manager(world)
	await wait_physics(1)


func test_a_fresh_object_does_not_stick_from_either_side() -> void:
	var launched := spawn_object(SLAB, Vector3(0.0, 200.0, 0.0))
	var other := spawn_object(OTHER, Vector3(40.0, 200.0, 0.0))
	EventBus.object_launched.emit(launched)
	launched.body_entered.emit(other)
	other.body_entered.emit(launched)
	await wait_physics(2)
	check(is_instance_valid(launched) and is_instance_valid(other), "neither fuses during its no-stick time")


func test_it_sticks_normally_after_its_no_stick_time() -> void:
	var launched := spawn_object(SLAB, Vector3(0.0, 200.0, 0.0))
	var other := spawn_object(OTHER, Vector3(40.0, 200.0, 0.0))
	EventBus.object_launched.emit(launched)
	await wait_seconds(manager.launch_no_stick_time + 0.1)
	for i in manager.hits_to_fuse:
		launched.body_entered.emit(other)
	await wait_physics(2)
	check(not is_instance_valid(launched), "a hit after the no-stick time fuses it")


func test_what_it_still_touches_when_the_time_ends_counts() -> void:
	manager.hits_to_fuse = 1
	var launched := spawn_object(SLAB, Vector3(0.0, 200.0, 0.0))
	EventBus.object_launched.emit(launched)
	var other := spawn_beside(OTHER, launched, Vector3.UP, 0.02)
	var touched := false
	# Held pressed together, so the contact begins during the no-stick time and never ends.
	for frame in ceili((manager.launch_no_stick_time + 1.0) * Engine.physics_ticks_per_second):
		if not is_instance_valid(launched) or not is_instance_valid(other):
			break
		launched.linear_velocity = Vector3.UP * 0.5
		other.linear_velocity = Vector3.DOWN * 0.5
		touched = touched or launched.get_colliding_bodies().has(other)
		await get_tree().physics_frame
	check(touched, "set-up: the two touch during the no-stick time")
	check(not is_instance_valid(launched), "an object still touching it fuses once the time is up")
	check(not is_instance_valid(other), "and so does the object it was touching")


func test_objects_that_were_not_launched_stick_at_once() -> void:
	var slab := spawn_object(SLAB, Vector3(0.0, 200.0, 0.0))
	var other := spawn_object(OTHER, Vector3(40.0, 200.0, 0.0))
	for i in manager.hits_to_fuse:
		slab.body_entered.emit(other)
	await wait_physics(2)
	check(not is_instance_valid(slab), "no delay for anything else")
