shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// Sparks of a burst. Every copy finds its own way from its number, so nothing
// moves on the processor. They fly out around the Z of the node.

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
instance uniform float seconds : instance_index(1) = 0.0;  // Since the burst.
instance uniform float seed : instance_index(2) = 0.0;
instance uniform float speed : instance_index(3) = 16.0;
// Where they start, from the middle.
instance uniform float start : instance_index(4) = 0.0;
// Share of them that is shown.
instance uniform float share : instance_index(5) = 1.0;
// 1 sends them all to the +Z side.
instance uniform float one_side : instance_index(6) = 0.0;
uniform float gravity = 13.0;
uniform float drag = 2.2;

varying float left;
varying float white;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 47453.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float life = 0.5 + 1.1 * hash(id + 0.3);
	float age = seconds / life;
	left = clamp(1.0 - age, 0.0, 1.0);
	white = hash(id + 0.7);
	float turn = TAU * hash(id);
	float lift = hash(id + 0.5);
	lift = mix(lift * 1.7 - 0.85, 0.25 + lift * 1.3, one_side);
	vec3 way = normalize(vec3(cos(turn), sin(turn), lift));
	mat3 aim = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	vec3 fly = aim * way * speed * (0.3 + 0.7 * hash(id + 0.9));
	float slowed = exp(-drag * seconds);
	vec3 middle = MODEL_MATRIX[3].xyz + aim * vec3(way.xy, 0.0) * start * (0.7 + 0.3 * hash(id + 0.2))
			+ fly * (1.0 - slowed) / drag - vec3(0.0, 0.5 * gravity * seconds * seconds, 0.0);
	vec3 moving = fly * slowed - vec3(0.0, gravity * seconds, 0.0);
	vec3 along = normalize(moving + vec3(0.0, 0.0001, 0.0));
	vec3 to_eye = CAMERA_POSITION_WORLD - middle;
	vec3 side = normalize(cross(along, to_eye));
	float wide = max(0.055, length(to_eye) * 0.0018) * (0.35 + 0.65 * left);
	float long = wide + min(length(moving) * 0.045, 0.9);
	float shown = step(hash(id + 0.61), share) * step(0.001, left);
	VERTEX = middle + (side * (UV.x * 2.0 - 1.0) * wide + along * (UV.y * 2.0 - 1.0) * long) * shown;
}

void fragment() {
	vec2 at = abs(UV - 0.5) * 2.0;
	float glow = (1.0 - smoothstep(0.2, 1.0, at.x)) * (1.0 - smoothstep(0.3, 1.0, at.y)) * smoothstep(0.0, 0.35, left);
	ALBEDO = mix(tint, vec3(1.0), 0.15 + 0.6 * smoothstep(0.55, 1.0, white * left + 0.25 * left)) * glow * 1.8;
	ALPHA = clamp(glow * 0.8, 0.0, 1.0);
}
