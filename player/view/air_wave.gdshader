shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A ring of pressed air, like glass: it bends what is behind it and has a thin
// pale edge. No glow.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
instance uniform float age = 0.0;  // 0 to 1.
instance uniform float strength = 1.0;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float far = length(at);
	float front = 0.25 + 0.68 * (1.0 - pow(1.0 - age, 2.2));
	float wide = 0.05 + 0.16 * age;
	float ring = smoothstep(front - wide, front, far) * smoothstep(front + 0.035, front, far);
	float left = strength * (1.0 - age) * (1.0 - age);
	vec2 out_way = far > 0.001 ? at / far : vec2(0.0);
	vec3 way = normalize(TANGENT * out_way.x - BINORMAL * out_way.y);
	vec2 bend = way.xy * vec2(1.0, -1.0) * ring * left * 0.035;
	ALBEDO = mix(texture(screen, SCREEN_UV - bend).rgb, vec3(0.93, 0.95, 0.97), ring * left * 0.42);
	ALPHA = smoothstep(0.0, 0.25, ring) * smoothstep(0.0, 0.1, left);
}
