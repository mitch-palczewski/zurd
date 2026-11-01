class_name Head
extends Node3D

## Floating-head facial-animation controller. Thin API over an AnimationTree that layers
## expression (state machine) + talking (Blend2) + blinking (OneShot). The float/bob is done
## here in code so it never fights the facial clips. See the authoring workflow in
## claude/plans/head_facial_animation.md.
##
## The AnimationTree node graph (and its per-bone blend filters) is built by hand in the
## editor once head.glb exists; until then _ready() guards keep this scene loadable and inert.

@export var bob_height: float = 0.05
@export var bob_speed: float = 1.5

@onready var _tree: AnimationTree = $AnimationTree
@onready var _model: Node3D = $Model

var _expression: AnimationNodeStateMachinePlayback
var _talk: float = 0.0
var _talk_target: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	if not _tree or not _tree.tree_root:
		push_warning("Head: AnimationTree not wired yet; facial API inert until the tree_root is built in the editor.")
		return
	_expression = _tree.get("parameters/Expression/playback")
	_auto_blink()


func _process(delta: float) -> void:
	_time += delta
	if _model:
		_model.position = Vector3(0.0, sin(_time * bob_speed) * bob_height, 0.0)
	if _expression:
		_talk = move_toward(_talk, _talk_target, delta * 8.0)
		_tree.set("parameters/Talk/blend_amount", _talk)


## Cross-fade to an expression state ("happy", "angry", ...). Use HeadClips constants.
func set_expression(expression: StringName) -> void:
	if _expression:
		_expression.travel(expression)


## Ease the generic jaw/lip talk flap in (true) or out (false).
func set_talking(on: bool) -> void:
	_talk_target = 1.0 if on else 0.0


## Fire a one-shot blink over whatever expression is playing.
func blink() -> void:
	if _tree and _tree.tree_root:
		_tree.set("parameters/Blink/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _auto_blink() -> void:
	while is_instance_valid(self) and is_inside_tree():
		await get_tree().create_timer(randf_range(2.0, 5.0)).timeout
		blink()
