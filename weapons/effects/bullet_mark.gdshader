shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// The hole a bullet leaves in a wall.

instance uniform float strength = 1.0;

void fragment() {
	float far = length(UV - 0.5) * 2.0;
	float hole = 1.0 - smoothstep(0.25, 0.42, far);
	float soot = 1.0 - smoothstep(0.2, 1.0, far);
	ALBEDO = vec3(0.06);
	ALPHA = clamp(hole * 0.85 + soot * soot * 0.45, 0.0, 1.0) * strength;
}
