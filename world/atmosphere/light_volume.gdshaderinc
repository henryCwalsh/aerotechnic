// Light that reaches a point from the sky, from other surfaces and from lamps,
// worked out ahead of time by art/bake_light.gd. See MapLight.

global uniform float light_volume_on;
global uniform vec3 light_volume_origin;
global uniform vec3 light_volume_size;
global uniform sampler3D light_volume_color : filter_linear, repeat_disable;
// How much more comes from one side: xyz is -2 to 2 written as 0 to 1. w is
// how much of the sky is in view.
global uniform sampler3D light_volume_side : filter_linear, repeat_disable;

// rgb is the light on a surface that faces normal, w how open it is to the sky.
vec4 light_at(vec3 place, vec3 normal) {
	vec3 spot = (place + normal * 0.6 - light_volume_origin) / light_volume_size;
	vec4 side = texture(light_volume_side, spot);
	float share = max(0.05, 1.0 + dot(side.xyz * 4.0 - 2.0, normal));
	return vec4(texture(light_volume_color, spot).rgb * share, side.w);
}
