shader_type spatial;
render_mode cull_disabled;

// Open ocean that reaches the horizon (Ocean, scenes/scenery/ocean.gd; plan
// claude/plans/2026-11-26-ocean-world-plan.md). The mesh is a flat 2 x 2 grid that the Ocean keeps
// under the camera: this shader stretches it so vertices are evenly spaced near the middle and ever
// further apart out to the horizon, then moves each vertex by the waves at its WORLD position, so
// moving the mesh never moves the waves.
// The waves are a sum of four Gerstner waves (sharp crests, flat troughs). The Ocean works their
// numbers out from its own settings and its own clock and hands them over (wave_*, wave_time), so
// the script is the one place the waves are described. Normals are worked out per pixel from the
// same waves, plus two scrolling layers of small chop; far away the waves fade to a flat mirror, and
// the last stretch of water bends up to the camera's eye level so the sea meets the horizon.

// ---- Set by Ocean (not tuned here) ----
// Each wave: direction x, direction z, wave number k (2 pi / wavelength), angular speed.
uniform vec4 wave_0 = vec4(1.0, 0.0, 0.1, 1.0);
uniform vec4 wave_1 = vec4(1.0, 0.0, 0.1, 1.0);
uniform vec4 wave_2 = vec4(1.0, 0.0, 0.1, 1.0);
uniform vec4 wave_3 = vec4(1.0, 0.0, 0.1, 1.0);
// Each wave's amplitude (metres) and steepness Q.
uniform vec4 wave_amplitude = vec4(0.0);
uniform vec4 wave_steepness = vec4(0.0);
// Each wave's wavelength (metres), for fading it out with distance.
uniform vec4 wave_length = vec4(60.0);
uniform float wave_time = 0.0;
// The stretched grid: cells per half side, how many of them are evenly spaced, their spacing, and
// how much each further cell grows.
uniform float grid_cells_half = 100.0;
uniform float grid_core_cells = 50.0;
uniform float grid_spacing = 2.0;
uniform float grid_growth = 1.05;
// Distance at which the water meets the horizon (inside the camera's far plane).
uniform float horizon_distance = 11000.0;
uniform bool chop_enabled = true;

