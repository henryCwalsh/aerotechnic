shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled, specular_disabled;
// A little heap of ash. The mesh is half a ball, pressed into a lumpy cone here.

instance uniform float seed = 0.0;
instance uniform float strength = 1.0;

varying vec3 spot;

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

void vertex() {
	float far = length(VERTEX.xz);
	float around = atan(VERTEX.z, VERTEX.x);
	float lump = 0.12 * sin(around * 3.0 + seed) + 0.08 * sin(around * 5.0 - seed * 2.0);
	VERTEX.y = pow(max(1.0 - far, 0.0), 1.2) * (1.0 + lump * 2.0);
	VERTEX.xz *= 1.0 + lump;
	spot = VERTEX;
}

void fragment() {
	// Flat faces, so it reads as crumbs.
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL *= sign(dot(NORMAL, VIEW));
	float grain = hash(floor(spot.xz * 5.0));
	ALBEDO = mix(vec3(0.20, 0.20, 0.21), vec3(0.50, 0.49, 0.48), grain * 0.5 + 0.5 * spot.y);
	ROUGHNESS = 1.0;
	ALPHA = strength;
}
