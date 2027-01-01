shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Tongues of fire. Each is one square that turns towards you and stands on its
// foot, which is where all four of its corners are in the mesh. UV2 is its
// size in metres and a random number. Flame makes the mesh.

instance uniform float strength : instance_index(0) = 1.0;
// How far the tips are blown, as a share of their height, in the world.
instance uniform vec3 wind : instance_index(1) = vec3(0.0);
instance uniform float seed : instance_index(2) = 0.0;
uniform float z_clip : hint_range(0.01, 1.0) = 1.0;
// Closer than this it fades, in metres, so that it never fills the screen.
uniform float near_fade = 0.0;
// Width of a tongue, as a share of its height.
uniform float stout = 0.72;
uniform float brightness = 1.0;
uniform sampler2D fire_noise : filter_linear_mipmap, repeat_enable;

varying flat float own;
varying flat float faded;

void vertex() {
	own = fract(UV2.y + seed);
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - foot;
	float far = length(to_eye);
	vec3 up = normalize(vec3(0.0, 1.0, 0.0) + INV_VIEW_MATRIX[1].xyz * 0.5 + wind * 0.6);
	vec3 side = normalize(cross(up, to_eye));
	float breathe = 0.86 + 0.14 * sin(TIME * (7.0 + own * 4.0) + own * 40.0);
	float size = UV2.x * length(MODEL_MATRIX[1].xyz) * mix(0.35, 1.0, strength);
	float high = 1.0 - UV.y;
	vec3 at = foot + side * (UV.x - 0.5) * size * stout + up * (high - 0.10) * size * breathe + wind * high * high * size * 0.5;
	faded = strength * (near_fade > 0.0 ? smoothstep(near_fade * 0.4, near_fade, far) : 1.0);
	if (faded < 0.004) {
		at = foot;
	}
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	float high = 1.0 - UV.y;
	float across = UV.x * 2.0 - 1.0;
	float time = TIME * (0.95 + own * 0.3) + own * 37.0;
	float lick = texture(fire_noise, vec2(across * 0.16 + own * 7.3, -high * 0.24 + time * 0.62)).r - 0.5;
	float fine = texture(fire_noise, vec2(across * 0.15 - own * 3.1, -high * 0.22 + time * 0.80)).g - 0.5;
	// It hardly moves at the foot and tears at the tip.
	float x = across + (lick * 1.35 + fine * 0.45) * smoothstep(0.05, 0.85, high);
	float body = 0.60 * smoothstep(-0.10, 0.36, high) * pow(1.0 - high, 0.80);
	float inside = 1.0 - abs(x) / max(body, 0.001);
	float heat = inside + (fine * 1.25 + lick * 0.8) * smoothstep(0.1, 0.9, high) - 0.20 * high;
	float shape = smoothstep(0.0, 0.42, heat);
	// The edges of the square never show.
	shape *= smoothstep(1.0, 0.72, abs(across)) * smoothstep(1.0, 0.80, high) * smoothstep(0.0, 0.16, high);
	float hot = smoothstep(0.20, 1.05, heat - high * 0.35 - 0.25 * smoothstep(0.22, 0.0, high));
	vec3 fire = mix(vec3(0.70, 0.055, 0.004), vec3(1.0, 0.17, 0.010), smoothstep(0.0, 0.35, hot));
	fire = mix(fire, vec3(1.0, 0.50, 0.085), smoothstep(0.30, 0.85, hot));
	// A soft shine and a few sparks around it.
	float glow = exp(-dot(vec2(across, high * 2.0 - 0.75), vec2(across, high * 2.0 - 0.75)) * 4.0);
	glow *= smoothstep(1.0, 0.6, abs(across)) * smoothstep(0.0, 0.2, high) * 0.10;
	float spark = texture(fire_noise, vec2(across * 0.20 + own * 5.0 + lick * 0.05, -high * 0.30 + time * 0.42)).b;
	spark = smoothstep(0.55, 0.95, spark) * smoothstep(0.85, 0.3, abs(across)) * smoothstep(0.25, 0.5, high) * smoothstep(1.0, 0.75, high);
	float solid = clamp(shape * (0.45 + 0.55 * hot), 0.0, 1.0);
	ALBEDO = (fire * shape * mix(0.72, 1.75, hot) + vec3(1.0, 0.20, 0.02) * glow + vec3(1.0, 0.34, 0.05) * spark * 2.0) * brightness * faded;
	ALPHA = solid * 0.75 * faded;
}
