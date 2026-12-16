class_name DevCheats
extends Node

## Keyboard cheats for playtesting. Private tinker build only.
## F10 (dev_record_cloud, plan 2026-12-08-progress-grid): a cloud of a few random objects forms ahead of
## the ship at once, with the whole cloud payoff. It's recorded like any cloud, so it shows in the
## progress overlay. (F9, which turned the nearest sculpture into an unrecorded cloud, was removed.)
## F11 (dev_grant_augment, plan 2026-12-15-first-zurd-augments): adds a Zurd Augment token, the next of
## the seven in turn each press, up to the six held.

const RECORD_CLOUD_ACTION := &"dev_record_cloud"
const GRANT_AUGMENT_ACTION := &"dev_grant_augment"

## How far ahead of the camera the cheat makes its cloud.
@export var ahead_distance: float = 120.0
@export var mass_manager: MassManager

## The next augment F11 gives (an index into [constant Toolbox.IDS]).
var _next_augment: int = 0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(RECORD_CLOUD_ACTION):
		form_cloud()
	elif event.is_action_pressed(GRANT_AUGMENT_ACTION):
		grant_augment()


## Forms a cloud as F10 does. Returns it, or null.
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
	return mass_manager.form_random_cloud(view.origin - view.basis.z.normalized() * ahead_distance)


## Adds the next augment token in turn, as F11 does. Returns it, or &"" when six are held already.
func grant_augment() -> StringName:
	var id: StringName = Toolbox.IDS[_next_augment % Toolbox.IDS.size()]
	if Toolbox.add(id) == 0:
		return &""
	_next_augment += 1
	return id
