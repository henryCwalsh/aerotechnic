shader_type spatial;
render_mode unshaded, blend_mix, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// The way ahead of a ball that flies by itself. UV.x is how many metres are left.

void fragment() {
	// Dashes of 1.4 m with gaps of 0.6 m, and the last bit is whole.
	float dash = UV.x < 0.5 ? 1.0 : step(fract(UV.x * 0.5), 0.7);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * dash;
}
