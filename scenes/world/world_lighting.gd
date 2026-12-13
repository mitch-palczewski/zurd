class_name WorldLighting
extends Node3D

## Puts the lighting chosen on the main menu (the [code]Lighting[/code] autoload; plan
## claude/plans/2026-12-13-lighting-presets-plan.md) on the world as it starts, in the game only: the
## preset's [Environment] on [member world_environment], and its colour, energy, shadows and height
## on [member sun], keeping the sun's compass direction from the world. With World default it changes
## nothing, so the world keeps its own lighting, which is also what the editor always shows.[br]
## It runs as this node enters the tree, before its children do, so everything that reads the lighting
## as it enters or gets ready (the Graphics settings, the sky canopy's colours) sees the preset's.

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment

## The preset put on this world, or null when it kept its own lighting.
var preset: LightingPreset

var _applied := false


func _enter_tree() -> void:
	if _applied:
		return
	_applied = true
	preset = Lighting.get_preset()
	if preset == null:
		return
	if world_environment and preset.environment:
		world_environment.environment = preset.environment
	if sun:
		sun.light_color = preset.sun_color
		sun.light_energy = preset.sun_energy
		sun.shadow_enabled = preset.sun_shadows
		sun.shadow_opacity = preset.shadow_opacity
		sun.shadow_blur = preset.shadow_blur
		sun.basis = basis_for_elevation(sun.basis, preset.sun_elevation_degrees)


func _ready() -> void:
	# The ship is ready by now; its cockpit light keeps its own direction and layer, only dimmer or
	# brighter.
	if preset == null or is_equal_approx(preset.cockpit_light_scale, 1.0):
		return
	var world := get_parent()
	var cockpit_light := world.find_child("CockpitLight", true, false) as DirectionalLight3D if world else null
	if cockpit_light:
		cockpit_light.light_energy *= preset.cockpit_light_scale


## A light's basis that shines from [param elevation_degrees] above the horizon, from the same compass
## direction as [param from] (straight from the back when [param from] points straight up or down).
## A light shines along its -Z, so its +Z points toward the sun.
static func basis_for_elevation(from: Basis, elevation_degrees: float) -> Basis:
	var toward_sun := from.z
	var flat := Vector3(toward_sun.x, 0.0, toward_sun.z)
	flat = flat.normalized() if flat.length() > 0.001 else Vector3.BACK
	var elevation := deg_to_rad(clampf(elevation_degrees, 1.0, 89.0))
	var toward := flat * cos(elevation) + Vector3.UP * sin(elevation)
	return Basis.looking_at(-toward, Vector3.UP)
