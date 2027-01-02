shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// What is built in the skyline of Inkwash: castle, pagodas, roofs, the great gate and the
// ground. Three flat washes by the side of the sun, and mist that rises from the ground.

#include "ink_sky.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 paper : source_color = vec3(0.93, 0.90, 0.83);
uniform vec3 wash : source_color = vec3(0.36, 0.38, 0.44);
uniform vec3 sun_way = vec3(-0.88, 0.45, -0.15);
uniform float stain = 0.2;
// Far away the mist reaches from the first to the second height.
uniform vec2 mist_height = vec2(4.0, 24.0);
// This many metres take away two thirds of the ink.
uniform float clear = 260.0;
// Rows of tiles along UV.x, this many metres apart. 0 is none.
uniform float tiles = 0.0;

varying vec3 place;
varying vec3 side;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	side = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 from_eye = place - CAMERA_POSITION_WORLD;
	float away = length(from_eye);
	vec3 facing = normalize(side) * (FRONT_FACING ? 1.0 : -1.0);
	float broad = texture(grain, vec2(place.x + place.z, place.y * 1.7 + place.z * 0.6) * 0.021).g;
	float lit = dot(facing, sun_way) + 0.25 * (broad - 0.5);
	float shade = 0.55 * (1.0 - smoothstep(-0.05, 0.05, lit)) + 0.3 * (1.0 - smoothstep(0.38, 0.5, lit));
	shade += stain * smoothstep(0.45, 0.75, broad);
	if (tiles > 0.0) {
		float pixel = fwidth(UV.x) / tiles;
		shade += 0.5 * smoothstep(0.25, 0.45, abs(fract(UV.x / tiles) - 0.5)) * clamp(1.0 - pixel * 2.0, 0.0, 1.0);
	}
	vec3 color = paper * COLOR.rgb * mix(vec3(1.0), wash, clamp(shade, 0.0, 1.0));
	float low = 1.0 - smoothstep(mist_height.x, mist_height.y, place.y + 9.0 * (broad - 0.5));
	float mist = 1.0 - exp(-away / clear) * (1.0 - low * smoothstep(25.0, 85.0, away));
	ALBEDO = washed(color, mist_toward(from_eye / away), mist);
}
