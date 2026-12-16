shader_type canvas_item;

// Turns everything drawn under it round the hue wheel (plan 2026-12-16-punchier-augment-use): a Zurd
// Augment's burst cycles the world's colours. 0 or 1 turn leaves the screen as it is.

uniform sampler2D screen: hint_screen_texture, filter_nearest;
uniform float turns = 0.0;

void fragment() {
	vec3 colour = texture(screen, SCREEN_UV).rgb;
	// Rotate round the grey axis (Rodrigues' formula), keeping each colour's brightness.
	float angle = turns * TAU;
	vec3 axis = vec3(0.57735);
	float c = cos(angle);
	float s = sin(angle);
	colour = colour * c + cross(axis, colour) * s + axis * dot(axis, colour) * (1.0 - c);
	COLOR = vec4(max(colour, vec3(0.0)), 1.0);
}
