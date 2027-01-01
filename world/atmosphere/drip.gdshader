shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Drops that fall from the edges of roofs, each from its own place.

#include "res://world/atmosphere/rain.gdshaderinc"

const float WIDE = 0.006;
const float FAR = 22.0;

varying flat vec3 color;

void vertex() {
	vec3 edge = MODEL_MATRIX[3].xyz;
	float deep = INSTANCE_CUSTOM.x;
	float turns = TIME * mix(0.7, 1.3, fract(INSTANCE_CUSTOM.y * 7.0)) + INSTANCE_CUSTOM.y;
	float since = fract(turns) * 1.4;
	float fallen = 4.9 * since * since;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 place = edge - vec3(0.0, fallen, 0.0);
	float size = 0.02 + since * 0.13;
	float far = distance(place, eye);
	float shown = step(fallen, deep) * smoothstep(0.5, 1.2, far) * (1.0 - smoothstep(0.6, 1.0, far / FAR));
	vec2 line = thin(WIDE, far, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), place - eye)) * line.x;
	vec3 corner = place + vec3(0.0, size * (1.0 - UV.y), 0.0) + side * (UV.x - 0.5);
	color = (water_light(place) * 0.9 + 0.02) * shown * line.y;
	VERTEX = shown > 0.0 ? (VIEW_MATRIX * vec4(corner, 1.0)).xyz : vec3(0.0);
}

void fragment() {
	ALBEDO = color;
	ALPHA = smoothstep(1.0, 0.7, UV.y) * smoothstep(0.0, 0.5, UV.y);
}
