// How rain changes the surfaces of a map. Only map_surface.gdshader uses this, and
// only where the mood has a wetness: see MapMood. Needs light_volume.gdshaderinc.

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
