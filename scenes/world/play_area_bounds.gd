class_name PlayAreaBounds
extends Node

## Keeps the game inside the play area (plan 2026-12-13-sculpture-lure, part 2): the Zurd director's
## grazing disc ([member ZurdDirector.grazing_center], [member ZurdDirector.grazing_radius]). Each physics
## frame, after everything has moved, the ship, every Zurd, every loose object and every sculpture past
## the disc's edge is put back on it and loses its outward speed, so it slides along the edge. Clouds
## (in the sky, circling beyond the disc) and Zurds drifting off to vanish are left alone. The players
## could otherwise fly off the terrain and under the map.

## The director whose grazing disc is the play area.
@export var director: ZurdDirector


func _ready() -> void:
	# After the ship, the Zurds and the physics bodies have moved this frame.
	process_physics_priority = 100


func _physics_process(_delta: float) -> void:
	if director == null:
		return
	var ship := get_tree().get_first_node_in_group(PlayerShip.GROUP) as PlayerShip
	if ship:
		ship.velocity = hold(ship, ship.velocity)
	for node in get_tree().get_nodes_in_group(&"zurds"):
		var zurd := node as Zurd
		if zurd and not zurd.is_driven_off():
			zurd.velocity = hold(zurd, zurd.velocity)
	for body in director.get_loose_objects():
		body.linear_velocity = hold(body, body.linear_velocity)
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if mass and not mass.is_cloud:
			mass.linear_velocity = hold(mass, mass.linear_velocity)


## True when [param point] is inside the play area (by X and Z; height doesn't matter).
func is_inside(point: Vector3) -> bool:
	return Vector2(point.x, point.z).distance_to(director.grazing_center) <= director.grazing_radius


## Puts [param node] back on the disc's edge if it's past it, and returns [param velocity] without its
## outward part (unchanged when it's inside).
func hold(node: Node3D, velocity: Vector3) -> Vector3:
	var center := director.grazing_center
	var flat := Vector2(node.global_position.x - center.x, node.global_position.z - center.y)
	var radius := director.grazing_radius
	if flat.length() <= radius:
		return velocity
	var out := flat.normalized()
	var edge := out * radius
	node.global_position = Vector3(center.x + edge.x, node.global_position.y, center.y + edge.y)
	var outward := velocity.x * out.x + velocity.z * out.y
	if outward > 0.0:
		velocity -= Vector3(out.x, 0.0, out.y) * outward
	return velocity

