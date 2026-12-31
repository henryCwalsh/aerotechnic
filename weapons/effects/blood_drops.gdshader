shader_type spatial;
render_mode skip_vertex_transform, cull_back, shadows_disabled, specular_schlick_ggx;
// The drops of one hit. Every drop is a few faces of one mesh, and flies by
// itself: most go on with the bullet, which is -Z here, and a few come back out.

instance uniform float age = 0.0;  // In seconds.
instance uniform float life = 0.6;
instance uniform float seed = 0.0;
instance uniform float amount = 1.0;  // Share of the drops, and how far they fly.

float hash(float n) {
	return fract(sin(n * 78.233 + seed * 9.71) * 43758.5453);
}

void vertex() {
	float id = UV.x;
	float back = step(0.8, hash(id));
	float turn = hash(id + 100.0) * TAU;
	float wide = sqrt(hash(id + 200.0)) * mix(0.42, 0.9, back);
	float speed = mix(mix(2.0, 9.5, hash(id + 300.0)), 1.6, back) * mix(0.65, 1.1, amount);
	vec3 way = normalize(vec3(cos(turn) * wide, sin(turn) * wide + 0.12, mix(-1.0, 1.0, back)));
	vec3 flight = normalize(mat3(MODEL_MATRIX) * way) * speed;
	float slowed = (1.0 - exp(-2.2 * age)) / 2.2;  // The air stops them.
	vec3 place = MODEL_MATRIX[3].xyz + flight * slowed + vec3(0.0, -4.9 * age * age, 0.0);
	vec3 now = flight * exp(-2.2 * age) + vec3(0.0, -9.8 * age, 0.0);
	vec3 along = normalize(now);
	vec3 side = normalize(cross(along, abs(along.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, along);
	float size = mix(0.010, 0.030, pow(hash(id + 400.0), 2.5)) * step(hash(id + 500.0), amount);
	size *= smoothstep(0.0, 0.03, age + 0.01) * (1.0 - smoothstep(0.55, 1.0, age / life));
	float long = 1.0 + 0.32 * length(now);
	place += (side * VERTEX.x + up * VERTEX.y + along * VERTEX.z * long) * size;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (side * NORMAL.x + up * NORMAL.y + along * NORMAL.z / long));
}

void fragment() {
	ALBEDO = vec3(0.50, 0.012, 0.016);
	ROUGHNESS = 0.3;
	SPECULAR = 0.5;
}
