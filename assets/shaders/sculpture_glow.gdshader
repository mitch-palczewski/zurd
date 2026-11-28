shader_type spatial;
// A soft halo around a whole sculpture (plan 2026-11-27-controls-closeness-toughness-glow): strongest
// where the surface faces the camera, fading to nothing at the silhouette, so it has no hard edge.
render_mode unshaded, blend_mix, cull_back, depth_draw_never, fog_disabled;

uniform vec3 glow_color : source_color = vec3(1.0);
// Opacity in the middle of the halo; SculptureGlow pulses it.
uniform float opacity : hint_range(0.0, 1.0) = 0.12;
// Higher pulls the glow in from the edge.
uniform float feather : hint_range(0.1, 8.0) = 1.5;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = glow_color;
	ALPHA = opacity * pow(facing, feather);
}
