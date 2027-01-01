shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
// Where drops land: a few specks jump up and fall back. Each one lands
// somewhere else the next time.

#include "res://world/atmosphere/rain.gdshaderinc"

const float TIME_SHOWN = 0.32;
const float SIZE = 0.12;

varying flat vec3 color;
varying flat float age;
varying flat float dice_shape;

void vertex() {
	float self = float(INSTANCE_ID);
	float turns = TIME / TIME_SHOWN + fract(self * 0.618034);
	age = fract(turns);
	vec3 dice = random(vec2(self, mod(floor(turns), 997.0)));
	dice_shape = dice.y;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 place = vec3(dice.x * space.x, 0.0, dice.z * space.z);
	place.xz = eye.xz + mod(place.xz - eye.xz + space.xz * 0.5, space.xz) - space.xz * 0.5;
	place.y = height_at(place);
	// Not in the air beside an edge.
	vec2 cell = 0.16 * vec2(1.0, 0.0);
	float off = max(max(abs(height_at(place + cell.xyy) - place.y), abs(height_at(place - cell.xyy) - place.y)),
			max(abs(height_at(place + cell.yyx) - place.y), abs(height_at(place - cell.yyx) - place.y)));
	float far = distance(place, eye);
	float shown = step(off, 0.3) * step(NOWHERE + 1.0, place.y) * smoothstep(0.9, 2.4, far) * (1.0 - smoothstep(0.6, 1.0, far / (space.x * 0.5)));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), place - eye));
	// Seen from above it lies flatter.
	vec3 up = normalize(cross(place - eye, side));
	vec3 corner = place + vec3(0.0, 0.01, 0.0) + side * (UV.x - 0.5) * SIZE + up * (1.0 - UV.y) * SIZE;
	color = (water_light(place + vec3(0.0, 0.3, 0.0)) * 0.8 + 0.015) * shown;
	VERTEX = shown > 0.0 ? (VIEW_MATRIX * vec4(corner, 1.0)).xyz : vec3(0.0);
}

void fragment() {
	vec2 spot = vec2(UV.x - 0.5, 1.0 - UV.y);
	float speck = 0.0;
	for (int i = 0; i < 5; i++) {
		float one = fract(dice_shape * 7.13 + float(i) * 0.618);
		float two = fract(dice_shape * 23.7 + float(i) * 0.755);
		vec2 at = vec2((two - 0.5) * 0.95 * age, (1.0 + 1.6 * one) * age - (1.5 + one) * age * age + 0.04);
		speck += smoothstep(0.05, 0.015, distance(spot, at));
	}
	ALBEDO = color;
	ALPHA = min(speck, 1.0) * (1.0 - age * age);
}
