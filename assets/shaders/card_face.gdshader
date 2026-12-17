shader_type spatial;
// The face of an objective card on the cockpit's forecast board (plan
// claude/plans/2026-12-17-objective-cards-plan.md): a retro weather-channel card as vaporwave remembers
// it. A vertical gradient (deep indigo to hot magenta) with faint scanlines, a teal header bar with a
// cyan line under it, a neon perspective grid running to the horizon over the bottom of the card, and a
// thin cyan outline with a soft glow. Unshaded, so it glows like a screen. The card's icon, words and
// pictures sit on top (ForecastCard). Drawn on a QuadMesh the size of [card_size]: UV (0, 0) is the
// top left.
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// The card's size in metres (the quad's), so widths below can be given in metres.
uniform vec2 card_size = vec2(0.2, 0.28);

uniform vec4 top_color : source_color = vec4(0.12, 0.04, 0.36, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.86, 0.1, 0.56, 1.0);
// Where the gradient starts and ends, from the top (0) to the bottom (1).
uniform vec2 gradient_span = vec2(0.15, 1.0);

// Scanlines across the card, and how much each darkens it.
uniform float scanline_count = 70.0;
uniform float scanline_strength = 0.14;

// The header bar: its height in metres, its colour, and the cyan line under it.
uniform float header_height = 0.044;
uniform vec4 header_color : source_color = vec4(0.0, 0.52, 0.56, 1.0);
uniform vec4 header_shade : source_color = vec4(0.0, 0.32, 0.4, 1.0);
uniform float header_line = 0.0025;

// The neon grid: where its horizon is (0 top, 1 bottom), its colour, the lines running to the
// vanishing point (how many cross the card's bottom edge) and the lines across, their width in pixels, and how fast it scrolls toward the
// viewer (named drift so the Lighting Shots tool freezes it).
uniform float grid_top = 0.64;
uniform vec4 grid_color : source_color = vec4(1.0, 0.35, 0.9, 1.0);
uniform float grid_strength = 0.85;
uniform float grid_lines_across = 8.0;
uniform float grid_depth_lines = 1.6;
uniform float grid_line_pixels = 1.3;
uniform float drift = 0.35;
// The glow along the horizon.
uniform vec4 horizon_color : source_color = vec4(1.0, 0.75, 0.95, 1.0);
uniform float horizon_glow = 0.6;

// The outline: its colour, its width and its glow's reach inward, in metres.
uniform vec4 outline_color : source_color = vec4(0.25, 0.95, 1.0, 1.0);
uniform float outline_width = 0.0028;
uniform float glow_width = 0.01;
uniform float glow_strength = 0.45;


// 1 on a line every unit of [coord], [pixels] wide on screen, smoothed over one pixel.
float grid_line(float coord, float pixels) {
	float d = abs(fract(coord - 0.5) - 0.5);
	float w = max(fwidth(coord), 1e-5);
	return 1.0 - smoothstep(w * pixels * 0.5, w * (pixels * 0.5 + 1.0), d);
}


void fragment() {
	vec2 uv = UV;
	vec2 metres = uv * card_size;
	vec3 color = mix(top_color.rgb, bottom_color.rgb, smoothstep(gradient_span.x, gradient_span.y, uv.y));
	color *= 1.0 - scanline_strength * (0.5 + 0.5 * sin(uv.y * scanline_count * TAU));

	if (uv.y > grid_top) {
		// 0 at the horizon, 1 at the card's bottom; the ground's depth is 1 / g.
		float g = (uv.y - grid_top) / (1.0 - grid_top);
		float depth = 1.0 / max(g, 0.03);
		float across = grid_line((uv.x - 0.5) * depth * grid_lines_across, grid_line_pixels);
		float along = grid_line(depth * grid_depth_lines + TIME * drift, grid_line_pixels);
		float lines = max(across, along) * smoothstep(0.0, 0.3, g);
		color = mix(color, grid_color.rgb, lines * grid_strength);
		color += horizon_color.rgb * horizon_glow * exp(-g * 14.0);
	}

	if (metres.y < header_height) {
		color = mix(header_color.rgb, header_shade.rgb, metres.y / header_height);
		color *= 1.0 - scanline_strength * 0.5 * (0.5 + 0.5 * sin(uv.y * scanline_count * TAU));
	} else if (metres.y < header_height + header_line) {
		color = outline_color.rgb;
	}

	float edge = min(min(metres.x, card_size.x - metres.x), min(metres.y, card_size.y - metres.y));
	color = mix(color, outline_color.rgb, glow_strength * exp(-edge / glow_width));
	color = mix(color, outline_color.rgb, 1.0 - smoothstep(outline_width * 0.8, outline_width, edge));
	ALBEDO = color;
}
