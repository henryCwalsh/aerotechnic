shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Light of the streets in the air over them: brightest near the foot of a sheet
// (UV.y 1), gone at its top and its two ends. Colour by corner. See glow() in art/maps/neon_skyline.py.

uniform float strength = 0.2;

void fragment() {
	// Gone at the very foot as well, or the ground would show a line where a sheet stands.
	float up = smoothstep(0.0, 0.92, UV.y) * sqrt(smoothstep(1.0, 0.86, UV.y));
	float ends = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	// A little noise, or the soft slope shows as steps.
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	ALBEDO = max(COLOR.rgb * strength * up * up * ends + grain * 0.002 * up, vec3(0.0));
}
