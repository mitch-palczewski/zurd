shader_type canvas_item;

// The frozen game behind the progress overlay (plan 2026-12-06-progress-screen): grey and a little
// darker. Draws its own texture (a still of the last frame), or the screen behind it when
// use_screen is on (no still could be taken).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform bool use_screen = false;
// 0 is fully grey, 1 keeps the colours.
uniform float saturation : hint_range(0.0, 1.0) = 0.0;
// How much darker it gets.
uniform float dim : hint_range(0.0, 1.0) = 0.2;

void fragment() {
	vec4 color = use_screen ? textureLod(screen_texture, SCREEN_UV, 0.0) : texture(TEXTURE, UV);
	float grey = dot(color.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(grey), color.rgb, saturation) * (1.0 - dim), 1.0);
}
