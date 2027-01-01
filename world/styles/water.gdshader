shader_type spatial;
// Still, shallow water on a floor. Solid like the floor itself. It mirrors the sky
// and moves only a little.

#include "common.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.02, 0.025, 0.03);
uniform float ripple = 0.03;
uniform float speed = 0.03;
uniform float rough = 0.04;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 spot = world_position.xz;
	vec2 drift = vec2(TIME * speed, TIME * speed * 0.6);
	float a = texture(grain, spot * 0.11 + drift).g;
	float b = texture(grain, spot * 0.13 - drift.yx + 0.5).g;
	vec3 bent = normalize(vec3((a - 0.5) * ripple, 1.0, (b - 0.5) * ripple));
	ALBEDO = deep * COLOR.rgb;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	if (light_volume_on > 0.5) {
		IRRADIANCE = vec4(light_at(world_position, vec3(0.0, 1.0, 0.0)).rgb, 1.0);
	}
}
