shader_type spatial;
// The face of an objective card on the cockpit's forecast board (plan
// claude/plans/2026-12-17-objective-cards-plan.md): a plain TV weather-forecast panel. A blue gradient
// with a soft highlight near the top, a navy header bar with a light line under it, a darker band at
// the bottom behind the percentage, rounded corners and a thin white border. Unshaded, so it reads like
// a screen. The card's icon, words and pictures sit on top (ForecastCard). Drawn on a QuadMesh the size
// of [card_size]: UV (0, 0) is the top left; lengths are in metres.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec2 card_size = vec2(0.2, 0.3);

uniform vec4 top_color : source_color = vec4(0.2, 0.5, 0.88, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.06, 0.24, 0.58, 1.0);
// A soft lighter glow in the upper body, as on a broadcast graphic.
uniform vec4 highlight_color : source_color = vec4(0.45, 0.72, 1.0, 1.0);
uniform float highlight_strength = 0.35;

// The header bar: its height, its colours top to bottom, and the line under it.
uniform float header_height = 0.04;
uniform vec4 header_top : source_color = vec4(0.07, 0.2, 0.46, 1.0);
uniform vec4 header_bottom : source_color = vec4(0.02, 0.1, 0.3, 1.0);
uniform vec4 line_color : source_color = vec4(0.62, 0.84, 1.0, 1.0);
uniform float line_width = 0.0015;

// The band behind the percentage, from [band_top] (measured from the card's top) to the bottom.
uniform float band_top = 0.2;
uniform vec4 band_color : source_color = vec4(0.02, 0.1, 0.3, 1.0);
uniform float band_strength = 0.55;

// The rounded corners and the border.
uniform float corner_radius = 0.008;
uniform vec4 border_color : source_color = vec4(0.92, 0.96, 1.0, 1.0);
uniform float border_width = 0.0016;


void fragment() {
	vec2 metres = UV * card_size;
	// Distance inside the rounded rectangle (negative outside).
	vec2 from_middle = abs(metres - card_size * 0.5) - (card_size * 0.5 - vec2(corner_radius));
	float inside = corner_radius - (length(max(from_middle, 0.0)) + min(max(from_middle.x, from_middle.y), 0.0));
	if (inside < 0.0) {
		discard;
	}

	vec3 color = mix(top_color.rgb, bottom_color.rgb, smoothstep(0.0, 1.0, UV.y));
	vec2 glow = (metres - vec2(card_size.x * 0.5, header_height + card_size.x * 0.35)) / card_size.x;
	color = mix(color, highlight_color.rgb, highlight_strength * exp(-dot(glow, glow) * 4.0));

	if (metres.y > band_top) {
		color = mix(color, band_color.rgb, band_strength);
		color = mix(color, line_color.rgb, (1.0 - smoothstep(0.0, line_width, metres.y - band_top)) * 0.6);
	}
	if (metres.y < header_height) {
		color = mix(header_top.rgb, header_bottom.rgb, metres.y / header_height);
	} else if (metres.y < header_height + line_width) {
		color = line_color.rgb;
	}

	color = mix(color, border_color.rgb, 1.0 - smoothstep(border_width * 0.7, border_width, inside));
	ALBEDO = color;
}
