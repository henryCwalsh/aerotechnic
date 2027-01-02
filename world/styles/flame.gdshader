shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, blend_add, depth_draw_never, fog_disabled;
// A small fire on crossed cards. UV runs from the foot (1) to the tip (0).

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 hot : source_color = vec3(1.0, 0.8, 0.4);
uniform vec3 cool : source_color = vec3(1.0, 0.25, 0.04);

varying float other;

void vertex() {
	other = fract((MODEL_MATRIX * vec4(VERTEX, 1.0)).x * 0.07);
}

void fragment() {
	float up = 1.0 - UV.y;
	float wave = texture(grain, vec2(UV.x * 0.16 + other, UV.y * 0.16 + TIME * 0.28)).g - 0.5;
	float side = abs(UV.x - 0.5 + wave * up * 0.9) * 2.0;
	float body = 1.0 - smoothstep(0.0, mix(0.85, 0.12, up), side + up * 0.15);
	body *= smoothstep(1.0, 0.55, up + wave * 0.9) * smoothstep(0.0, 0.08, up);
	ALBEDO = mix(cool, hot, clamp(body * 1.5 - up * 0.5, 0.0, 1.0)) * body * 1.5;
}
