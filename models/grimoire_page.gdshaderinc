// How the leaves of the grimoire lie, bend and turn. All of it is a curve seen
// along the spine, in metres from the spine line: x to the right, y up out of
// the spine. The pile is the same as leaf() in art/grimoire.py.

const float HALF = 0.0150;
const float LEAF = 0.1160;
const float TALL = 0.0820;
const float HUMP = 0.0042;
const float LAYER = 0.00035;  // Between two loose leaves.

// How far the covers are up from lying flat, in radians. PI / 2 is shut.
instance uniform float lean : instance_index(1) = 0.0;

float puff(float u, float high) {
	float w = u / LEAF;
	return HUMP * cos(lean) * high / HALF * smoothstep(0.0, 0.42, w) * pow(max(1.0 - w, 0.0), 1.2) * 1.7;
}

// A leaf in the right pile. high is its place in the pile, lift goes on top.
vec2 pile(float u, float high, float lift) {
	float turned = PI * 0.5 - lean;
	float arc = high * turned;
	vec2 out_way;
	vec2 at;
	if (u < arc) {
		float a = u / max(high, 0.000001);
		out_way = vec2(-cos(a), sin(a));
		at = out_way * high;
	} else {
		out_way = vec2(-sin(lean), cos(lean));
		at = out_way * high + vec2(out_way.y, -out_way.x) * (u - arc);
	}
	return vec2(HALF, 0.0) + at + out_way * (puff(u, high) + lift * smoothstep(0.0, 0.15, u / LEAF));
}

// A loose leaf on its way from the right (turn 0) to the left (turn 1). bend is
// how far its edge hangs back, in radians. lifts: how high it lies on each side.
vec2 sheet(float u, float turn, float bend, vec2 lifts, float curl) {
	float way = mix(lean, PI - lean, turn);
	float turned = PI * 0.5 - way;
	float side = turned < 0.0 ? -1.0 : 1.0;
	turned = abs(turned);
	float arc = HALF * turned;
	float a = min(u, arc) / HALF;
	float angle = PI * 0.5 - a;
	vec2 at = vec2(HALF - HALF * cos(a), HALF * sin(a));
	if (u > arc) {
		float far = u - arc;
		float half_turn = -side * bend * far / (LEAF - arc) * 0.5;
		float shorter = abs(half_turn) < 0.001 ? 1.0 : sin(half_turn) / half_turn;
		at += vec2(cos(angle + half_turn), sin(angle + half_turn)) * far * shorter;
		angle += half_turn * 2.0;
	}
	float lying = smoothstep(0.45, 1.0, turned / max(PI * 0.5 - lean, 0.02));
	float lift = (side > 0.0 ? lifts.x : lifts.y) * LAYER * smoothstep(0.0, 0.15, u / LEAF) + curl * cos(lean);
	at += vec2(-sin(angle), cos(angle)) * (puff(u, HALF) + lift) * lying;
	return vec2(at.x * side, at.y);
}
