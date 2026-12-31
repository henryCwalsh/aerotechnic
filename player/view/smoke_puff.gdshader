shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// A piece of ash that falls to dust: a soft puff and a few crumbs that hop
// away, all on one square that faces the camera.

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 47453.5453);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec3 corner = middle + vec3(VERTEX.xy * size, 0.0);
	// Drawn a little closer, at the same spot on the screen, so that the floor
	// does not cut it off.
	VERTEX = corner * (1.0 - min(size * 0.5 / max(length(middle), 0.01), 0.5));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	at.y = -at.y;
	float out_fast = 1.0 - pow(1.0 - age, 3.0);
	// Three round lumps that roll apart.
	float cloud = 0.0;
	float light = 0.0;
	for (int i = 0; i < 3; i++) {
		float id = float(i);
		vec2 middle = vec2((id - 1.0) * 0.42 + 0.2 * (hash(id) - 0.5), 0.10 + 0.22 * hash(id + 5.0)) * out_fast;
		float wide = (0.16 + 0.24 * hash(id + 9.0) + 0.10) * (0.35 + 0.65 * out_fast);
		vec2 off = (at - middle) / wide;
		float lump = smoothstep(1.0, 0.45 - 0.35 * age, length(off));
		light = mix(light, 0.5 + 0.5 * off.y, lump);
		cloud = max(cloud, lump);
	}
	cloud *= 0.75 * (1.0 - smoothstep(0.25, 1.0, age));
	float crumbs = 0.0;
	for (int i = 0; i < 5; i++) {
		float id = float(i) + 20.0;
		float side = (float(i) - 2.0) * 0.36 + 0.3 * (hash(id) - 0.5);
		float up = 1.5 + 1.6 * hash(id + 7.0);
		vec2 spot = vec2(side * out_fast, max(up * age - 4.2 * age * age, -0.08));
		crumbs = max(crumbs, 1.0 - smoothstep(0.025, 0.055, length(at - spot)));
	}
	crumbs *= 1.0 - smoothstep(0.7, 1.0, age);
	ALBEDO = mix(mix(vec3(0.42, 0.42, 0.44), vec3(0.80, 0.80, 0.81), light), vec3(0.20, 0.20, 0.21), crumbs);
	ALPHA = clamp(max(cloud, crumbs), 0.0, 1.0);
}
