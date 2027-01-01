shader_type spatial;
// Smooth concrete or plaster. Sleek: one colour that changes slowly with height,
// fine joints and a little grain. For Monolith and Mirage.

#include "common.gdshaderinc"

uniform vec3 base : source_color = vec3(0.7);
// The colour at the height "fade_to", from "fade_from" on.
uniform vec3 high : source_color = vec3(0.7);
uniform float fade_from = 0.0;
uniform float fade_to = 12.0;
// Metres between joints along a wall and up it. 0 is none.
uniform vec2 joints = vec2(0.0);
uniform float joint_dark = 0.35;
// Boards of a mould: thin stripes upright.
uniform float boards = 0.0;
uniform float cloudy = 0.10;
uniform float rough = 0.85;
uniform float metal = 0.0;
// Of concrete, the holes where the mould was held.
uniform float bolts = 0.0;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 spot = flat_spot(world_position, world_normal);
	bool wall = abs(world_normal.y) < 0.7;
	float broad = texture(grain, spot * 0.037).g;
	float fine = texture(grain, spot * 0.8).r;
	vec3 color = mix(base, high, smoothstep(fade_from, fade_to, world_position.y)) * COLOR.rgb;
	color *= 1.0 + cloudy * (broad - 0.5) * 2.0 + cloudy * 0.5 * (fine - 0.5);
	float dark = 0.0;
	if (joints.x > 0.0) {
		dark = max(dark, thin_lines(spot.x, joints.x, 0.011));
	}
	if (joints.y > 0.0) {
		dark = max(dark, thin_lines(spot.y, joints.y, 0.011));
	}
	if (bolts > 0.0 && wall) {
		vec2 cell = abs(fract(spot / joints) - 0.5) * joints - (joints * 0.5 - 0.45);
		float pixel = max(fwidth(spot.x), fwidth(spot.y));
		dark = max(dark, bolts * (1.0 - smoothstep(0.035, 0.035 + pixel * 1.5, length(cell))) * clamp(1.0 - pixel * 14.0, 0.0, 1.0));
	}
	color *= 1.0 - dark * joint_dark;
	if (boards > 0.0 && wall) {
		float board = floor(spot.x / 0.16);
		color *= 1.0 + boards * (hash(vec2(board, 3.0)) - 0.5) - boards * thin_lines(spot.x, 0.16, 0.004);
	}
	ALBEDO = color;
	ROUGHNESS = clamp(rough + 0.14 * (fine - 0.5), 0.02, 1.0);
	METALLIC = metal;
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position);
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		RADIANCE = vec4(light.rgb, (1.0 - smoothstep(0.1, 0.6, light.w)) * within);
	}
}
