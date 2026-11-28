extends "res://tests/test_case.gd"

## Combined objects are tougher (plan 2026-11-27-controls-closeness-toughness-glow): a Zurd's bite off
## a fused object made of several matching objects takes 15% longer than off a single one. The world
## has no terrain.

const SLAB := "res://scenes/objects/rigid/GEO_Stock_07_rigid.tscn"
const OTHER := "res://scenes/objects/rigid/GEO_Stock_06_rigid.tscn"

var world: Node3D
var manager: MassManager


func before_each() -> void:
	world = await load_world(false)
	manager = get_mass_manager(world)
	await wait_physics(2)


func test_a_bite_off_a_combined_object_takes_15_percent_longer() -> void:
	var fused := watch(EventBus.object_fused)
	var first := spawn_object(SLAB, Vector3(0.0, 100.0, -60.0))
	var second := spawn_beside(OTHER, first, Vector3.DOWN)
	for i in manager.hits_to_fuse:
		first.body_entered.emit(second)
	await wait_physics(2)
	if not check(fused.size() >= 2, "set-up: a sculpture of two single objects"):
		return
	var single: MassPiece = fused[0][1]
	var combined: MassPiece = fused[1][1]
	# A second part, as a combine would give it (the bite time only looks at the part count).
	var extra := spawn_object(SLAB, Vector3(0.0, 100.0, 60.0))
	combined.parts.absorb(ObjectParts.of(extra), manager.combine_size_mode)
	extra.queue_free()
	check_equal(combined.parts.count(), 2, "set-up: one of them is now combined")

	var mouth := ZurdMouthComponent.new()
	add_child(mouth)
	mouth.active_target = combined
	check_near(mouth.get_bite_duration(), mouth.eat_duration * 1.15, 0.001, "a combined object takes 15% longer to bite")
	mouth.active_target = single
	check_near(mouth.get_bite_duration(), mouth.eat_duration, 0.001, "a single object takes the normal time")
	mouth.active_target = null
	check_near(mouth.get_bite_duration(), mouth.eat_duration, 0.001, "with no target, the normal time")
	mouth.queue_free()
