class_name SculptureFx
extends Node

## Placeholder effects for the sculpture-mass events (Sculpture-Mass Design Doc §6). It only listens
## to the EventBus, so effects can change without touching the mass code. Visuals only for now;
## sound will hook onto the same signals once there are audio files.

const BASE_SCALE_META := &"fx_base_scale"
const PUNCH_TWEEN_META := &"fx_punch_tween"

@export_group("Hit")
## How much a loose object's visual swells when a counted hit lands on it (the clatter before fusing).
@export var hit_punch: float = 0.12

@export_group("Fuse")
## How much an object swells as it fuses into a mass.
@export var fuse_punch: float = 0.3

@export_group("Heavy Clouds")
## How far each object of a sculpture swells as Heavy Clouds turns it chrome, and back (plan
## 2026-12-15-first-zurd-augments): a short puff like the cloud burst's, with no pulse.
@export var heavy_punch: float = 0.35
@export_group("Fly Paper")
## A sticky object that catches a Zurd flashes this colour, as a launched object joining a sculpture
## flashes yellow.
@export var sticky_flash_color: Color = Color(0.3, 1.0, 0.25, 0.85)
@export var sticky_flash_time: float = 0.15

@export_group("Combine")
## Length of the grow animation when matching objects combine, and of the shrink animation when a
## Zurd bites a part off. Placeholder until the real animation is designed.
@export var resize_time: float = 0.25
## Flash on the combined object only (Design Doc §4.10).
@export var combine_flash_color: Color = Color(1.0, 0.85, 0.0)
@export var combine_flash_time: float = 0.4

@export_group("Launched Object Joins")
## When an object the players launched joins a sculpture, the whole sculpture shows this colour for
## this long (plan 2026-11-25-fewer-hostiles-and-fuse-flash).
@export var join_flash_color: Color = Color(1.0, 0.9, 0.1)
@export var join_flash_time: float = 0.1

@export_group("Flashes")
@export var merge_flash_color: Color = Color(1.0, 1.0, 1.0)
@export var eaten_flash_color: Color = Color(1.0, 0.0, 0.0)

@export_group("Being Eaten")
## While a Zurd's mouth is biting an object (loose, large or one piece of a sculpture), that object
## pulses this colour, [member bite_pulse_rate] times a second, between [member bite_pulse_min] and full
## (plan 2026-12-12-zurd-feeding-large-objects).
@export var bite_color: Color = Color(1.0, 0.0, 0.0, 0.85)
@export var bite_pulse_rate: float = 4.0
@export_range(0.0, 1.0) var bite_pulse_min: float = 0.15

@export_group("Cloud")
## How much each object puffs up the moment its mass becomes a cloud (0.5 is half again as big),
## together with the mass's white burst.
@export var cloud_pop: float = 0.5
## How much bigger each object stays in the cloud, so the cloud reads fuller and softer.
@export var cloud_swell: float = 0.2
## Time to puff up.
@export var cloud_pop_time: float = 0.15
## Time to settle from the puff to the cloud size.
@export var cloud_settle_time: float = 1.2

@export_group("Cloud Blast")
## The placeholder shockwave of a cloud's blast (plan 2026-11-23-cloud-blast): a white shell that
## grows from the ship to this radius over [member blast_time], fading out.
@export var blast_radius: float = 600.0
@export var blast_time: float = 1.5
@export var blast_color: Color = Color(1.0, 1.0, 1.0, 0.45)

@export_group("Cloud Payoff")
## When a cloud forms, the whole world pulses super-saturated: [member payoff_beats] beats of
## [member payoff_on_time] on and [member payoff_off_time] off (plan 2026-11-25-cloud-payoff). It works
## on the world's environment adjustments, on the world's own copy of the environment.
@export var payoff_beats: int = 3
@export var payoff_on_time: float = 0.4
@export var payoff_off_time: float = 0.4
## Seconds each switch on or off takes, so the beats snap without a hard cut.
@export var payoff_edge_time: float = 0.06
## The peak of a beat (1 is the normal look).
@export var payoff_saturation: float = 3.0
@export var payoff_brightness: float = 1.15
@export var payoff_contrast: float = 1.1

