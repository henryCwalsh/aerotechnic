shader_type spatial;
// Large screens with adverts: four pictures that breathe, take turns and have a
// line of writing running below them. See art/maps/neon_signs.py.

#include "res://world/atmosphere/light_volume.gdshaderinc"

const vec2 CELLS = vec2(2.0, 2.0);
// Lines of lamps from top to bottom.
const float ROWS = 90.0;
// How much of the height the running line takes.
const float TICKER = 0.14;
// Seconds that a picture stays, and how long the change takes.
const float STAY = 9.0;
const float CHANGE = 0.7;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float strength = 1.15;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 show(float which, vec2 at, vec2 along, vec2 down) {
	vec2 cell = vec2(mod(which, 2.0), floor(mod(which, 4.0) / 2.0));
	// Stays inside, so that the next picture does not bleed in.
	return textureGrad(picture, (cell + clamp(at, 0.004, 0.996)) / CELLS, along, down).rgb;
}

void fragment() {
	vec2 along = dFdx(UV), down = dFdy(UV);
	vec2 spot = clamp(UV, 0.0, 0.9999) * CELLS;
	vec2 cell = floor(spot);
	vec2 at = spot - cell;
	float mine = cell.x + cell.y * 2.0;
	float turn = TIME / STAY + mine * 0.37;
	float round_ = floor(turn);
	float gone = smoothstep(1.0 - CHANGE / STAY, 1.0, fract(turn));
	vec3 color;
	if (at.y > 1.0 - TICKER) {
		color = show(mine, vec2(fract(at.x + TIME * 0.035), at.y), along, down);
	} else {
		// The next one wipes over it, with a bright rim.
		float rim = gone * 1.3 - 0.15 - at.x - 0.10 * sin(at.y * 9.0);
		float next = step(0.0, rim);
		vec2 shift = (at - vec2(0.5, 0.43)) * (1.0 - 0.035 * (0.5 + 0.5 * sin(TIME * 0.5 + mine))) + vec2(0.5, 0.43);
		shift.x += 0.003 * sin(at.y * 14.0 + TIME * 1.3);
		shift.y = min(shift.y, 1.0 - TICKER - 0.012);
		color = show(mine + round_ + next, shift, along, down);
		color += vec3(0.25, 0.55, 0.65) * smoothstep(0.05, 0.0, abs(rim)) * step(0.001, gone) * step(gone, 0.999);
		// A soft band of light walks down the picture.
		color *= 1.0 + 0.16 * smoothstep(0.16, 0.0, abs(fract(TIME * 0.07 + mine * 0.3) * 1.4 - 0.2 - at.y));
	}
	// Rows of lamps, as long as they are wider than the dots of the player's own screen.
	float row = at.y * ROWS;
	float fine = 1.0 - smoothstep(0.25, 0.6, fwidth(spot.y) * ROWS);
	color *= mix(0.86, 0.72 + 0.28 * sin(row * TAU) * 0.9 + 0.14, fine);
	ALBEDO = vec3(0.012);
	METALLIC = 0.0;
	ROUGHNESS = 0.22;
	EMISSION = color * strength * COLOR.rgb;
	if (light_volume_on > 0.5) {
		vec2 beyond = max(light_volume_origin.xz - world_position.xz, world_position.xz - light_volume_origin.xz - light_volume_size.xz);
		float within = 1.0 - smoothstep(0.0, 3.0, max(beyond.x, beyond.y));
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		RADIANCE = vec4(light.rgb, (1.0 - smoothstep(0.1, 0.6, light.w)) * within);
	}
}
