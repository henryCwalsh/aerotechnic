shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// The low, see-through wall around the hill. Fades out towards the top.

uniform vec3 color : source_color = vec3(1.0);
uniform float strength = 0.5;

void fragment() {
	// The side of a cylinder only uses the upper half of the map.
	float up = clamp(1.0 - UV.y * 2.0, 0.0, 1.0);
	float bands = 0.75 + 0.25 * smoothstep(0.45, 0.55, abs(fract(up * 5.0 - TIME * 0.35) - 0.5) * 2.0);
	ALBEDO = color;
	ALPHA = strength * (pow(1.0 - up, 2.2) * bands + smoothstep(0.03, 0.0, up) * 0.6);
}
