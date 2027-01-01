shader_type spatial;
// Lit signs: the pictures of art/maps/neon_signs.py. Tubes are bright enough to
// glow, the tin around them is lit like any other wall, and the glass in front
// mirrors a little.

#include "res://world/atmosphere/light_volume.gdshaderinc"

// Columns and rows of signs in the picture.
uniform vec2 cells = vec2(4.0);
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Of the tubes. Large lit faces stay well below it, so that nobody is blinded.
uniform float strength = 3.0;
// One sign in this many has a tube that is not quite well.
uniform float faulty_one_in = 9.0;

varying vec3 world_position;
varying vec3 world_normal;

float chance(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// The middle of the sign that this spot belongs to. Place and UV change in step on
// a flat sign, so two neighbours on the screen tell how to get from one to the other.
vec3 sign_middle(vec3 place, vec2 uv) {
	vec2 a = dFdx(uv), b = dFdy(uv);
	float area = a.x * b.y - a.y * b.x;
	if (abs(area) < 1e-14) {
		return place;
	}
	vec3 pa = dFdx(place), pb = dFdy(place);
	vec2 way = (floor(uv * cells) + 0.5) / cells - uv;
	return place + (pa * b.y - pb * a.y) / area * way.x + (pb * a.x - pa * b.x) / area * way.y;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 color = texture(picture, UV).rgb * COLOR.rgb;
	float bright = max(color.r, max(color.g, color.b));
	// Which sign: whole half metres, moved so that signs on round numbers stay clear of the limit.
	float which = chance(floor(sign_middle(world_position, UV) * 2.0 + 0.23) + 100.0);
	float on = 1.0;
	if (which * faulty_one_in < 1.0) {
		// Now and then it sinks by a third for a moment, slower than a flash.
		float time = TIME * 0.9 + which * 700.0;
		float dip = smoothstep(0.80, 0.95, sin(time * 0.53) * sin(time * 0.31 + 1.0));
		on = 1.0 - dip * (0.20 + 0.14 * sin(time * 7.0));
	}
	ALBEDO = color * 0.45 + 0.01;
	METALLIC = 0.0;
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
	// The hottest middle of a tube is almost white, its rim keeps the colour.
	float hot = smoothstep(0.35, 0.95, bright);
	EMISSION = mix(color, vec3(bright), 0.3 * hot * hot) * mix(0.55, strength, hot * hot) * on;
	if (light_volume_on > 0.5) {
		vec2 beyond = max(light_volume_origin.xz - world_position.xz, world_position.xz - light_volume_origin.xz - light_volume_size.xz);
		float within = 1.0 - smoothstep(0.0, 3.0, max(beyond.x, beyond.y));
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		RADIANCE = vec4(light.rgb, (1.0 - smoothstep(0.1, 0.6, light.w)) * within);
	}
}
