shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// A soft pillar of light on one square that turns around Y towards you. The
// origin is its foot.

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
instance uniform float strength : instance_index(1) = 1.0;
instance uniform float height : instance_index(2) = 5.0;
instance uniform float width : instance_index(3) = 0.35;

varying float steep;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - foot;
	float flat_far = max(length(way.xz), 0.001);
	vec3 side = vec3(way.z, 0.0, -way.x) / flat_far;
	// From far away it would be thinner than a pixel.
	float wide = max(width, flat_far * 0.006);
	VERTEX = foot + side * (UV.x * 2.0 - 1.0) * wide + vec3(0.0, (1.0 - UV.y) * height, 0.0);
	// Straight from above, a flat square would give itself away.
	steep = smoothstep(0.25, 1.2, flat_far);
}

void fragment() {
	float up = 1.0 - UV.y;
	float across = abs(UV.x * 2.0 - 1.0);
	float soft_edge = exp(-across * across * 5.0) - 0.0067;
	float line = exp(-across * across * 90.0);
	float streaks = 0.85 + 0.15 * sin(up * height * 5.0 - TIME * 7.0) * sin(up * height * 1.7 - TIME * 3.1);
	float glow = (soft_edge * 0.36 + line * 0.45) * streaks * pow(clamp(1.0 - up, 0.0, 1.0), 1.4) * smoothstep(0.0, 0.02, up) * strength * steep;
	ALBEDO = mix(tint, vec3(1.0), 0.4 * line) * glow * 1.35;
	ALPHA = clamp(glow * 0.7, 0.0, 1.0);
}
