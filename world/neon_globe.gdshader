shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The globe of light in world/neon_traffic.gd: a net of lines that turns, with land on it.

uniform vec3 color : source_color = vec3(0.25, 1.0, 0.6);
uniform vec3 land : source_color = vec3(0.2, 0.75, 1.0);
uniform float strength = 0.5;
uniform bool flat_ring = false;

float line(float x, float wide) {
	float soft = fwidth(x);
	float away = abs(fract(x - 0.5) - 0.5);
	return 1.0 - smoothstep(wide, wide + soft, away);
}

void fragment() {
	float scan = 0.82 + 0.18 * sin(UV.y * 220.0 - TIME * 2.0);
	if (flat_ring) {
		float dash = step(0.25, fract(UV.x * 24.0 + TIME * 0.06));
		ALBEDO = color * strength * (0.25 + 0.75 * dash) * (0.4 + line(UV.y * 3.0, 0.08));
	} else {
		vec2 spot = vec2(UV.x + TIME * 0.012, UV.y);
		float net = max(line(spot.x * 24.0, 0.035), line(spot.y * 12.0, 0.035));
		vec2 w = spot * vec2(TAU, PI);
		float shape = sin(w.x * 2.0 + sin(w.y * 3.0) * 1.3) * 0.5 + sin(w.x * 5.0 + w.y * 4.0) * 0.28 + sin(w.y * 7.0 - w.x * 3.0) * 0.24;
		float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
		ALBEDO = (color * (net * 0.55 + edge * 0.7) + land * smoothstep(0.25, 0.35, shape) * 0.45) * strength * scan;
	}
}
