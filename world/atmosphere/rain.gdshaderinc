// For everything that falls from the sky. See rain.gd.

#include "res://world/atmosphere/light_volume.gdshaderinc"

// The topmost thing over each spot. See MapLight.
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform vec3 space = vec3(26.0, 16.0, 26.0);

const float NOWHERE = -1000.0;

vec3 random(vec2 seed) {
	vec3 p = fract(vec3(seed.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

vec2 on_map(vec3 place) {
	return (place.xz - light_volume_origin.xz) / light_volume_size.xz;
}

float height_at(vec3 place) {
	vec2 spot = on_map(place);
	return any(greaterThan(abs(spot - 0.5), vec2(0.5))) ? NOWHERE : textureLod(heights, spot, 0.0).r;
}

// Width of a thin line in metres, so that it never gets thinner than a pixel,
// and in y how much of it is left to see.
vec2 thin(float wide, float far, float focal, float pixels) {
	float pixel = 2.4 * far / (focal * pixels);
	float shown = max(wide, pixel);
	return vec2(shown, wide / shown);
}

// Water shows the light around it.
vec3 water_light(vec3 place) {
	return light_at(place, vec3(0.0)).rgb;
}
