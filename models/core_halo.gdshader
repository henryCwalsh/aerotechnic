shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// Soft light around the core, on a square that faces the camera. It covers a
// little and adds a little, so it shows in front of a bright sky too.
#include "core_noise.gdshaderinc"

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
uniform float strength = 1.0;
uniform float near_strength = 0.16;
uniform float radius = 0.85;
// Grows with distance, so it can be found from the other end of the map.
uniform float far_size = 0.034;
// This much closer to you than the core, or the floor would cut it off.
uniform float forward = 0.34;
uniform float z_clip : hint_range(0.01, 1.0) = 1.0;

varying float far;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - middle;
	far = length(way);
	float size = max(radius, far * far_size) * length(MODEL_MATRIX[0].xyz);
	// The size of the mesh does not matter.
	vec3 corner = (INV_VIEW_MATRIX * vec4((UV * 2.0 - 1.0) * size, 0.0, 0.0)).xyz;
	VERTEX = middle + corner * (1.0 - min(forward, far * 0.5) / far) + way / far * min(forward, far * 0.5);
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	float out_to = length(UV - 0.5) * 2.0;
	float fall = clamp(1.0 - out_to, 0.0, 1.0);
	float glow = fall * fall * fall * 0.55 + pow(fall, 9.0) * 0.6 * smoothstep(5.0, 30.0, far);
	// From far away the middle itself is only a few pixels.
	// Up close it would only be fog in front of the cage.
	glow *= mix(mix(near_strength, 0.75, smoothstep(0.8, 5.0, far)), 2.0, smoothstep(6.0, 45.0, far)) * (0.9 + 0.25 * heartbeat(TIME)) * strength;
	ALBEDO = mix(tint, vec3(1.0), 0.45 * pow(fall, 5.0)) * glow * 1.25;
	ALPHA = clamp(glow * 0.75, 0.0, 1.0);
}
