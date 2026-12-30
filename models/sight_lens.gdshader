shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Glass of the red dot sight. The dot sits infinitely far away along the
// barrel, like in a real one, so it shows where bullets go from any eye position.

uniform vec3 dot_color : source_color = vec3(1.0, 0.13, 0.07);
// Radians.
uniform float dot_size = 0.0030;
uniform vec4 tint : source_color = vec4(0.45, 0.70, 0.80, 0.05);
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;

varying vec3 way;

void vertex() {
	way = VERTEX - (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	vec2 off = way.xy / max(-way.z, 0.0001);
	float far = length(off);
	float soft = max(fwidth(far) * 0.6, 0.00001);
	float spot = way.z < 0.0 ? 1.0 - smoothstep(dot_size - soft, dot_size + soft, far) : 0.0;
	float glow = way.z < 0.0 ? 0.45 * exp(-far * far / (dot_size * dot_size * 4.0)) : 0.0;
	float lit = max(spot, glow);
	ALBEDO = mix(tint.rgb, dot_color * 1.6, step(0.02, lit));
	ALPHA = max(tint.a, lit);
}
