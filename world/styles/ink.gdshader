shader_type spatial;
render_mode cull_disabled;
// Ink on rice paper. Light comes in two or three washes with soft, uneven edges, as
// if a wet brush had put the shade there.

#include "common.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.93, 0.90, 0.83);
uniform vec3 wash : source_color = vec3(0.36, 0.38, 0.44);
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool drawn = false;
uniform bool cut_out = false;
// Lines raked into gravel, or the paper squares of a sliding door.
uniform float raked = 0.0;
uniform vec2 squares = vec2(0.0);
// Ink that ran down to the foot of things.
uniform float foot = 0.25;
uniform float stain = 0.16;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 spot = flat_spot(world_position, world_normal);
	bool wall = abs(world_normal.y) < 0.7;
	float broad = texture(grain, spot * 0.05).g;
	float middle = texture(grain, spot * 0.23 + 0.3).g;
	float fibre = texture(grain, spot * 1.1).b;
	vec3 color = paper * COLOR.rgb;
	if (drawn) {
		vec4 picture = texture(art, UV);
		if (cut_out && picture.a < 0.45) {
			discard;
		}
		color = picture.rgb * COLOR.rgb;
	}
	float ink = stain * smoothstep(0.45, 0.75, broad * 0.65 + middle * 0.35);
	if (wall) {
		ink += foot * (1.0 - smoothstep(0.0, 1.1 + 1.6 * broad, world_position.y));
	}
	if (raked > 0.0) {
		float line = sin(spot.y * 18.0 + sin(spot.x * 0.35) * 3.0);
		float pixel = fwidth(spot.y * 18.0);
		ink += raked * smoothstep(0.55, 0.95, line) * clamp(1.0 - pixel * 0.6, 0.0, 1.0);
	}
	if (squares.x > 0.0) {
		float bars = max(thin_lines(spot.x, squares.x, 0.022), thin_lines(spot.y, squares.y, 0.022));
		ink += 0.85 * bars;
	}
	color = mix(color, color * wash, clamp(ink, 0.0, 1.0));
	color *= 1.0 + 0.07 * (fibre - 0.5);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position);
		vec3 light = light_at(world_position, normalize(world_normal)).rgb;
		// Less contrast than real light has, so that the page stays bright.
		float bright = dot(light, vec3(0.2126, 0.7152, 0.0722));
		light = mix(light, vec3(0.62) * (0.6 + 0.4 * bright), 0.6);
		IRRADIANCE = vec4(light, within);
		RADIANCE = vec4(light, within);
	}
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float washed = 0.55 * smoothstep(0.10, 0.20, lit) + 0.45 * smoothstep(0.42, 0.52, lit);
	DIFFUSE_LIGHT += washed * LIGHT_COLOR / PI;
}
