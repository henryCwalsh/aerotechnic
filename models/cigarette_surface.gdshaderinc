// Shared by the cigarette materials. They paint by where a point is on the
// model, in millimetres, so no textures or UVs are needed.

uniform float z_clip : hint_range(0.01, 1.0) = 0.3;

varying vec3 place;

// Whole numbers, so that neighbours always agree on the corner they share.
float random(vec3 cell) {
	uvec3 n = uvec3(ivec3(cell)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint mixed = (n.x ^ n.y ^ n.z) * 1597334673u;
	mixed = (mixed ^ (mixed >> 15u)) * 2246822519u;
	return float(mixed >> 8u) / 16777216.0;
}

// Smooth noise from 0 to 1.
float soft(vec3 p) {
	// Turned, so that the grid of the noise does not show.
	p = mat3(vec3(0.0, 0.8, 0.6), vec3(-0.8, 0.36, -0.48), vec3(-0.6, -0.48, 0.64)) * p;
	vec3 cell = floor(p);
	vec3 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	cell += 200.0;
	vec4 low = vec4(random(cell), random(cell + vec3(1, 0, 0)), random(cell + vec3(0, 1, 0)), random(cell + vec3(1, 1, 0)));
	cell.z += 1.0;
	vec4 high = vec4(random(cell), random(cell + vec3(1, 0, 0)), random(cell + vec3(0, 1, 0)), random(cell + vec3(1, 1, 0)));
	vec4 four = mix(low, high, f.z);
	vec2 two = mix(four.xz, four.yw, f.x);
	return mix(two.x, two.y, f.y);
}

float layered(vec3 p) {
	return soft(p) * 0.55 + soft(p * 2.3 + 7.0) * 0.29 + soft(p * 5.1 + 3.0) * 0.16;
}

// 1 on the cracks between patches, 0 inside them.
float cracks(vec3 p, float width) {
	vec3 cell = floor(p);
	float first = 9.0;
	float second = 9.0;
	for (int i = 0; i < 27; i++) {
		vec3 near = cell + vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0;
		vec3 seed = near + 200.0;
		vec3 away = near + vec3(random(seed), random(seed + 51.0), random(seed + 97.0)) - p;
		float far = dot(away, away);
		if (far < first) {
			second = first;
			first = far;
		} else {
			second = min(second, far);
		}
	}
	return 1.0 - smoothstep(0.0, width, sqrt(second) - sqrt(first));
}

// Turns a normal by a height in metres, given here and one pixel to each side.
vec3 bumped(vec3 n, vec3 position, float here, float right, float up) {
	vec3 across = dFdx(position);
	vec3 along = dFdy(position);
	vec3 r1 = cross(along, n);
	vec3 r2 = cross(n, across);
	float size = dot(across, r1);
	return normalize(abs(size) * n - sign(size) * ((right - here) * r1 + (up - here) * r2));
}
