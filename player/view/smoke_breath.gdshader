shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// The breath of someone else: a few round puffs that go out in front, along
// -Z, and up over the head. All drawn on one square, so that puffs on top of
// each other never get thicker than MOST and nobody can hide behind it.

const int PUFFS = 7;
const float MOST = 0.34;
// Half the side of the square, which holds the whole cloud.
const float HALF = 0.56;

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;

// Seen from the camera: place, size and age of every puff.
varying flat vec4 puffs[PUFFS];
varying vec2 here;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 47453.5453);
}

void vertex() {
	for (int i = 0; i < PUFFS; i++) {
		float id = float(i);
		float share = id / float(PUFFS);
		float old = clamp((age - share * 0.30) / 0.70, 0.0, 1.0);
		float blown = 1.0 - pow(1.0 - old, 3.0);
		float turn = id * 2.4 + seed;
		vec3 at = vec3(cos(turn) * 0.09, sin(turn) * 0.05, 0.0) * blown;
		at.z = -0.02 - mix(0.24, 0.12, share) * blown;
		vec3 way = mat3(MODEL_MATRIX) * at;
		way.y += 0.27 * old * (0.6 + 0.4 * hash(id + 2.0));
		float size = mix(0.025, 0.09 + 0.045 * hash(id + 3.0), blown);
		size *= step(0.001, old) * step(old, 0.999);
		puffs[i] = vec4((mat3(VIEW_MATRIX) * way).xy, size, old);
	}
	here = VERTEX.xy * 2.0 * HALF;
	VERTEX = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz + vec3(here, 0.0);
}

void fragment() {
	float thick = 0.0;
	float light = 0.5;
	for (int i = 0; i < PUFFS; i++) {
		if (puffs[i].z <= 0.0) {
			continue;
		}
		float id = float(i);
		vec2 at = (here - puffs[i].xy) / puffs[i].z;
		float far = length(at);
		if (far >= 1.0) {
			continue;
		}
		float old = puffs[i].w;
		// Round bulges along the edge, like a drawn cloud.
		float around = atan(at.y, at.x);
		float edge = 0.80 + 0.18 * abs(sin(around * 3.0 + id * 1.7 + seed));
		float body = smoothstep(edge, edge - mix(0.15, 0.6, old), far);
		light = mix(light, clamp(0.55 + 0.55 * at.y, 0.0, 1.0), body);
		thick = max(thick, body * (1.0 - smoothstep(0.35, 1.0, old)));
	}
	ALBEDO = mix(vec3(0.50, 0.51, 0.55), vec3(0.97, 0.97, 0.98), light);
	ALPHA = thick * MOST;
}
