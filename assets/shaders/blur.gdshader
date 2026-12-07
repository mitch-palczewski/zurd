shader_type canvas_item;

// The paused game behind the pause screen (plan 2026-12-07-pause-screen), out of focus: the screen
// behind this rect, read from a coarse mip and averaged over a ring of taps so it looks soft rather
// than blocky.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// The mip level read: each step halves the detail.
uniform float blur_amount : hint_range(0.0, 6.0) = 3.0;
// How far apart the taps are, in pixels at full size.
uniform float spread : hint_range(0.0, 32.0) = 12.0;

void fragment() {
	vec2 gap = SCREEN_PIXEL_SIZE * spread;
	vec3 sum = textureLod(screen_texture, SCREEN_UV, blur_amount).rgb * 2.0;
	float weight = 2.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * TAU / 8.0;
		vec2 offset = vec2(cos(angle), sin(angle)) * gap;
		sum += textureLod(screen_texture, SCREEN_UV + offset, blur_amount).rgb;
		sum += textureLod(screen_texture, SCREEN_UV + offset * 2.0, blur_amount).rgb * 0.5;
		weight += 1.5;
	}
	COLOR = vec4(sum / weight, 1.0);
}
