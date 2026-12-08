shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Look of an object fused into a sculpture mass that isn't a cloud yet (Sculpture-Mass Design Doc
// §4.4, §4.9). Opaque, so a fused object stays as solid as a loose one and casts shadows.
// Each mass has its own copy of this material and sets cloud_amount to its cloud progress (0..1):
// the object's colour drains toward its own grey and washes toward cloud_color, evenly from the
// first fuse, leaving a hint of its colour just before the cloud (plan 2026-12-08-colour-drain), and
// it turns a little toward matte. Grown loose objects wear their own copy too (parts / threshold).
// At 100% the mass swaps to sculpture_cloud.gdshader, so becoming a cloud is a jump, not the end of
// a fade.
// base_* are per object (instance uniforms copied from its original material), so one material
// serves every object in the mass.
// flash_amount: the blink when a Zurd eats an object (red) or two masses merge.

instance uniform vec4 base_tint : source_color = vec4(1.0);
instance uniform float base_roughness = 1.0;
instance uniform float base_metallic = 0.0;

group_uniforms cloud_blend;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cloud_color : source_color = vec4(1.0);
// How far the object's colour has drained toward its own grey (its brightness) just before its mass
// becomes a cloud. Below 1 a hint of colour is left.
uniform float max_drain : hint_range(0.0, 1.0) = 0.8;
// How far toward cloud_color an object has moved just before its mass becomes a cloud.
uniform float max_whiten : hint_range(0.0, 1.0) = 0.5;
// How far toward fully matte (rough, not metallic) it has moved by then.
uniform float max_soften : hint_range(0.0, 1.0) = 0.3;
// 1 changes evenly with progress; higher keeps objects looking like themselves for longer and saves
// the change for the last stretch.
uniform float blend_curve : hint_range(0.5, 4.0) = 1.0;

group_uniforms flash;
uniform vec4 flash_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float blend = pow(clamp(cloud_amount, 0.0, 1.0), blend_curve);
	// Matches the original StandardMaterial3D: vertex colour (taken as linear) times albedo colour.
	// Drained first, then whitened, so it ends a pale, faintly tinted version of itself (SculptureMass
	// .get_drained_color is the same sum, for tests).
	vec3 own = COLOR.rgb * base_tint.rgb;
	float grey = dot(own, vec3(0.299, 0.587, 0.114));
	vec3 drained = mix(own, vec3(grey), blend * max_drain);
	vec3 albedo = mix(drained, cloud_color.rgb, blend * max_whiten);

	ALBEDO = mix(albedo, flash_color.rgb, flash_amount * 0.5);
	ROUGHNESS = mix(base_roughness, 1.0, blend * max_soften);
	METALLIC = mix(base_metallic, 0.0, blend * max_soften);
	EMISSION = flash_color.rgb * flash_amount;
}
