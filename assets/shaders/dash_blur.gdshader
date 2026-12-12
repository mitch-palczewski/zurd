shader_type canvas_item;

// The dash's blurred screen edges (plan 2026-12-12-dash): the screen behind this rect, smeared outward
// from the middle like a rush of speed. The middle stays sharp and the blur grows toward the edges,
// all scaled by `amount` (the dash's speed). Read from a softer mip as it grows, so it doesn't band.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// 0: no blur at all; 1: the full blur.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// Where the blur starts and where it is full, as a share of the way from the middle to a corner.
uniform float inner : hint_range(0.0, 1.0) = 0.35;
uniform float outer : hint_range(0.0, 1.5) = 0.95;
// How far the smear reaches toward the middle at full strength, as a share of the distance to it.
uniform float reach : hint_range(0.0, 0.3) = 0.08;
// The softest mip read at full strength.
uniform float max_lod : hint_range(0.0, 6.0) = 2.5;

void fragment() {
	vec2 from_middle = SCREEN_UV - vec2(0.5);
	// Measured so the corners sit at about 1 and the middle at 0, whatever the screen's shape.
	float distance_out = length(from_middle) / 0.7071;
	float mask = smoothstep(inner, outer, distance_out) * amount;
	vec3 sum = vec3(0.0);
	const int TAPS = 10;
	for (int i = 0; i < TAPS; i++) {
		float k = float(i) / float(TAPS - 1);
		vec2 uv = SCREEN_UV - from_middle * reach * mask * k;
		sum += textureLod(screen_texture, uv, max_lod * mask).rgb;
	}
	COLOR = vec4(sum / float(TAPS), 1.0);
}
