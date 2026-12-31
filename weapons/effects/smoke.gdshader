shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// One puff of breath on a square that faces the camera. Many of them make a cloud.

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;
instance uniform float strength = 0.3;
uniform vec3 color : source_color = vec3(0.82, 0.84, 0.87);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 7.7) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x), mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(length(MODEL_MATRIX[0].xyz) * vec4(1, 0, 0, 0),
			length(MODEL_MATRIX[1].xyz) * vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float turn = seed + age * (fract(seed) - 0.5) * 2.4;
	at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * at;
	float curl = noise(at * 2.2 + age * 1.3) * 0.65 + noise(at * 5.0 - age * 1.8) * 0.35;
	float far = length(at) + (curl - 0.5) * 0.75;
	float cloud = 1.0 - smoothstep(0.05, 0.85, far);
	cloud *= 0.55 + 0.75 * curl;
	ALBEDO = color * mix(0.86, 1.04, curl);
	// Too close to the eye it would only be fog.
	float near = smoothstep(0.12, 0.9, -VERTEX.z);
	ALPHA = clamp(cloud * strength * smoothstep(0.0, 0.05, age) * pow(1.0 - age, 1.4) * mix(0.35, 1.0, near), 0.0, 1.0);
}
