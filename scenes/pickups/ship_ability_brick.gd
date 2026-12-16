class_name ShipAbilityBrick
extends Node3D

## A Ship Ability Brick (plan 2026-12-15-powerup-bricks; a placeholder look): a gold cube with a "?" on each
## side, hovering above the floor, turning and bobbing. Only the ship collects it (its area sees the
## Player layer alone, so Zurds, objects and sculptures pass through): it shrinks away and
## [signal EventBus.ship_ability_brick_collected] fires. [ShipAbilityBricks] places it and brings it back.

## Fires once when the ship flies into it.
signal collected(brick: ShipAbilityBrick)

const PLAYER_LAYER := 2

@export var size: float = 6.0
@export var color: Color = Color(1.0, 0.76, 0.15)
## Radians per second it turns, and how far up and down from its middle (metres) and how often (seconds)
## it rises and falls (2026-12-15: 0.6 m every 2.4 s, then 4 m every 6 s, then 8 m every 4 s, turning 0.8 → 1.2;
## plan 2026-12-15-augment-tuning).
## Its pickup area rises and falls with it.
@export var turn_speed: float = 1.2
@export var bob_height: float = 8.0
@export var bob_period: float = 4.0
## Seconds it takes to shrink away once collected.
@export var vanish_time: float = 0.25

var _active: bool = true
var _time: float = 0.0
var _vanish_left: float = 0.0
## Where it rests; the bob moves the visual around it.
var _visual: Node3D
var _area: Area3D


func _ready() -> void:
	_build()
	_time = randf() * bob_period


func _process(delta: float) -> void:
	_time += delta
	if _vanish_left > 0.0:
		_vanish_left = maxf(_vanish_left - delta, 0.0)
		_visual.scale = Vector3.ONE * (_vanish_left / maxf(vanish_time, 0.001))
		if _vanish_left <= 0.0:
			visible = false
		return
	if not _active:
		return
	_visual.rotation.y = wrapf(_visual.rotation.y + turn_speed * delta, -PI, PI)
	_visual.position.y = sin(_time / maxf(bob_period, 0.01) * TAU) * bob_height


## True while it can be collected.
func is_active() -> bool:
	return _active


## Puts it at [param at], whole and collectable again.
func place(at: Vector3) -> void:
	global_position = at
	_active = true
	_vanish_left = 0.0
	_visual.scale = Vector3.ONE
	visible = true
	_area.set_deferred(&"monitoring", true)


## Takes it off the map at once, without being collected: hidden and not collectable until placed
## (a brick whose token is still held when the world starts).
func stow() -> void:
	_active = false
	_vanish_left = 0.0
	visible = false
	_area.set_deferred(&"monitoring", false)


func collect() -> void:
	if not _active:
		return
	_active = false
	_vanish_left = vanish_time
	_area.set_deferred(&"monitoring", false)
	collected.emit(self)
	EventBus.ship_ability_brick_collected.emit(self)


func _on_body_entered(body: Node3D) -> void:
	if _active and body is PlayerShip:
		collect()


func _build() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var cube := MeshInstance3D.new()
	cube.name = "Cube"
	var box := BoxMesh.new()
	box.size = Vector3.ONE * size
	cube.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.4
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.35
	cube.material_override = material
	_visual.add_child(cube)
	# A "?" on each side and on top.
	var faces: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.5)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.0, -0.5)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.5, 0.0, 0.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.5, 0.0, 0.0)),
		Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 0.5, 0.0)),
	]
	for face in faces:
		var label := Label3D.new()
		label.text = "?"
		label.font_size = 160
		label.outline_size = 0
		label.pixel_size = size * 0.004
		label.modulate = Color(0.35, 0.12, 0.0)
		label.double_sided = false
		label.transform = Transform3D(face.basis, face.origin * size * 1.01)
		_visual.add_child(label)

	_area = Area3D.new()
	_area.name = "Pickup"
	_area.collision_layer = 0
	_area.collision_mask = 1 << (PLAYER_LAYER - 1)
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3.ONE * size
	shape.shape = box_shape
	_area.add_child(shape)
	_visual.add_child(_area)
	_area.body_entered.connect(_on_body_entered)
