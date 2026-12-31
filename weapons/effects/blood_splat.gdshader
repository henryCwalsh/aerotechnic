shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// Blood where it landed. The square is as long as the angle stretched it, and
// +X is the way it was flying, so the small drops lie on that side. It is thick
// and wet: the edge is round and catches the light.

instance uniform float strength = 1.0;
instance uniform float seed = 0.0;
instance uniform float grown = 1.0;  // 0 just landed, 1 all there.
instance uniform vec2 down = vec2(0.0);  // Which way it runs on a wall.

const int FINGERS = 11;

float hash(float n) {
	return fract(sin(n * 45.164 + seed * 3.77) * 43758.5453);
}

// A body with fingers, a drop thrown off beyond most of them, and all of it
// melting together. 1 is the edge, more is inside.
float thickness(vec2 at) {
	vec2 middle = vec2(-0.32, 0.0);
	vec2 off = at - middle;
	float far = max(length(off), 0.001);
	vec2 way = off / far;
	float out_to = 0.15;
	float all = 0.0;
	for (int i = 0; i < FINGERS; i++) {
		float n = float(i);
		float turn = (n + 0.8 * hash(n)) / float(FINGERS) * TAU;
		vec2 finger = vec2(cos(turn), sin(turn));
		float ahead = 0.5 + 0.5 * finger.x;  // Longer the way it was flying.
		float reach = mix(0.05, 0.16 + 0.34 * ahead * ahead, hash(n + 30.0));
		out_to += reach * pow(max(dot(way, finger), 0.0), mix(18.0, 60.0, hash(n + 60.0))) * mix(0.3, 1.0, grown);
		for (int k = 0; k < 2; k++) {
			float m = n + 100.0 + 50.0 * float(k);
			float size = mix(0.012, 0.045, hash(m) * hash(m + 7.0)) * (1.0 + 0.5 * ahead);
			float gone = (0.24 + reach * 1.1 + (0.12 + 0.5 * ahead) * hash(m + 13.0)) * mix(0.5, 1.0, grown);
			vec2 there = off - finger * min(gone, 0.62 + 0.62 * ahead) - vec2(-finger.y, finger.x) * (hash(m + 21.0) - 0.5) * 0.12;
			all += size * size / max(dot(there, there), 0.0003);
		}
	}
	all += out_to * out_to / (far * far);
	for (int i = 0; i < 2; i++) {
		float n = float(i) + 80.0;
		vec2 from = middle + vec2(down.y, -down.x) * (float(i) - 0.5 + 0.4 * (hash(n) - 0.5)) * 0.24;
		float run = mix(0.25, 0.60, hash(n + 3.0)) * max(0.0, grown * 1.6 - 0.6) * length(down);
		float part = clamp(dot(at - from, down), 0.0, run);
		vec2 there = at - from - down * part;
		float size = 0.024 + 0.018 * smoothstep(0.7, 1.0, part / max(run, 0.001));
		all += size * size / max(dot(there, there), 0.0003) * step(0.01, run);
	}
	return all;
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	const float STEP = 0.012;
	float here = thickness(at);
	float soft = max(fwidth(here), 0.02);
	// Steep at the edge and flat in the middle.
	float high = sqrt(clamp(here - 0.9, 0.0, 0.8));
	float right = sqrt(clamp(thickness(at + vec2(STEP, 0.0)) - 0.9, 0.0, 0.8)) - high;
	float below = sqrt(clamp(thickness(at + vec2(0.0, STEP)) - 0.9, 0.0, 0.8)) - high;
	vec2 slope = clamp(vec2(right, below) / STEP * 0.05, vec2(-0.8), vec2(0.8));
	NORMAL = normalize(NORMAL - TANGENT * slope.x + BINORMAL * slope.y);
	ALBEDO = mix(vec3(0.44, 0.010, 0.014), vec3(0.27, 0.004, 0.008), smoothstep(1.1, 1.9, here));
	ROUGHNESS = 0.42;
	SPECULAR = 0.3;
	ALPHA = smoothstep(1.0 - soft * 0.5, 1.0 + soft * 0.5, here) * 0.97 * strength;
}
