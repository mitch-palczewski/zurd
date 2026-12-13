class_name LightingPreset
extends Resource

## One lighting look a world can be started with, chosen on the main menu (plan
## claude/plans/2026-12-13-lighting-presets-plan.md; Lighting Design Doc): an [Environment] (sky,
## ambient light, tonemapper, fog, contact shading) and the sun's light. [WorldLighting] puts it on a
## world as it starts; each world keeps its own compass direction for the sun.

## The name the main menu shows.
@export var display_name := ""
## The sky, ambient light, tonemapper, fog and SSAO. Kept in a file of its own under
## assets/lighting/, so it can be tuned in the editor like the worlds' lighting.
@export var environment: Environment

@export_group("Sun")
@export var sun_color := Color.WHITE
@export_range(0.0, 16.0, 0.01) var sun_energy := 1.0
## How high the sun stands above the horizon, in degrees.
@export_range(1.0, 89.0, 0.1) var sun_elevation_degrees := 45.0
@export var sun_shadows := true
## How dark the sun's shadows are: 1 is fully dark, 0 invisible.
@export_range(0.0, 1.0, 0.01) var shadow_opacity := 1.0
## How soft the shadows' edges are (0 is hard).
@export_range(0.0, 10.0, 0.01) var shadow_blur := 1.0

@export_group("Cockpit")
## Multiplies the cockpit light's own energy, so the cockpit can be dimmer in a dark preset.
@export_range(0.0, 2.0, 0.01) var cockpit_light_scale := 1.0
