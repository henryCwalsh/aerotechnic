shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// A ring of energy that runs outwards on a flat square.
#include "core_noise.gdshaderinc"

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
instance uniform float age : instance_index(1) = 0.0;  // 0 to 1.
instance uniform float seed : instance_index(2) = 0.0;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float far = length(at);
	vec2 way = at / max(far, 0.001);
	float ragged = soft(vec3(way * 3.5, seed + age * 1.5)) - 0.5;
	float front = 0.95 * (1.0 - pow(1.0 - age, 2.4)) * (1.0 + 0.07 * ragged);
	float behind = front - far;
	float edge = smoothstep(-0.012, 0.004, behind) * smoothstep(0.05 + 0.09 * age, 0.0, behind);
	float wake = smoothstep(0.0, 0.02, behind) * smoothstep(0.5, 0.0, behind);
	float rays = soft(vec3(way * 9.0, seed + 4.0 + far * 1.2 - age * 2.0));
	wake *= smoothstep(0.35, 0.75, rays);
	float glow = (edge * 1.1 + wake * 0.45) * smoothstep(1.0, 0.45, age);
	ALBEDO = mix(tint, vec3(1.0), 0.35 * edge * (1.0 - age)) * glow * 1.15;
	ALPHA = clamp(glow * 0.85, 0.0, 1.0);
}
