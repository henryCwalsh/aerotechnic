shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
// An explosion: burning gas that breaks up into dark smoke.

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;

varying vec3 place;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	place = normalize(VERTEX);
}

void fragment() {
	vec3 at = place * 2.6 + vec3(seed, -age * 1.4, seed * 0.7);
	float rough = noise(at) * 0.55 + noise(at * 2.3) * 0.3 + noise(at * 5.1) * 0.15;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = clamp(rough * 1.5 + facing * 0.35 - age * 1.25, 0.0, 1.0);
	vec3 fire = mix(vec3(0.10, 0.08, 0.075), vec3(0.95, 0.30, 0.05), smoothstep(0.08, 0.40, heat));
	fire = mix(fire, vec3(1.0, 0.86, 0.50), smoothstep(0.40, 0.85, heat));
	ALBEDO = fire * mix(1.0, 1.4, heat);
	float torn = smoothstep(age * 1.05 - 0.12, age * 1.05 + 0.18, rough + 0.12);
	ALPHA = torn * smoothstep(0.0, 0.45, facing) * (1.0 - smoothstep(0.55, 1.0, age)) * 0.9;
}