@export_group("Augment Burst")
## Using a Zurd Augment's token (plan 2026-12-16-punchier-augment-use): over live play, the world first
## holds dramatically super-saturated for [member burst_hold_time], then plays [member burst_beats]
## cloud-style beats over [member burst_pulse_time] while every colour cycles round the hue wheel
## [member burst_hue_turns] times.
@export var burst_hold_time: float = 1.0
@export var burst_saturation: float = 5.0
@export var burst_brightness: float = 1.25
@export var burst_contrast: float = 1.2
@export var burst_pulse_time: float = 2.0
@export var burst_beats: int = 3
@export var burst_hue_turns: float = 1.0
## The full-screen hue shift's shader.
@export var hue_shift_shader: Shader = preload("res://assets/shaders/hue_shift.gdshader")

var _payoff_environment: Environment
var _payoff_tween: Tween
var _hue_tween: Tween
## The full-screen rect that turns the world's colours round the hue wheel, under the HUDs.
var _hue_rect: ColorRect
var _hue: float = 0.0
## Objects being bitten -> {"bites": how many Zurds are biting it, "overlay": its red overlay,
## "meshes": the meshes wearing it}. Untyped keys: an object may have been freed.
var _bitten: Dictionary = {}
var _bite_time: float = 0.0


func _ready() -> void:
	EventBus.object_hit.connect(_on_object_hit)
	EventBus.object_fused.connect(_on_object_fused)
	EventBus.masses_merged.connect(_on_masses_merged)
	EventBus.object_eaten.connect(_on_object_eaten)
	EventBus.objects_combined.connect(_on_objects_combined)
	EventBus.object_resized.connect(_on_object_resized)
	EventBus.cloud_formed.connect(_on_cloud_formed)
	EventBus.cloud_blast.connect(_on_cloud_blast)
	EventBus.launched_object_joined.connect(_on_launched_object_joined)
	EventBus.bite_started.connect(_on_bite_started)
	EventBus.bite_stopped.connect(_on_bite_stopped)
	EventBus.augment_started.connect(_on_augment_started)
	EventBus.augment_ended.connect(_on_augment_ended)
	EventBus.zurd_stuck.connect(func(_zurd: Node3D, obj: Node3D) -> void: flash_sticky(obj))
	EventBus.augment_used.connect(func(_id: StringName) -> void: augment_burst())


func _process(delta: float) -> void:
	if _bitten.is_empty():
		return
	_bite_time += delta
	var pulse := 0.5 + 0.5 * cos(TAU * bite_pulse_rate * _bite_time)
	var alpha := bite_color.a * lerpf(bite_pulse_min, 1.0, pulse)
	for obj in _bitten.keys():
		if not is_instance_valid(obj):
			_end_bite_pulse(obj)
			continue
		(_bitten[obj].overlay as StandardMaterial3D).albedo_color.a = alpha


## A Zurd starts biting [param obj]: it pulses red until every bite on it stops.
func _on_bite_started(_zurd: Node3D, obj: Node3D) -> void:
	if not is_instance_valid(obj):
		return
	if _bitten.has(obj):
		_bitten[obj].bites += 1
		return
	var overlay := StandardMaterial3D.new()
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	overlay.albedo_color = bite_color
	var meshes: Array = obj.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = overlay
	if _bitten.is_empty():
		_bite_time = 0.0
	_bitten[obj] = {"bites": 1, "overlay": overlay, "meshes": meshes}


func _on_bite_stopped(_zurd: Node3D, obj: Node3D) -> void:
	if not _bitten.has(obj):
		return
	_bitten[obj].bites -= 1
	if _bitten[obj].bites <= 0:
		_end_bite_pulse(obj)


func _end_bite_pulse(obj: Variant) -> void:
	var entry: Dictionary = _bitten[obj]
	_bitten.erase(obj)
	_clear_overlay(entry.meshes, entry.overlay)


## True while [param obj] pulses red because a Zurd is biting it.
func is_bite_pulsing(obj: Node3D) -> bool:
	return _bitten.has(obj)


func _on_launched_object_joined(mass: SculptureMass) -> void:
	if is_instance_valid(mass):
		mass.flash_hold(join_flash_color, join_flash_time)


