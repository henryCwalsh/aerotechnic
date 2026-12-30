shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// A shockwave that runs outwards along the floor.

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;
instance uniform float strength = 1.0;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float ragged = 0.018 * sin(turn * 9.0 + seed) + 0.012 * sin(turn * 23.0 + seed * 3.0);
	float front = 0.95 * (1.0 - pow(1.0 - age, 2.6)) + ragged * age;
	float behind = front - far;
	float edge = smoothstep(-0.012, 0.004, behind) * smoothstep(0.07 + 0.06 * age, 0.0, behind);
	float dust = smoothstep(0.0, 0.03, behind) * smoothstep(0.45, 0.0, behind);
	dust *= 0.6 + 0.4 * sin(turn * 31.0 + far * 14.0 + seed * 5.0);
	ALBEDO = mix(vec3(0.70, 0.69, 0.66), vec3(1.0, 0.97, 0.90), edge);
	ALPHA = clamp(edge * 0.9 + dust * 0.45, 0.0, 1.0) * strength * smoothstep(1.0, 0.55, age);
}
