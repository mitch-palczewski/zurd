shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Look of an object fused into a sculpture mass that isn't a cloud yet (Sculpture-Mass Design Doc
// §4.4, §4.9). Opaque, so a fused object stays as solid as a loose one and casts shadows.
// It keeps the object's own colour and surface all the way to the cloud: no fade (plan
// 2026-12-08-jiggle-colour-card; nearing a cloud shows as SculptureJiggle's jiggle instead). At 100%
// the mass swaps to sculpture_cloud.gdshader, so becoming a cloud is a jump.
// base_* are per object (instance uniforms copied from its original material), so one material
// serves every object in the mass.
// flash_amount: the blink when a Zurd eats an object (red) or two masses merge.
// chrome: Heavy Clouds (plan 2026-12-15-first-zurd-augments), per object: 0 its own look, 1 polished chrome.

instance uniform vec4 base_tint : source_color = vec4(1.0);
instance uniform float base_roughness = 1.0;
instance uniform float base_metallic = 0.0;
instance uniform float chrome = 0.0;
uniform vec4 chrome_color : source_color = vec4(0.86, 0.88, 0.92, 1.0);
uniform float chrome_roughness = 0.06;

group_uniforms flash;
uniform vec4 flash_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Matches the original StandardMaterial3D: vertex colour (taken as linear) times albedo colour.
	vec3 albedo = COLOR.rgb * base_tint.rgb;
	albedo = mix(albedo, chrome_color.rgb, chrome);
	ALBEDO = mix(albedo, flash_color.rgb, flash_amount * 0.5);
	ROUGHNESS = mix(base_roughness, chrome_roughness, chrome);
	METALLIC = mix(base_metallic, 1.0, chrome);
	EMISSION = flash_color.rgb * flash_amount;
}
