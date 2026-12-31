// Shared by the core and the hoops.

// Whole numbers, so that neighbours always agree on the corner they share.
float random(vec3 cell) {
	uvec3 n = uvec3(ivec3(cell)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint mixed = (n.x ^ n.y ^ n.z) * 1597334673u;
	mixed = (mixed ^ (mixed >> 15u)) * 2246822519u;
	return float(mixed >> 8u) / 16777216.0;
}

// Smooth noise from 0 to 1.
float soft(vec3 p) {
	p = mat3(vec3(0.0, 0.8, 0.6), vec3(-0.8, 0.36, -0.48), vec3(-0.6, -0.48, 0.64)) * p;
	vec3 cell = floor(p);
	vec3 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	cell += 300.0;
	vec4 low = vec4(random(cell), random(cell + vec3(1, 0, 0)), random(cell + vec3(0, 1, 0)), random(cell + vec3(1, 1, 0)));
	cell.z += 1.0;
	vec4 high = vec4(random(cell), random(cell + vec3(1, 0, 0)), random(cell + vec3(0, 1, 0)), random(cell + vec3(1, 1, 0)));
	vec4 four = mix(low, high, f.z);
	vec2 two = mix(four.xz, four.yw, f.x);
	return mix(two.x, two.y, f.y);
}

// The slow heartbeat of the core, from 0 to 1.
float heartbeat(float time) {
	float beat = fract(time * 0.85);
	return exp(-beat * 5.0) + 0.55 * exp(-fract(beat - 0.22) * 7.0);
}