## A white shell grows from [param origin] and fades: the placeholder look of a cloud's blast. Seen
## from inside at first, so it whitens the view for a moment.
func _on_cloud_blast(origin: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = blast_color
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	var shell := MeshInstance3D.new()
	shell.name = "CloudBlast"
	shell.mesh = sphere
	shell.material_override = material
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	shell.global_position = origin
	shell.scale = Vector3.ONE * 2.0
	var tween := shell.create_tween().set_parallel()
	tween.tween_property(shell, "scale", Vector3.ONE * maxf(blast_radius, 2.0), maxf(blast_time, 0.01)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, maxf(blast_time, 0.01)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(shell.queue_free)


## True while the cloud payoff's pulses are playing (the unlock card waits for them; plan
## 2026-12-12-object-unlocks).
func is_payoff_playing() -> bool:
	return _payoff_tween != null and _payoff_tween.is_valid() and _payoff_tween.is_running()


## The world's saturation now from the cloud payoff: 1 when it isn't pulsing.
func get_payoff_saturation() -> float:
	if _payoff_environment == null or not _payoff_environment.adjustment_enabled:
		return 1.0
	return _payoff_environment.adjustment_saturation


## The whole world pulses super-saturated, [param beats] times ([member payoff_beats] by default). A
## sequence already running starts over rather than stacking. [param while_paused]: it plays on while the
## game is paused (the ship ability card's roulette). Without a world environment (a bare test scene) it does
## nothing.
func _pulse_world(beats := -1, while_paused := false) -> void:
	if _payoff_environment == null and not _take_world_environment():
		return
	_stop_payoff()
	_payoff_tween = create_tween()
	if while_paused:
		_payoff_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_add_beats(_payoff_tween, payoff_beats if beats < 0 else beats, payoff_on_time, payoff_off_time)
	_payoff_tween.tween_callback(_set_payoff.bind(0.0))


## Stops whatever payoff or burst is playing, the world back to its normal look.
func _stop_payoff() -> void:
	if _payoff_tween and _payoff_tween.is_valid():
		_payoff_tween.kill()
	if _hue_tween and _hue_tween.is_valid():
		_hue_tween.kill()
	_set_payoff(0.0)
	_set_hue(0.0)


## Adds [param beats] cloud payoff beats, [param on_time] on and [param off_time] off, to [param tween].
func _add_beats(tween: Tween, beats: int, on_time: float, off_time: float) -> void:
	var edge := clampf(payoff_edge_time, 0.0, minf(on_time, off_time))
	for beat in maxi(beats, 0):
		tween.tween_method(_set_payoff, 0.0, 1.0, maxf(edge, 0.001))
		tween.tween_interval(maxf(on_time - edge, 0.0))
		tween.tween_method(_set_payoff, 1.0, 0.0, maxf(edge, 0.001))
		tween.tween_interval(maxf(off_time - edge, 0.0))


## A Zurd Augment's token was used (plan 2026-12-16-punchier-augment-use): over live play the world holds
## dramatically super-saturated for [member burst_hold_time], then pulses [member burst_beats] beats over
## [member burst_pulse_time] while its colours cycle round the hue wheel. It plays only while the game
## runs, counts as [method is_payoff_playing], and a cloud forming meanwhile takes over.
func augment_burst() -> void:
	if _payoff_environment == null and not _take_world_environment():
		return
	_stop_payoff()
	var edge := clampf(payoff_edge_time, 0.001, burst_hold_time * 0.5)
	_payoff_tween = create_tween()
	_payoff_tween.tween_method(_set_burst, 0.0, 1.0, edge)
	_payoff_tween.tween_interval(maxf(burst_hold_time - 2.0 * edge, 0.0))
	_payoff_tween.tween_method(_set_burst, 1.0, 0.0, edge)
	var beat := burst_pulse_time / maxf(2.0 * burst_beats, 1.0)
	_add_beats(_payoff_tween, burst_beats, beat, beat)
	_payoff_tween.tween_callback(_set_payoff.bind(0.0))
	_hue_tween = create_tween()
	_hue_tween.tween_interval(burst_hold_time)
	_hue_tween.tween_method(_set_hue, 0.0, burst_hue_turns, maxf(burst_pulse_time, 0.001))
	_hue_tween.tween_callback(_set_hue.bind(0.0))


## The burst's 1 s hold: 0 is the normal look, 1 its peak.
func _set_burst(strength: float) -> void:
	_set_look(strength > 0.0, lerpf(1.0, burst_saturation, strength), lerpf(1.0, burst_brightness, strength),
			lerpf(1.0, burst_contrast, strength))


## How far round the hue wheel the world's colours are turned now, in turns (0: not at all).
func get_hue_shift() -> float:
	return _hue


## Turns the world's colours [param turns] round the hue wheel; a whole number of turns is no change.
func _set_hue(turns: float) -> void:
	_hue = turns
	var shifting := not is_zero_approx(fposmod(turns, 1.0)) and not is_equal_approx(fposmod(turns, 1.0), 1.0)
	if _hue_rect == null:
		if not shifting:
			return
		_add_hue_rect()
	_hue_rect.visible = shifting
	(_hue_rect.material as ShaderMaterial).set_shader_parameter(&"turns", fposmod(turns, 1.0))


## A full-screen rect on its own canvas layer, under the HUDs (and the dash blur), reading the screen.
func _add_hue_rect() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HueShift"
	layer.layer = -2
	add_child(layer)
	_hue_rect = ColorRect.new()
	_hue_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hue_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = hue_shift_shader
	_hue_rect.material = material
	_hue_rect.visible = false
	layer.add_child(_hue_rect)


## Gives the world's WorldEnvironment its own copy of its environment, so the payoff never changes the
## shared scene resource. False when the world has none.
func _take_world_environment() -> bool:
	var world: Node = self
	while world.get_parent() and world.get_parent() != get_tree().root:
		world = world.get_parent()
	var found := world.find_children("*", "WorldEnvironment", true, false)
	if found.is_empty():
		return false
	var holder := found[0] as WorldEnvironment
	if holder.environment == null:
		return false
	_payoff_environment = holder.environment.duplicate() as Environment
	holder.environment = _payoff_environment
	return true


## Sets the cloud payoff's strength: 0 is the normal look, 1 the peak; none at all at 0.
func _set_payoff(strength: float) -> void:
	_set_look(strength > 0.0, lerpf(1.0, payoff_saturation, strength), lerpf(1.0, payoff_brightness, strength),
			lerpf(1.0, payoff_contrast, strength))


func _set_look(enabled: bool, saturation: float, brightness: float, contrast: float) -> void:
	if _payoff_environment == null:
		return
	_payoff_environment.adjustment_enabled = enabled
	_payoff_environment.adjustment_saturation = saturation
	_payoff_environment.adjustment_brightness = brightness
	_payoff_environment.adjustment_contrast = contrast


func _on_object_hit(obj: RigidBody3D, _other: Node3D) -> void:
	for visual in _get_visuals(obj):
		_punch(visual, hit_punch)


func _on_object_fused(mass: SculptureMass, piece: MassPiece) -> void:
	_punch(piece, heavy_punch if mass.is_heavy() else fuse_punch)


func _on_masses_merged(mass: SculptureMass, _absorbed_count: int) -> void:
	mass.flash(merge_flash_color)


func _on_object_eaten(_actor: Node3D, _obj: Node3D, mass: SculptureMass) -> void:
	if mass:
		mass.flash(eaten_flash_color)


func _on_objects_combined(obj: Node3D, _absorbed_parts: int) -> void:
	_flash_overlay(obj, combine_flash_color, combine_flash_time)


## The manager has already put the visuals at [param new_size]; they snap from [param old_size] to
## it with a little overshoot.
func _on_object_resized(obj: Node3D, old_size: float, new_size: float) -> void:
	if new_size <= 0.0:
		return
	for visual in _get_visuals(obj):
		var final_scale := visual.scale
		# Hit punches spring back to the new size from now on.
		visual.set_meta(BASE_SCALE_META, final_scale)
		_kill_tween(visual)
		visual.scale = final_scale * (old_size / new_size)
		var tween := visual.create_tween()
		tween.tween_property(visual, "scale", final_scale, resize_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		visual.set_meta(PUNCH_TWEEN_META, tween)


## Every object in the new cloud puffs up by [member cloud_pop], then settles [member cloud_swell]
## bigger than it was. Each grows around its own middle, not its pivot, so tall objects puff in place.
## The pieces sit under the cloud's body by now, so the middle is worked out in the piece's parent.
func _on_cloud_formed(mass: SculptureMass) -> void:
	_pulse_world()
	for piece in mass.pieces:
		# The last object to fuse may still be in its fuse punch: puff from its normal size.
		var base_scale: Vector3 = piece.get_meta(BASE_SCALE_META, piece.scale)
		piece.set_meta(BASE_SCALE_META, base_scale * (1.0 + cloud_swell))
		_kill_tween(piece)
		var center := (piece.get_parent() as Node3D).to_local(piece.get_center())
		var start := piece.position
		var set_size := func(factor: float) -> void:
			piece.scale = base_scale * factor
			piece.position = center + (start - center) * factor
		var tween := piece.create_tween()
		tween.tween_method(set_size, 1.0, 1.0 + cloud_pop, cloud_pop_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_method(set_size, 1.0 + cloud_pop, 1.0 + cloud_swell, cloud_settle_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		piece.set_meta(PUNCH_TWEEN_META, tween)


## Swells [param node]'s visuals by [param amount] and springs them back to their normal scale.
## Never used on collision shapes, so physics is unaffected.
func _punch(node: Node3D, amount: float) -> void:
	if amount <= 0.0:
		return
	if not node.has_meta(BASE_SCALE_META):
		node.set_meta(BASE_SCALE_META, node.scale)
	var base_scale: Vector3 = node.get_meta(BASE_SCALE_META)

	_kill_tween(node)
	node.scale = base_scale * (1.0 + amount)
	var tween := node.create_tween()
	tween.tween_property(node, "scale", base_scale, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	node.set_meta(PUNCH_TWEEN_META, tween)


func _kill_tween(node: Node3D) -> void:
	if node.has_meta(PUNCH_TWEEN_META):
		var previous: Tween = node.get_meta(PUNCH_TWEEN_META)
		if previous.is_valid():
			previous.kill()


## Lights up only [param obj]'s meshes in [param color] for [param duration], on top of whatever
## material they use, so it works on loose objects and on fused ones (whose material the whole
## mass shares).
func _flash_overlay(obj: Node3D, color: Color, duration: float) -> void:
	var overlay := StandardMaterial3D.new()
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	overlay.albedo_color = color
	var meshes: Array = obj.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = overlay

	# Runs on this node, not the object, so the flash still clears if the object fuses mid-flash.
	var tween := create_tween()
	tween.tween_property(overlay, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.finished.connect(_clear_overlay.bind(meshes, overlay))


## Untyped, because meshes may have been freed since the flash started.
func _clear_overlay(meshes: Array, overlay: Material) -> void:
	for mesh in meshes:
		# A newer flash may have replaced this one.
		if is_instance_valid(mesh) and mesh.material_overlay == overlay:
			mesh.material_overlay = null


## The nodes that show [param obj]: a loose body's children apart from its collision shapes, or all
## of a fused piece's children.
func _get_visuals(obj: Node3D) -> Array[Node3D]:
	var visuals: Array[Node3D] = []
	for child in obj.get_children():
		if child is Node3D and not (child is CollisionShape3D):
			visuals.append(child as Node3D)
	return visuals


## The world pulses as for a new cloud, on and on for about [param seconds], even while the game is
## paused: behind the ship ability card's roulette (plan 2026-12-15-powerup-bricks).
func pulse_world_while_paused(seconds: float) -> void:
	_pulse_world(maxi(roundi(seconds / maxf(payoff_on_time + payoff_off_time, 0.01)), 1), true)


## Heavy Clouds starting or ending (plan 2026-12-15-first-zurd-augments): its sculptures puff. (Disco-Tec's
## world pulse was replaced by the cockpit rumble; plan 2026-12-15-augment-tuning.)
func _on_augment_started(id: StringName) -> void:
	if id == Toolbox.HEAVY_CLOUDS:
		_puff_sculptures()


func _on_augment_ended(id: StringName) -> void:
	if id == Toolbox.HEAVY_CLOUDS:
		_puff_sculptures()


## Heavy Clouds turning on or off: every object of every sculpture that isn't a cloud puffs as it turns
## chrome, or back.
func _puff_sculptures() -> void:
	for node in get_tree().get_nodes_in_group(SculptureMass.GROUP):
		var mass := node as SculptureMass
		if mass == null or mass.is_cloud or mass.is_queued_for_deletion():
			continue
		for piece in mass.pieces:
			_punch(piece, heavy_punch)


## Fly Paper: [param obj] (a loose object or a sculpture's piece) caught a Zurd. A loose object flashes
## [member sticky_flash_color] on its own; a piece flashes its whole sculpture, as joins do.
func flash_sticky(obj: Node3D) -> void:
	if obj is MassPiece:
		var mass := (obj as MassPiece).mass
		if is_instance_valid(mass):
			mass.flash_hold(sticky_flash_color, sticky_flash_time)
	elif is_instance_valid(obj):
		_flash_overlay(obj, sticky_flash_color, sticky_flash_time)
		# The flash takes the overlay off as it ends: the sticky aura goes back on after it.
		# Held weakly: the object may fuse into a sculpture (and be freed) before then.
		var ref: WeakRef = weakref(obj)
		get_tree().create_timer(sticky_flash_time + 0.05, false).timeout.connect(func() -> void:
			var still: Variant = ref.get_ref()
			if still:
				FlyPaper.refresh_aura(still))
