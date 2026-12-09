shader_type canvas_item;

// The progress overlay's data card as frosted glass (plan 2026-12-08-jiggle-colour-card): what's
// behind the card, blurred the way blur.gdshader blurs the screen, washed toward white by frost. Put
// on the card's panel, so the shape (its rounded corners, softened at the edge) comes from the panel's
// style box: drawn in opaque white, its alpha is the mask.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// How far toward white the blurred view behind the card goes (0 clear glass, 1 solid white).
uniform float frost : hint_range(0.0, 1.0) = 0.35;
uniform vec4 frost_color : source_color = vec4(1.0);
// The blur's mip level and tap spacing in pixels, as in blur.gdshader.
uniform float blur_amount : hint_range(0.0, 6.0) = 3.5;
uniform float spread : hint_range(0.0, 32.0) = 14.0;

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
	COLOR = vec4(mix(sum / weight, frost_color.rgb, frost), COLOR.a);
}
