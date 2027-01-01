shader_type spatial;
render_mode cull_disabled;
// Kelp and everything else that is rooted and sways. Further up it moves more.

#include "common.gdshaderinc"

uniform vec3 base : source_color = vec3(0.2, 0.4, 0.2);
uniform vec3 tip : source_color = vec3(0.5, 0.6, 0.2);
uniform float much = 0.05;
uniform float high = 7.0;

void vertex() {
	float up = max(VERTEX.y, 0.0);
	float t = TIME * 0.8 + VERTEX.x * 0.5 + VERTEX.z * 0.7;
	VERTEX.x += sin(t + up * 0.55) * much * up;
	VERTEX.z += cos(t * 0.8 + up * 0.45) * much * up * 0.7;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 color = mix(base, tip, clamp(world_position.y / high, 0.0, 1.0)) * COLOR.rgb;
	ALBEDO = color;
	BACKLIGHT = color * 0.5;
	ROUGHNESS = 0.8;
	if (light_volume_on > 0.5) {
		IRRADIANCE = vec4(light_at(world_position, vec3(0.0, 1.0, 0.0)).rgb, 1.0);
	}
}
