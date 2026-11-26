class_name DevCheats
extends Node

## Keyboard cheats for playtesting (plan 2026-11-25-cloud-payoff). Private tinker build only.
## F9 (dev_form_cloud): the sculpture nearest the ship becomes a cloud now, or, with none, a few objects
## ahead of the ship do, so the whole cloud payoff plays.

## How far ahead of the camera the cheat makes a sculpture when there's none.
@export var ahead_distance: float = 120.0
@export var mass_manager: MassManager


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"dev_form_cloud"):
		form_cloud()


## Forms a cloud as F9 does. Returns it, or null.
func form_cloud() -> SculptureMass:
	if mass_manager == null:
		push_warning("DevCheats: No mass_manager assigned.")
		return null
	var ship := get_tree().get_first_node_in_group(PlayerShip.GROUP) as Node3D
	if ship == null:
		push_warning("DevCheats: No ship to form a cloud near.")
		return null
	var camera := get_viewport().get_camera_3d()
	var view := camera.global_transform if camera else ship.global_transform
	var ahead := view.origin - view.basis.z.normalized() * ahead_distance
	return mass_manager.form_cloud_near(ship.global_position, ahead)
