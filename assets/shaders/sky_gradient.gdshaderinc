// The sky's colour in a direction (Lighting Design Doc §3), shared by the sky itself (sky.gdshader)
// and anything that takes its colour from the sky behind it (the canopy over the mega trees,
// sky_canopy.gdshader), so the two always match. It holds no uniforms: each shader passes the
// colours in (the sky from its own uniforms, the canopy from instance uniforms SkyCanopy copies
// from the world's sky material).
// Above the horizon: the horizon colour, deepening to the zenith colour; curve below 1 deepens
// it sooner. Below the horizon: the horizon colour carrying on down, easing toward ground_color
// straight down, so the world's far edge never ends at a dark band.

vec3 sky_gradient(vec3 world_dir, vec3 horizon, vec3 zenith, vec3 ground, float curve) {
	vec3 dir = normalize(world_dir);
	if (dir.y >= 0.0) {
		return mix(horizon, zenith, pow(dir.y, max(curve, 0.01)));
	}
	return mix(horizon, ground, smoothstep(0.0, 1.0, -dir.y));
}
