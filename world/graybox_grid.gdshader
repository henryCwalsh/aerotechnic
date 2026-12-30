shader_type spatial;
// Plain surface with 1 meter grid lines, so size and speed are easy to judge.

uniform vec3 base_color : source_color = vec3(0.55);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float grid(vec2 point, float width) {
	vec2 pixel = fwidth(point);
	vec2 edge = abs(fract(point - 0.5) - 0.5);
	vec2 line = 1.0 - smoothstep(vec2(width), vec2(width) + pixel * 1.5, edge);
	// Fade out far away instead of shimmering.
	return max(line.x, line.y) * clamp(1.0 - max(pixel.x, pixel.y) * 2.0, 0.0, 1.0);
}

void fragment() {
	vec3 facing = abs(world_normal);
	vec2 point = world_position.xz;
	if (facing.x > facing.y && facing.x > facing.z) {
		point = world_position.zy;
	} else if (facing.z > facing.y) {
		point = world_position.xy;
	}
	ALBEDO = base_color * (1.0 - 0.35 * grid(point, 0.015));
	ROUGHNESS = 0.9;
}
