shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// A flock that circles slowly. UV.x is how far out on the wing a corner lies, and UV.y
// is different for each bird.

#include "ink_sky.gdshaderinc"

uniform vec3 middle = vec3(0.0);
uniform float turn = 0.03;

varying vec3 place;

void vertex() {
	float beat = sin(TIME * 5.0 + UV.y * 40.0) * smoothstep(-0.2, 0.6, sin(TIME * 0.5 + UV.y * 17.0));
	VERTEX.y += UV.x * (0.25 + 0.55 * beat) + sin(TIME * 0.3 + UV.y * 23.0) * 1.5;
	float angle = TIME * turn;
	vec3 out_there = VERTEX - middle;
	VERTEX = middle + vec3(out_there.x * cos(angle) - out_there.z * sin(angle), out_there.y, out_there.x * sin(angle) + out_there.z * cos(angle));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = washed(mist_toward(normalize(place - CAMERA_POSITION_WORLD)), ink, 0.75);
}
