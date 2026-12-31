shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_back, shadows_disabled;
// A thin bubble of energy that bursts outwards. Bright at its edge.
#include "core_noise.gdshaderinc"

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
instance uniform float age : instance_index(1) = 0.0;  // 0 to 1.
instance uniform float seed : instance_index(2) = 0.0;

varying vec3 place;

void vertex() {
	place = normalize(VERTEX);
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.5);
	float torn = soft(place * 4.0 + seed) * 0.6 + soft(place * 11.0 - seed) * 0.4;
	float whole = smoothstep(age * 0.95 - 0.12, age * 0.95 + 0.05, torn);
	float glow = (edge * 0.9 + 0.05) * whole * smoothstep(1.0, 0.3, age);
	ALBEDO = mix(tint, vec3(1.0), 0.2 * edge) * glow * 1.2;
	ALPHA = clamp(glow * 0.75, 0.0, 1.0);
}
