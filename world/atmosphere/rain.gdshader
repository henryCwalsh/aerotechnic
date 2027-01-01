shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Falling streaks. They fill a box that moves with the camera, and a drop that
// leaves it on one side comes back on the other.

#include "res://world/atmosphere/rain.gdshaderinc"

const float WIDE = 0.0035;
const vec2 WIND = vec2(0.07, 0.03);

varying flat vec3 color;

void vertex() {
	vec3 dice = random(vec2(float(INSTANCE_ID), 7.0));
	float rate = mix(0.56, 0.72, fract(dice.x * 17.0));
	float fallen = fract(TIME * rate + dice.y) * space.y;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 place = vec3(dice.x * space.x, -fallen, dice.z * space.z);
	place = eye + mod(place - eye + space * 0.5, space) - space * 0.5;
	// Blown a little to the side, but still over the same spot as it lands.
	float ground = height_at(place);
	vec3 way = normalize(vec3(WIND.x, 1.0, WIND.y));
	float size = mix(0.28, 0.5, dice.y);
	vec3 foot = place;
	vec3 top = place + way * size;
	foot.y = max(foot.y, ground);

	float far = distance(place, eye);
	float shown = smoothstep(0.8, 2.4, far) * (1.0 - smoothstep(0.6, 1.0, far / (space.x * 0.5)));
	shown *= step(ground, top.y - 0.02);
	vec2 line = thin(WIDE, far, PROJECTION_MATRIX[1][1], VIEWPORT_SIZE.y);
	vec3 side = normalize(cross(way, place - eye)) * line.x;
	vec3 corner = mix(foot, top, UV.y) + side * (UV.x - 0.5);
	color = (water_light(place) * 0.55 + 0.012) * shown * line.y;
	VERTEX = shown > 0.0 ? (VIEW_MATRIX * vec4(corner, 1.0)).xyz : vec3(0.0);
}

void fragment() {
	ALBEDO = color;
	ALPHA = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.5, UV.y);
}
