shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Thin dust that stays a moment where a bullet hit, drifts up and thins out.
// It ends softly where it meets the wall.

#include "res://world/atmosphere/light_volume.gdshaderinc"

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
instance uniform float age = 0.0;  // 0 to 1.
instance uniform float strength = 1.0;
instance uniform float seed = 0.0;
instance uniform vec3 dust_color : source_color = vec3(0.6);

varying flat vec3 lit;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// As bright as the place it is in.
	lit = light_volume_on > 0.5 ? min(light_at(MODEL_MATRIX[3].xyz, vec3(0.0, 1.0, 0.0)).rgb * 0.8 + 0.12, vec3(1.0)) : vec3(1.0);
	float size = length(MODEL_MATRIX[0].xyz) * (0.45 + 0.75 * sqrt(age));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size,
			MODEL_MATRIX[3] + vec4(0.0, 0.16 * age, 0.0, 0.0));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	float cloud = 1.0 - smoothstep(0.1, 1.0, length(at));
	cloud *= smoothstep(0.15 + 0.35 * age, 0.95, 0.6 * noise(at * 2.2 + seed) + 0.4 * noise(at * 5.0 - seed) + 0.25);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	float room = VERTEX.z - behind.z / behind.w;
	ALBEDO = dust_color * lit;
	ALPHA = 0.4 * strength * cloud * (1.0 - age) * (1.0 - age) * clamp(room / 0.12, 0.0, 1.0);
}
