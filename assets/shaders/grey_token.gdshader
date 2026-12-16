shader_type canvas_item;

// The progress overlay's Zurd Augment tokens while an augment runs (plan 2026-12-15-first-zurd-augments):
// drawn desaturated and a little darker, since none can be used until it ends.

uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float brightness : hint_range(0.0, 1.0) = 0.7;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float grey = dot(picture.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(picture.rgb, vec3(grey), amount) * mix(1.0, brightness, amount), picture.a);
}
