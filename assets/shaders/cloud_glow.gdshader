shader_type canvas_item;

// The halo on the progress overlay's selected cloud (plan 2026-12-08-form-fitting-halo): a soft glow
// that hugs the cloud's outline. Put on the slot showing the cloud, it draws the slot's picture as it
// is and, where the picture is see-through but the cloud is near, the halo colour, fading with the
// distance to the cloud.

uniform vec4 color : source_color = vec4(1.0);
// How far the glow reaches from the cloud's edge, in pixels of the picture.
uniform float width : hint_range(0.0, 64.0) = 14.0;

const int ANGLES = 16;
const int RINGS = 4;

void fragment() {
	vec4 cloud = texture(TEXTURE, UV);
	float glow = 0.0;
	if (width > 0.0) {
		for (int ring = 1; ring <= RINGS; ring++) {
			float reach = float(ring) / float(RINGS);
			// Nearer taps count for more: brightest at the cloud's edge, nothing at the glow's reach.
			float strength = pow(1.0 - reach + 1.0 / float(RINGS), 1.6);
			for (int i = 0; i < ANGLES; i++) {
				float angle = (float(i) + 0.5 * float(ring % 2)) * TAU / float(ANGLES);
				vec2 offset = vec2(cos(angle), sin(angle)) * reach * width * TEXTURE_PIXEL_SIZE;
				glow = max(glow, texture(TEXTURE, UV + offset).a * strength);
			}
		}
		glow = clamp(glow, 0.0, 1.0) * color.a;
	}
	float alpha = cloud.a + glow * (1.0 - cloud.a);
	vec3 rgb = (cloud.rgb * cloud.a + color.rgb * glow * (1.0 - cloud.a)) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha);
}
