shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// A bolt of fire that is there at once: a white hot line that tears into tongues
// of flame and sparks. One square from the origin along -Z for as long as Z is
// scaled, always turned towards you.

instance uniform float age : instance_index(0) = 0.0;  // 0 to 1.
instance uniform float seed : instance_index(1) = 0.0;
uniform float width = 0.17;  // Half of it, in metres.
uniform float brightness = 1.0;
uniform sampler2D fire_noise : filter_linear_mipmap, repeat_enable;

varying float metres;
varying flat float whole;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 way = -MODEL_MATRIX[2].xyz;
	whole = length(way);
	way /= whole;
	float along = 1.0 - UV.y;
	metres = along * whole;
	vec3 at = from + way * metres;
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(cross(way, to_eye));
	// Thin where it leaves the hand, and never thinner than it can be seen.
	float wide = width * mix(0.16, 1.0, smoothstep(0.0, 1.6, metres)) * (0.75 + 0.55 * age);
	// Right in front of your own eyes it stays slim, far away it can still be seen.
	wide = clamp(wide, length(to_eye) * 0.0035, length(to_eye) * 0.060);
	at += side * (UV.x * 2.0 - 1.0) * wide;
	at.y += age * age * 0.16;  // Hot air rises.
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	float across = UV.x * 2.0 - 1.0;
	// It was all lit at once, but the end by the hand goes out first.
	float own = clamp(age * 1.35 - 0.35 * metres / max(whole, 0.001), 0.0, 1.0);
	// Finer near the start, which is close to the eye of whoever casts it.
	float grain = metres * 0.5 + 2.2 * sqrt(metres);
	float lick = texture(fire_noise, vec2(grain * 0.21 - age * 0.75 + seed, across * 0.10 + seed * 3.0)).r - 0.5;
	float fine = texture(fire_noise, vec2(grain * 0.34 - age * 0.9 - seed, across * 0.10 + age * 0.15)).g - 0.5;
	float x = across + (lick * 1.25 + fine * 0.5) * mix(0.34, 0.90, sqrt(own));
	float straight = across + lick * mix(0.10, 0.9, own);
	float body = mix(0.62, 0.40, own);
	float heat = 1.0 - abs(x) / body + (fine * 1.9 + lick * 1.5) * mix(0.35, 1.0, own) - own * 1.15;
	float shape = smoothstep(0.0, 0.5, heat) * smoothstep(1.0, 0.7, abs(across));
	float core = exp(-straight * straight * mix(150.0, 50.0, own)) * (1.0 - smoothstep(0.0, 0.42, own));
	float hot = clamp(smoothstep(0.1, 1.0, heat), 0.0, 1.0);
	vec3 fire = mix(vec3(0.72, 0.05, 0.004), vec3(1.0, 0.18, 0.010), smoothstep(0.0, 0.4, hot));
	fire = mix(fire, vec3(1.0, 0.52, 0.095), smoothstep(0.4, 1.0, hot));
	float spark = texture(fire_noise, vec2(metres * 0.55 - age * 0.25 + seed * 2.0, across * 0.30 + own * 0.12)).b;
	spark = smoothstep(0.35, 0.85, spark) * smoothstep(0.95, 0.4, abs(across)) * smoothstep(0.05, 0.3, own) * (1.0 - smoothstep(0.6, 1.0, own));
	float haze = exp(-across * across * 7.0) * smoothstep(1.0, 0.6, abs(across)) * 0.16 * (1.0 - own);
	float ends = smoothstep(0.0, 0.12, metres) * smoothstep(0.0, 0.10, whole - metres);
	float left = ends * (1.0 - smoothstep(0.75, 1.0, own));
	ALBEDO = (fire * shape * mix(0.75, 1.7, hot) + vec3(1.0, 0.72, 0.34) * core * 2.4 + vec3(1.0, 0.45, 0.10) * spark * 2.0
			+ vec3(1.0, 0.22, 0.03) * haze) * brightness * left;
	ALPHA = clamp(shape * (0.35 + 0.5 * hot) + core, 0.0, 1.0) * 0.8 * left;
}
