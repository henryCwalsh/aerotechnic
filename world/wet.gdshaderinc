// How rain changes the surfaces of a map. Only map_surface.gdshader uses this, and
// only where the mood has a wetness: see MapMood. Needs light_volume.gdshaderinc.

#include "res://world/atmosphere/mirror_glare.gdshaderinc"

// The signs of the map, from MapModel.
global uniform float glow_count;
global uniform sampler2D glow_list : filter_nearest, repeat_disable;

// Signs further away than this show in no puddle.
const float MIRROR_TO = 24.0;

// Metres between two puddles, roughly, and how much of the ground they take.
const float PUDDLE_GAP = 3.4;
const float PUDDLE_SHARE = 0.46;
const float RING_CELL = 0.42;
// Rain rings further away than this are too fine to see.
const float RINGS_TO = 16.0;

float wet_chance(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float wet_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = p - cell;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wet_chance(cell), wet_chance(cell + vec2(1.0, 0.0)), f.x),
			mix(wet_chance(cell + vec2(0.0, 1.0)), wet_chance(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// 1 in a puddle. hollow: how deep the texture itself is here. Joints fill first.
float puddle_at(vec2 place, float hollow) {
	float low = wet_noise(place / PUDDLE_GAP) * 0.68 + wet_noise(place / 0.9 + 17.0) * 0.24 + wet_noise(place / 0.23 + 41.0) * 0.08;
	return smoothstep(0.0, 0.07, PUDDLE_SHARE - low + hollow * 0.14);
}

// Slope of the small rings that drops make.
vec2 rain_rings(vec2 place) {
	vec2 slope = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 spot = place / RING_CELL + float(layer) * vec2(0.37, 0.61);
		vec2 cell = floor(spot);
		float self = wet_chance(cell + float(layer) * 91.0);
		float turns = TIME * (0.9 + 0.5 * self) + self * 37.0;
		float age = fract(turns);
		vec2 middle = vec2(0.3) + 0.4 * vec2(wet_chance(cell + mod(floor(turns), 61.0) + 3.0), wet_chance(cell.yx + mod(floor(turns), 53.0) + 9.0));
		vec2 off = (spot - cell - middle) * RING_CELL;
		float d = max(length(off), 0.001);
		float from_ring = d - age * 0.12;
		slope += off / d * sin(from_ring * 260.0) * exp(-from_ring * from_ring * 5200.0) * (1.0 - age) * (1.0 - age);
	}
	return slope;
}

// What a wet floor mirrors. First the light that the volume has along the way, with
// less of the grey that comes from everywhere, since water would show a dark wall
// there. Then each sign near the line of sight as a long upright smear. w is how
// much of the sky is in the way.
vec4 wet_mirror(vec3 place, vec3 way, float blur) {
	vec3 ahead = normalize(vec3(way.x, 0.0, way.z) + 0.0001);
	vec3 best = vec3(0.0);
	vec3 arriving = vec3(0.0);
	float open = 1.0;
	float along = 1.5;
	for (int i = 0; i < 4; i++) {
		// Signs hang at 2 to 6 metres: that is where to look.
		vec3 spot = place + ahead * along;
		spot.y += min(1.0 + along * max(way.y, 0.30), 5.5);
		vec4 light = light_at(spot, ahead);
		if (i == 0) {
			arriving = light.rgb;
		}
		float grey = min(light.r, min(light.g, light.b));
		best = max(best, max(light.rgb - grey * 0.85, 0.0) * 0.38 + grey * 0.12);
		open = min(open, light.w * 1.6 + 0.1 * float(i));
		along *= 2.0;
	}
	float rise = way.y / max(length(way.xz), 0.05);
	for (int i = 0; i < int(glow_count); i++) {
		vec4 sign_ = texelFetch(glow_list, ivec2(i, 0), 0);
		vec3 to = sign_.xyz - place;
		float far = dot(to.xz, ahead.xz);
		if (far < 0.3 || far > MIRROR_TO || to.y < 0.0) {
			continue;
		}
		float beside = (to.x * ahead.z - to.z * ahead.x) / (0.30 + 0.25 * sign_.a + far * (0.012 + 0.10 * blur));
		if (abs(beside) > 2.5) {
			continue;
		}
		// Drawn out upwards, mostly towards the eye: that is how ripples spread it.
		float above = to.y / far - rise;
		float tall = above / (above > 0.0 ? 0.24 : 0.55);
		vec3 color = texelFetch(glow_list, ivec2(i, 1), 0).rgb;
		// A sign behind a wall sends no light of its colour to this spot.
		float seen = smoothstep(0.02, 0.30, dot(arriving, color) / max(dot(color, color), 0.01));
		best += color * (min(sign_.a, 1.5) * 2.6 * seen * exp(-beside * beside - tall * tall) * (1.0 - smoothstep(MIRROR_TO * 0.6, MIRROR_TO, far)) * (1.0 - 0.3 * blur));
	}
	return vec4(best, 1.0 - clamp(open, 0.0, 1.0) * smoothstep(0.1, 0.6, way.y));
}

// The street as FloorMirror sees it, from the bottom up, and the eye that the
// picture is for, with how much of it to show.
global uniform sampler2D floor_mirror : filter_linear, repeat_disable;
// The same, drawn out by rough ground.
global uniform sampler2D floor_mirror_soft : filter_linear, repeat_disable;
global uniform vec4 floor_mirror_eye;

// Its height, as in FloorMirror.
const float STREET = 0.0;

// How far away the mirrored things are taken to be: what a ripple moves, it moves
// by this much.
const float MIRRORED_AT = 7.0;
// How far the soft one is spread over the ground, as a tilt of the water.
const float SPREAD = 0.05;

// Small waves that the wind makes on a puddle.
vec2 wind_waves(vec2 place) {
	vec2 a = place * vec2(5.1, 3.7) + TIME * vec2(1.1, 0.8);
	vec2 b = place.yx * vec2(11.3, 9.1) - TIME * vec2(1.7, 1.3);
	return vec2(sin(a.x + sin(a.y)), cos(a.y + sin(b.x))) * 0.004 + vec2(sin(b.y + a.x), cos(b.x - a.y)) * 0.003;
}

// What is mirrored towards the eye, where water has this slope. w is 0 far off the picture.
vec4 mirrored_at(sampler2D picture, vec3 place, vec3 look, vec3 water, mat4 to_screen) {
	vec3 spot = place + reflect(look, water) * MIRRORED_AT;
	vec4 on_screen = to_screen * vec4(spot.x, 2.0 * STREET - spot.y, spot.z, 1.0);
	vec2 at = on_screen.xy / on_screen.w * 0.5 + 0.5;
	vec2 inside = min(at, 1.0 - at);
	return vec4(textureLod(picture, vec2(at.x, 1.0 - at.y), 0.0).rgb, 1.0) * smoothstep(-0.10, 0.0, min(inside.x, inside.y));
}

// wet_mirror, or the real picture where there is one. to_screen is for places in the world.
vec4 wet_picture(vec3 place, vec3 look, vec3 water, float blur, vec3 eye, mat4 to_screen) {
	float share = floor_mirror_eye.w * step(distance(eye, floor_mirror_eye.xyz), 0.02) * (1.0 - smoothstep(0.03, 0.08, abs(place.y - STREET)));
	vec4 seen = vec4(0.0);
	if (share > 0.0) {
		vec3 ahead = normalize(vec3(look.x, 0.0, look.z) + 0.0001) * SPREAD;
		if (blur < 0.99) {
			seen = mirrored_at(floor_mirror, place, look, water, to_screen);
			seen.rgb = with_glare(seen.rgb);
		}
		float rough = max(blur, 0.25);  // A puddle glows a little around the lights in it.
		vec4 soft = mirrored_at(floor_mirror_soft, place, look, normalize(water - ahead), to_screen) * 0.3
			+ mirrored_at(floor_mirror_soft, place, look, water, to_screen) * 0.4
			+ mirrored_at(floor_mirror_soft, place, look, normalize(water + ahead), to_screen) * 0.3;
		seen = mix(seen, soft, rough);
		share *= seen.a;
		seen.rgb /= max(seen.a, 0.01);
	}
	vec4 cheap = share < 0.99 ? wet_mirror(place, reflect(look, water), blur) : vec4(0.0);
	return mix(cheap, vec4(seen.rgb, 1.0), share);
}
