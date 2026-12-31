shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Marks the place of the core on the floor: a small aim with one ring that
// closes in on it or runs away from it. Lies on a square that reaches SIZE metres.

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
instance uniform float strength : instance_index(1) = 1.0;
// Of the moving ring, in metres.
instance uniform float ring : instance_index(2) = 2.0;
instance uniform float ring_strength : instance_index(3) = 1.0;

const float SIZE = 5.0;
const float AIM = 0.55;

float line(float far, float at, float thick) {
	float blur = max(fwidth(far), 0.004);
	return 1.0 - smoothstep(thick, thick + blur * 1.5, abs(far - at));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0 * SIZE;
	float far = length(at);
	float turn = atan(at.y, at.x) / TAU;
	float aim = line(far, AIM, 0.022);
	// Four marks that turn slowly around the aim.
	float quarter = abs(fract(turn * 4.0 + TIME * 0.12) - 0.5);
	aim += line(far, AIM + 0.13, 0.05) * smoothstep(0.42, 0.44, quarter);
	float moving = line(far, ring, 0.035);
	moving *= 0.55 + 0.45 * smoothstep(0.08, 0.10, abs(fract(turn * 12.0 - TIME * 0.25) - 0.5));
	float inside = smoothstep(ring - 0.9, ring, far) * step(far, ring) * 0.22;
	float pool = exp(-far * far * 3.2) * 0.42;
	float glow = (min(aim, 1.0) * 0.8 + pool + (moving + inside) * ring_strength) * strength;
	glow *= smoothstep(SIZE, SIZE * 0.95, far);
	ALBEDO = mix(tint, vec3(1.0), 0.25 * min(aim + moving, 1.0)) * glow * 1.2;
	ALPHA = clamp(glow * 0.75, 0.0, 1.0);
}
