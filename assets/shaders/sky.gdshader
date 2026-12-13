shader_type sky;

// The worlds' sky (Lighting Design Doc §3): cloudless, so the players' clouds are the only ones; a
// daytime blue from a paler horizon to a deeper zenith (sky_gradient.gdshaderinc); and a sun disc
// drawn where the world's first DirectionalLight3D shines from, so turning the light moves the
// disc with it. The disc has its own size here rather than using the light's angular distance,
// which would also turn on soft shadows (costly). Nothing here uses TIME, so Godot redraws the
// sky's ambient and reflection maps only when a setting changes.
// The sky canopy copies the four gradient uniforms and sky_energy from this material (SkyCanopy),
// so their names are part of that contract.

#include "res://assets/shaders/sky_gradient.gdshaderinc"

group_uniforms gradient;
uniform vec4 zenith_color : source_color = vec4(0.08, 0.28, 0.85, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.6, 0.77, 0.96, 1.0);
// Straight down, below the horizon: a little darker and greyer than the horizon.
uniform vec4 ground_color : source_color = vec4(0.48, 0.57, 0.68, 1.0);
// Below 1 the blue deepens sooner above the horizon; above 1, later.
uniform float zenith_curve : hint_range(0.1, 4.0) = 0.6;
// The whole gradient's brightness.
uniform float sky_energy : hint_range(0.0, 4.0) = 1.0;

group_uniforms sun;
uniform vec4 sun_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
// The disc's radius, and how far past it its edge fades out, in degrees.
uniform float sun_size_degrees : hint_range(0.05, 10.0) = 1.2;
uniform float sun_edge_degrees : hint_range(0.0, 10.0) = 0.4;
// The disc's brightness: keep it under the environment's glow threshold, so the sun doesn't glow.
uniform float sun_energy : hint_range(0.0, 20.0) = 3.0;
// A soft glow in the sky around the sun: how far it reaches (degrees) and how strong it is.
uniform float halo_size_degrees : hint_range(0.0, 90.0) = 20.0;
uniform float halo_strength : hint_range(0.0, 2.0) = 0.25;

void sky() {
	vec3 color = sky_gradient(EYEDIR, horizon_color.rgb, zenith_color.rgb, ground_color.rgb, zenith_curve) * sky_energy;
	if (LIGHT0_ENABLED) {
		float angle = degrees(acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0)));
		float disc = 1.0 - smoothstep(sun_size_degrees, sun_size_degrees + max(sun_edge_degrees, 0.001), angle);
		float halo = halo_size_degrees > 0.0 ? exp(-angle / (halo_size_degrees * 0.35)) : 0.0;
		color += sun_color.rgb * (disc * sun_energy + halo * halo_strength);
	}
	COLOR = color;
}
