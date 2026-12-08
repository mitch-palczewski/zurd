shader_type canvas_item;

// The halo around the progress overlay's selected cloud (plan 2026-12-08-progress-grid): a glowing
// frame that follows a square's edges, bright on the line and fading softly to both sides. The rect
// is bigger than the slot; `edge` places the line inside it.

uniform vec4 color : source_color = vec4(1.0);
// Where the frame's line is, as a share of the rect's half-size (1 is the rect's own edge).
uniform float edge : hint_range(0.1, 1.0) = 0.8;
// How rounded the frame's corners are, as a share of the half-size.
uniform float corner : hint_range(0.0, 0.5) = 0.06;
// The bright core's half-width and the soft glow's reach, as shares of the half-size.
uniform float core : hint_range(0.0, 0.1) = 0.012;
uniform float glow : hint_range(0.001, 0.5) = 0.09;

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	vec2 q = p - vec2(edge - corner);
	float dist = abs(length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner);
	float line = 1.0 - smoothstep(core, core * 2.0 + 0.002, dist);
	float soft = exp(-dist / glow) * 0.6;
	// Fade out before the rect's own edge, so no square cut-off shows.
	float fade = 1.0 - smoothstep(0.85, 1.0, max(p.x, p.y));
	COLOR = vec4(mix(color.rgb, vec3(1.0), line * 0.35), color.a * clamp(line + soft, 0.0, 1.0) * fade);
}
