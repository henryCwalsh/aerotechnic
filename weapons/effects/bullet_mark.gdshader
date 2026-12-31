shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// The hole a bullet leaves in a wall, drawn simply: a chipped crater of a few
// flat faces around a deep dark hole, with a bright lip and short cracks. The
// look follows your eye into it, so it moves like a real hole as you walk by.

instance uniform float strength = 1.0;
instance uniform float seed = 0.0;

const int SIDES = 7;
const int STEPS = 20;
const float INNER = 0.40;  // Where the crater becomes the hole, as a share.
const float CRATER = 0.20;  // How deep each is. The square goes from -1 to 1.
const float SHAFT = 1.1;
const vec3 SUN = vec3(0.37, 0.86, 0.35);  // So it also has shape in the shade.

float hash(float n) {
	return fract(sin(n * 12.9898 + seed * 4.137) * 43758.5453);
}

// Which side of the crater this is on, and how far out: 1 is the edge.
vec3 face(vec2 at) {
	vec3 best = vec3(0.0, 1.0, -1.0);
	for (int i = 0; i < SIDES; i++) {
		float angle = (float(i) + 0.55 * hash(float(i))) / float(SIDES) * TAU + seed;
		vec2 way = vec2(cos(angle), sin(angle)) / mix(0.46, 0.58, hash(float(i) + 20.0));
		float far = dot(at, way);
		if (far > best.z) {
			best = vec3(way, far);
		}
	}
	return best;
}

float depth_at(float far) {
	return far < INNER ? SHAFT : CRATER * (1.0 - far) / (1.0 - INNER);
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	vec3 straight = NORMAL;
	vec3 edge = face(at);
	float soft = max(fwidth(edge.z), 0.001);
	float open = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, edge.z);

	// Follow the look into the hole until it meets something.
	vec2 side = vec2(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) / max(dot(VIEW, straight), 0.2);
	float deep = 0.0;
	float before = 0.0;
	for (int i = 1; i <= STEPS; i++) {
		float share = float(i) / float(STEPS);
		deep = SHAFT * share * share;
		if (deep >= depth_at(face(at - side * deep).z)) {
			break;
		}
		before = deep;
	}
	for (int i = 0; i < 5; i++) {
		float middle = (before + deep) * 0.5;
		if (middle >= depth_at(face(at - side * middle).z)) {
			deep = middle;
		} else {
			before = middle;
		}
	}
	vec3 hit = face(at - side * deep);
	float inside = smoothstep(CRATER * 1.02, CRATER * 1.3, deep);

	// The lip stands out a little and leans the other way.
	float lip = (1.0 - open) * (1.0 - smoothstep(1.13 - soft, 1.13 + soft, edge.z));
	vec2 slope = open > 0.5 ? hit.xy * CRATER / (1.0 - INNER) : -edge.xy * 0.28 * lip;
	vec3 facet = normalize(straight - TANGENT * slope.x + BINORMAL * slope.y);

	// Wedges that run out from the lip.
	float turn = atan(at.y, at.x) / TAU + 0.5;
	float crack = 0.0;
	for (int i = 0; i < 3; i++) {
		float where = (float(i) + 0.8 * hash(float(i) + 40.0)) / 3.0;
		float off = abs(fract(turn - where + 0.5) - 0.5) * TAU * length(at);
		float reach = mix(0.72, 0.98, hash(float(i) + 50.0));
		float wide = 0.05 * clamp((reach - length(at)) / 0.35, 0.0, 1.0);
		crack = max(crack, 1.0 - smoothstep(wide - soft * 0.4, wide + soft * 0.4, off + 0.004));
	}
	crack *= (1.0 - open) * (1.0 - lip);

	float lit = 0.72 + 0.36 * dot(facet, normalize((VIEW_MATRIX * vec4(SUN, 0.0)).xyz));
	vec3 color = vec3(0.47, 0.46, 0.45) * lit;
	color = mix(color, vec3(0.10, 0.10, 0.12) * (1.0 - smoothstep(CRATER, SHAFT * 0.75, deep)), inside);
	color = mix(vec3(0.62, 0.61, 0.60) * lit, color, open);
	color = mix(color, vec3(0.09, 0.09, 0.11), crack);
	ALBEDO = color;
	NORMAL = facet;
	AO = 1.0 - inside * open;
	AO_LIGHT_AFFECT = 1.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(open + lip + crack, 0.0, 1.0) * strength;
}