// ---- Look ----
uniform vec3 deep_color : source_color = vec3(0.01, 0.06, 0.1);
// The colour light shining through a crest gives it.
uniform vec3 crest_color : source_color = vec3(0.03, 0.24, 0.27);
uniform float crest_tint : hint_range(0.0, 1.0) = 0.6;
uniform vec3 foam_color : source_color = vec3(0.85, 0.9, 0.92);
// Share of the sharpest crest (all four waves lined up) at which foam starts and is full: only
// the rare crests where the waves meet foam.
uniform float foam_start : hint_range(0.0, 1.0) = 0.8;
uniform float foam_full : hint_range(0.0, 1.0) = 1.0;
// How white full foam is.
uniform float foam_amount : hint_range(0.0, 1.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.04;
// Roughness of the far water, which hides sparkle near the horizon.
uniform float far_roughness : hint_range(0.0, 1.0) = 0.18;
uniform float far_roughness_distance = 3000.0;

// ---- Small chop ----
uniform sampler2D chop_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// Metres per repeat of the chop texture (the second layer is a little smaller).
uniform float chop_size = 24.0;
uniform float chop_strength : hint_range(0.0, 2.0) = 0.35;
uniform float chop_speed = 0.6;
// Distances (metres) over which the chop fades out.
uniform float chop_fade_start = 120.0;
uniform float chop_fade_end = 600.0;

// ---- Fading with distance ----
// Distances over which the waves stop moving the surface (beyond them the normals still show them).
uniform float displacement_fade_start = 150.0;
uniform float displacement_fade_end = 450.0;
// A wave's ripples on the normals fade out past this many of its wavelengths away.
uniform float normal_fade_wavelengths = 60.0;

varying vec2 grid_xz;
varying float wave_height;
varying float camera_distance;

// Distance from the grid's middle of a vertex at u (-1 to 1 across the mesh).
float stretch(float u) {
	float cell = abs(u) * grid_cells_half;
	float d;
	if (cell <= grid_core_cells) {
		d = cell * grid_spacing;
	} else {
		float beyond = cell - grid_core_cells;
		d = grid_core_cells * grid_spacing + grid_spacing * (pow(grid_growth, beyond) - 1.0) / log(grid_growth);
	}
	return sign(u) * d;
}

// One Gerstner wave's offset of the point at xz.
vec3 gerstner(vec4 wave, float amplitude, float steepness, vec2 xz) {
	float f = wave.z * dot(wave.xy, xz) - wave.w * wave_time;
	float c = cos(f);
	return vec3(steepness * amplitude * wave.x * c, amplitude * sin(f), steepness * amplitude * wave.y * c);
}

// Adds one Gerstner wave's slope to normal and its crest sharpness to sharp, scaled by fade.
void gerstner_normal(vec4 wave, float amplitude, float steepness, vec2 xz, float fade, inout vec3 normal, inout float sharp) {
	float f = wave.z * dot(wave.xy, xz) - wave.w * wave_time;
	float ka = wave.z * amplitude * fade;
	float c = cos(f);
	float s = sin(f);
	normal.x -= wave.x * ka * c;
	normal.z -= wave.y * ka * c;
	normal.y -= steepness * ka * s;
	sharp += steepness * ka * s;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 camera = INV_VIEW_MATRIX[3].xyz;
	vec2 xz = origin.xz + vec2(stretch(VERTEX.x), stretch(VERTEX.z));
	vec2 from_camera = xz - camera.xz;
	float distance_out = length(from_camera);
	// Nothing past the horizon distance: the grid's corners pull in onto that circle.
	if (distance_out > horizon_distance) {
		xz = camera.xz + from_camera * (horizon_distance / distance_out);
		distance_out = horizon_distance;
	}
	grid_xz = xz;

	float fade = 1.0 - smoothstep(displacement_fade_start, displacement_fade_end, distance_out);
	vec3 offset = gerstner(wave_0, wave_amplitude.x, wave_steepness.x, xz)
			+ gerstner(wave_1, wave_amplitude.y, wave_steepness.y, xz)
			+ gerstner(wave_2, wave_amplitude.z, wave_steepness.z, xz)
			+ gerstner(wave_3, wave_amplitude.w, wave_steepness.w, xz);
	offset *= fade;
	wave_height = offset.y;
	vec3 world = vec3(xz.x, origin.y, xz.y) + offset;

	// The last stretch bends up to just below eye level, so from any height the sea reaches the
	// horizon instead of ending in a visible edge.
	float eye_above = max(camera.y - origin.y, 0.0);
	float bend = smoothstep(horizon_distance * 0.5, horizon_distance, distance_out);
	world.y = mix(world.y, origin.y + eye_above - distance_out * 0.0005, bend * bend);

	VERTEX = world - origin;
	camera_distance = distance_out;
}

void fragment() {
	vec3 normal = vec3(0.0, 1.0, 0.0);
	float sharp = 0.0;
	float d = camera_distance;
	gerstner_normal(wave_0, wave_amplitude.x, wave_steepness.x, grid_xz, 1.0 - smoothstep(0.0, normal_fade_wavelengths * wave_length.x, d), normal, sharp);
	gerstner_normal(wave_1, wave_amplitude.y, wave_steepness.y, grid_xz, 1.0 - smoothstep(0.0, normal_fade_wavelengths * wave_length.y, d), normal, sharp);
	gerstner_normal(wave_2, wave_amplitude.z, wave_steepness.z, grid_xz, 1.0 - smoothstep(0.0, normal_fade_wavelengths * wave_length.z, d), normal, sharp);
	gerstner_normal(wave_3, wave_amplitude.w, wave_steepness.w, grid_xz, 1.0 - smoothstep(0.0, normal_fade_wavelengths * wave_length.w, d), normal, sharp);

	if (chop_enabled) {
		float chop_fade = 1.0 - smoothstep(chop_fade_start, chop_fade_end, d);
		if (chop_fade > 0.0) {
			vec2 drift = wave_0.xy * chop_speed * wave_time;
			vec3 a = texture(chop_normal, (grid_xz + drift) / chop_size).rgb * 2.0 - 1.0;
			vec3 b = texture(chop_normal, (grid_xz.yx * vec2(-1.0, 1.0) - drift * 0.7) / (chop_size * 0.61)).rgb * 2.0 - 1.0;
			normal.xz += (a.xy + b.xy) * 0.5 * chop_strength * chop_fade;
		}
	}
	normal = normalize(normal);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);

	// Crests: high water is lit through, so lighter and greener.
	float max_height = max(dot(wave_amplitude, vec4(1.0)), 0.0001);
	float crest = clamp(wave_height / max_height * 0.5 + 0.5, 0.0, 1.0);
	vec3 color = mix(deep_color, crest_color, crest * crest * crest_tint);

	// Foam on the sharpest crests (sharp as a share of the sharpest the waves can line up to),
	// broken up by the chop texture, and gone far away.
	float sharpest = dot(wave_steepness * wave_amplitude * vec4(wave_0.z, wave_1.z, wave_2.z, wave_3.z), vec4(1.0));
	float sharp_share = sharp / max(sharpest, 0.0001);
	float breakup = chop_enabled ? smoothstep(0.4, 0.6, texture(chop_normal, grid_xz / (chop_size * 0.37)).r) : 1.0;
	float foam = foam_amount * smoothstep(foam_start, foam_full, sharp_share) * breakup * (1.0 - smoothstep(chop_fade_start, chop_fade_end * 2.0, d));
	color = mix(color, foam_color, foam);

	ALBEDO = color;
	ROUGHNESS = mix(mix(roughness, far_roughness, smoothstep(0.0, far_roughness_distance, d)), 0.7, foam);
	SPECULAR = 0.5;
}
