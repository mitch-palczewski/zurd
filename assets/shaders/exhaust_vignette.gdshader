shader_type canvas_item;

// The red vignette while the ship is exhausted (plan 2026-12-13-tuning-batch): clear in the middle,
// rising to `strength` of `tint` at the screen's corners. `strength` is set every frame by the ship HUD.

uniform vec4 tint : source_color = vec4(1.0, 0.05, 0.05, 1.0);
// 0 (none) to 1: how opaque the corners are.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// Where the red starts and where it is full, as a share of the way from the middle to a corner.
uniform float inner : hint_range(0.0, 1.0) = 0.35;
uniform float outer : hint_range(0.0, 1.5) = 1.0;

void fragment() {
	vec2 from_middle = (UV - 0.5) * 2.0;
	// 1 at the corners, whatever the screen's shape.
	float reach = length(from_middle) / sqrt(2.0);
	float edge = smoothstep(inner, outer, reach);
	COLOR = vec4(tint.rgb, tint.a * strength * edge);
}
