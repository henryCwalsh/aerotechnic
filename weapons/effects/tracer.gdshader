shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

instance uniform float strength = 1.0;

void fragment() {
	ALBEDO = vec3(1.0, 0.86, 0.55) * 1.15;
	ALPHA = strength;
}
