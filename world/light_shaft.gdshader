shader_type spatial;
// Sunlight in dusty air, on a few faces beside each other that lie along the light.
// It only adds a little, the same on every quality setting. See draw_shafts() in
// art/maps/thornwick.py.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 0.05;

void fragment() {
	// Nothing when seen from the edge or from inside, or the single faces show.
	float facing = smoothstep(0.15, 0.7, abs(dot(normalize(NORMAL), VIEW)));
	ALBEDO = tint * strength * COLOR.r * facing * smoothstep(0.5, 3.0, -VERTEX.z);
}
