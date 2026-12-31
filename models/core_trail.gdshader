shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// The ribbon behind a flying core. UV.x is how old it is, UV.y goes across.

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
instance uniform float strength : instance_index(1) = 1.0;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float left = clamp(1.0 - UV.x, 0.0, 1.0);
	float body = (1.0 - smoothstep(0.1, 1.0, across)) * left * left * 0.75;
	float line = (1.0 - smoothstep(0.0, 0.30, across)) * pow(left, 1.4);
	float glow = (body + line * 0.6) * strength;
	ALBEDO = mix(tint, vec3(1.0), 0.65 * line * left) * glow * 1.9;
	ALPHA = clamp(glow * 0.9, 0.0, 1.0);
}
