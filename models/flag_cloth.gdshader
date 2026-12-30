shader_type spatial;
render_mode cull_disabled;
// A banner that waves more the further it is from the pole.

uniform vec3 color : source_color = vec3(0.8, 0.3, 0.25);
uniform float wave = 0.10;
// How strongly it streams, higher while it is carried.
uniform float wind = 1.0;

float bend(float u, float v) {
	float t = TIME * (2.6 + 2.0 * wind);
	return wave * u * (sin(u * 6.5 - t + v * 0.9) + 0.35 * sin(u * 13.0 - t * 1.7 + v * 2.0));
}

void vertex() {
	float e = 0.02;
	float here = bend(UV.x, UV.y);
	VERTEX.z += here;
	VERTEX.y -= 0.10 * UV.x * UV.x / max(wind, 0.5);
	NORMAL = normalize(vec3(-(bend(UV.x + e, UV.y) - here) / e, -(bend(UV.x, UV.y + e) - here) / e, 1.0));
}

void fragment() {
	// A light stripe, a hem and a fine weave.
	float stripe = smoothstep(0.012, 0.0, abs(abs(UV.y - 0.5) - 0.16) - 0.022);
	float hem = 1.0 - 0.35 * step(0.955, max(UV.y, 1.0 - UV.y));
	float weave = 0.94 + 0.06 * sin(UV.x * 900.0) * sin(UV.y * 800.0);
	ALBEDO = mix(color, vec3(0.86), stripe * 0.75) * hem * weave;
	ROUGHNESS = 0.85;
	// Some light shines through.
	BACKLIGHT = color * 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
