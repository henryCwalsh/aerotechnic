// What the shaders of the themed maps share: where a spot is on its wall or
// floor in metres, the light worked out ahead of time, and noise.

#include "res://world/atmosphere/light_volume.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

varying vec3 world_position;
varying vec3 world_normal;

// Metres along the surface. Walls run up with y.
vec2 flat_spot(vec3 place, vec3 normal) {
	vec3 facing = abs(normal);
	if (facing.y > 0.7) {
		return place.xz;
	}
	return facing.x > facing.z ? vec2(place.z, place.y) : vec2(place.x, place.y);
}

// Thin lines every so many metres, that fade out far away instead of shimmering.
float thin_lines(float at, float every, float width) {
	float pixel = fwidth(at);
	float edge = abs(fract(at / every - 0.5) - 0.5) * every;
	return (1.0 - smoothstep(width, width + pixel * 1.5, edge)) * clamp(1.0 - pixel / every * 2.0, 0.0, 1.0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// The volume ends at the walls. What stands beyond is out in the open.
float within_volume(vec3 place) {
	vec2 beyond = max(light_volume_origin.xz - place.xz, place.xz - light_volume_origin.xz - light_volume_size.xz);
	return 1.0 - smoothstep(0.0, 3.0, max(beyond.x, beyond.y));
}
