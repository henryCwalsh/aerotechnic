shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// The hole a bullet leaves in a wall: a deep hole in a chipped crater, with
// cracks and dust around it. Light falls into it, so it looks sunk into the wall.

instance uniform float strength = 1.0;
instance uniform float seed = 0.0;

const float HOLE = 0.15;
const float DEEP = 0.20;  // Of the hole, for looking into it from the side.

float hash(vec2 at) {
	at = fract(at * vec2(127.1, 311.7) + seed * 0.137);
	at += dot(at, at + 34.23);
	return fract(at.x * at.y);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = fract(at);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), part.x), mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), part.x), part.y);
}

// How far out this is, with a broken edge instead of a round one.
float ragged(vec2 at, float amount) {
	float chips = noise(at * 3.5 + 7.0) * 0.6 + noise(at * 9.0 + 19.0) * 0.28 + noise(at * 22.0) * 0.12;
	return length(at) + amount * (chips - 0.5);
}

float hole(vec2 at) {
	return ragged(at, 0.10);
}

// 0 is the wall, below that is chipped out.
float height(vec2 at) {
	float far = ragged(at, 0.55);
	float bowl = 1.0 - smoothstep(HOLE, 0.52, far);
	float flakes = noise(at * 7.0 + 3.0) * 0.75 + noise(at * 18.0) * 0.25;
	return -bowl * (0.16 + 0.16 * flakes) + 0.035 * (1.0 - smoothstep(0.0, 0.09, abs(far - 0.55)));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	const float STEP = 0.02;
	float here = height(at);
	float right = height(at + vec2(STEP, 0.0)) - here;
	float down = height(at + vec2(0.0, STEP)) - here;
	vec3 straight = NORMAL;
	NORMAL = normalize(straight - (TANGENT * right - BINORMAL * down) / STEP * 0.9);

	// The bottom of the hole moves aside when you look at it from the side.
	vec2 side = vec2(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) / max(dot(VIEW, straight), 0.25);
	float mouth = 1.0 - smoothstep(HOLE - 0.02, HOLE + 0.02, hole(at));
	float bottom = 1.0 - smoothstep(HOLE - 0.05, HOLE + 0.02, hole(at - side * DEEP));

	float far = ragged(at, 0.55);
	float crater = 1.0 - smoothstep(0.48, 0.56, far);
	float dust = (1.0 - smoothstep(0.3, 1.0, length(at) + 0.25 * (noise(at * 4.0) - 0.5)));
	// A few thin cracks, each with its own length.
	float turn = atan(at.y, at.x) / TAU * 7.0 + (noise(at * 3.0) - 0.5) * 0.35 + (noise(at * 14.0) - 0.5) * 0.12 + hash(vec2(3.0, 1.0));
	float id = floor(turn + 0.5);
	float reach = 0.45 + 0.5 * hash(vec2(mod(id, 7.0), 5.0));
	float crack = 1.0 - smoothstep(0.003, 0.012, abs(turn - id) * TAU / 7.0 * length(at));
	crack *= step(0.45, hash(vec2(mod(id, 7.0), 11.0))) * (1.0 - smoothstep(reach - 0.25, reach, length(at)));

	float grain = noise(at * 26.0);
	vec3 chipped = vec3(0.46, 0.44, 0.41) * (0.85 + 0.3 * grain) * mix(0.55, 1.0, smoothstep(HOLE, 0.42, far));
	vec3 color = mix(vec3(0.10, 0.095, 0.09), chipped, crater);
	color = mix(color, vec3(0.03), crack * 0.85);
	color = mix(color, mix(vec3(0.13, 0.12, 0.11), vec3(0.004), bottom), mouth);
	ALBEDO = color;
	AO = 1.0 - 0.9 * mouth;
	AO_LIGHT_AFFECT = 1.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = max(max(crater * 0.94, mouth), max(dust * dust * 0.38, crack * 0.6)) * strength;
}
