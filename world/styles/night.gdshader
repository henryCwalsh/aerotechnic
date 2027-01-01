shader_type spatial;
// A city at night after rain: dark walls, puddles, and windows where somebody is home.

#include "common.gdshaderinc"

uniform vec3 base : source_color = vec3(0.1, 0.1, 0.14);
uniform vec2 joints = vec2(0.0);
uniform float rough = 0.6;
uniform float metal = 0.0;
// Water that stands on the ground, 0 to 1.
uniform float wet = 0.0;
// Metres from one window to the next, sideways and up. 0 is none.
uniform vec2 windows = vec2(0.0);
uniform float lit_share = 0.4;
uniform vec3 light_a : source_color = vec3(1.0, 0.75, 0.45);
uniform vec3 light_b : source_color = vec3(0.35, 0.8, 1.0);
// Upright folds of a shutter.
uniform float folded = 0.0;
uniform float from_height = 0.0;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 spot = flat_spot(world_position, world_normal);
	bool wall = abs(world_normal.y) < 0.7;
	float broad = texture(grain, spot * 0.045).g;
	float fine = texture(grain, spot * 0.8).r;
	vec3 color = base * COLOR.rgb * (1.0 + 0.25 * (broad - 0.5) + 0.14 * (fine - 0.5));
	float shiny = rough + 0.15 * (fine - 0.5);
	vec3 shine = vec3(0.0);
	float dark = 0.0;
	if (joints.x > 0.0) {
		dark = max(thin_lines(spot.x, joints.x, 0.012), thin_lines(spot.y, joints.y, 0.012));
	}
	color *= 1.0 - 0.5 * dark;
	if (folded > 0.0 && wall) {
		float fold = sin(spot.y * 42.0);
		color *= 1.0 + folded * fold * clamp(1.0 - fwidth(spot.y) * 20.0, 0.0, 1.0);
	}
	if (wet > 0.0 && !wall) {
		float puddle = smoothstep(0.60 - wet * 0.25, 0.68 - wet * 0.2, broad * 0.7 + texture(grain, spot * 0.16).g * 0.3);
		shiny = mix(shiny * 0.6, 0.05, puddle);
		color *= mix(0.8, 0.35, puddle);
	}
	if (windows.x > 0.0 && wall && world_position.y > from_height) {
		vec2 cell = floor(spot / windows);
		vec2 in_cell = fract(spot / windows);
		float pixel = max(fwidth(spot.x / windows.x), fwidth(spot.y / windows.y));
		vec2 edge = smoothstep(vec2(0.2), vec2(0.2 + pixel), in_cell) * (1.0 - smoothstep(vec2(0.8 - pixel), vec2(0.8), in_cell));
		float pane = edge.x * edge.y;
		float side = world_normal.x * 3.0 + world_normal.z * 7.0 + floor(dot(world_position, world_normal));
		float who = hash(cell + side);
		float on = step(1.0 - lit_share, who);
		vec3 glow = mix(light_a, light_b, step(0.72, hash(cell.yx + side + 4.0)));
		float blind = step(in_cell.y, 0.35 + 0.5 * hash(cell + side + 9.0));
		shine = glow * pane * on * (0.35 + 0.75 * blind) * (0.6 + 0.6 * hash(cell + 2.0));
		color = mix(color, vec3(0.02, 0.025, 0.04), pane);
		shiny = mix(shiny, 0.12, pane);
	}
	ALBEDO = color;
	EMISSION = shine;
	ROUGHNESS = clamp(shiny, 0.03, 1.0);
	METALLIC = metal;
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position);
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
	}
}
