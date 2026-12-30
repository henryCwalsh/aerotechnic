shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Streaks of wind that spiral up around where someone was launched.

instance uniform float age = 0.0;
instance uniform float seed = 0.0;

float hash(float x) {
	return fract(sin(x * 91.7 + seed) * 4375.5);
}

void fragment() {
	// UV.x goes around, UV.y from the top down to the floor.
	float up = 1.0 - UV.y;
	float turned = fract(UV.x + up * 0.35 + age * 0.25) * 26.0;
	float lane = floor(turned);
	float across = abs(fract(turned) - 0.5) * 2.0;
	float head = age * (1.3 + 0.9 * hash(lane)) - 0.35 * hash(lane + 40.0);
	float behind = head - up;
	float streak = smoothstep(0.0, 0.03, behind) * smoothstep(0.55, 0.05, behind);
	streak *= smoothstep(0.7, 0.1, across) * step(0.35, hash(lane + 80.0));
	float dust = smoothstep(0.22, 0.0, up) * smoothstep(0.5, 0.0, age) * 0.5;
	ALBEDO = mix(vec3(0.86, 0.95, 1.0), vec3(0.80, 0.80, 0.78), dust);
	ALPHA = clamp(streak * 0.75 + dust, 0.0, 1.0) * smoothstep(1.0, 0.6, age) * smoothstep(1.0, 0.8, up);
}
