shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// A flash of burning gas: a hot middle with a few uneven spikes.

uniform float strength = 1.0;
uniform float turn = 0.0;

void vertex() {
	// Always faces the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float far = length(at);
	float angle = atan(at.y, at.x) + turn;
	float spikes = 0.42 + 0.30 * pow(abs(cos(angle * 2.5)), 6.0) + 0.16 * pow(abs(cos(angle * 1.5 + turn * 3.0)), 10.0);
	float body = 1.0 - smoothstep(0.0, spikes, far);
	float core = 1.0 - smoothstep(0.0, 0.22, far);
	// Mixed and not added, so it also shows in front of a bright wall.
	ALBEDO = mix(vec3(1.0, 0.50, 0.10), vec3(1.0, 0.93, 0.70), clamp(core * 1.4 + body * 0.35, 0.0, 1.0)) * 1.3;
	ALPHA = clamp(body * 1.7 + core, 0.0, 1.0) * strength;
}
