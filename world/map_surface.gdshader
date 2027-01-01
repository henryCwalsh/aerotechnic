shader_type spatial;
// What the detailed maps are made of: the textures of art/maps/map_textures.py,
// in the light that art/bake_light.gd worked out. Colours of the corners vary a
// texture from piece to piece.

#include "res://world/atmosphere/light_volume.gdshaderinc"
#include "res://world/wet.gdshaderinc"

// From the mood of the map. 0 is dry, and then nothing here differs.
global uniform float wetness;

uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 1.0;
uniform float metallic = 1.0;
uniform vec3 shine : source_color = vec3(0.0);
uniform float shine_strength = 0.0;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Hollows, roughness and metal in red, green and blue.
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

// Layers that are laid over the textures, in metres of the map, so that they never
// repeat with them and go on from one part to the next. Each is off at 0.
uniform sampler2D wear_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_texture : filter_linear_mipmap, repeat_enable;
// From very near: how strong, and how often it repeats in one repeat of the material.
uniform float detail = 0.0;
uniform float detail_repeats = 4.0;
// Jumps to other places of the textures. They are this many steps wide and high, so
// that tiles and waves still meet: 20 for 20 tiles beside each other.
uniform vec2 shuffle = vec2(0.0);
// Tiles in one repeat, and how far every second row is moved. Each gets its own shade.
uniform vec3 tiles = vec3(0.0);
uniform float tile_shades = 0.25;
uniform float stains = 0.0;
// Water that ran down the walls, and the dirt it splashes up from the street at y = 0.
uniform float streaks = 0.0;
uniform float damp = 0.0;
// The share of the surface where paint is gone, and how much more of that on edges.
uniform float chips = 0.0;
uniform float edges = 0.0;
uniform vec3 below : source_color = vec3(0.36, 0.215, 0.135);
uniform float rust = 1.0;
// The share of the street that was opened and closed again.
uniform float patches = 0.0;

// Stones, boards and roof tiles that lie in rows: how many rows, and how many beside
// each other. Every row takes another row of the textures, from another place.
uniform vec2 rows = vec2(0.0);
// What grows in joints and near the ground, where rain gets to.
uniform float moss = 0.0;
// White lines that water washed out of concrete.
uniform float lime = 0.0;
// Dust on what lies, where it stays dry. Soot on walls below these two heights.
uniform float dust = 0.0;
uniform float soot = 0.0;
uniform vec2 soot_tops = vec2(4.0, 10.0);
// Where hands and shoes touch the walls above a floor at this height.
uniform float scuffs = 0.0;
uniform float scuff_floor = 0.0;

const float DETAIL_TO = 9.0;
const float PATCH_GAP = 5.5;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float chance(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	// The side of the map that this looks to: across and up on a wall.
	vec3 out_way = normalize(world_normal);
	vec3 size = abs(out_way);
	bool lies = size.y > max(size.x, size.z);
	vec3 right = lies || size.z >= size.x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 up = lies ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	// Moved by the depth, or both sides of a board would look the same.
	vec2 place = vec2(dot(world_position, right), dot(world_position, up)) + dot(world_position, vec3(1.0) - right - up) * vec2(0.37, 0.19);
	vec3 step_x = dFdx(world_position);
	vec3 step_y = dFdy(world_position);
	vec2 place_x = vec2(dot(step_x, right), dot(step_x, up));
	vec2 place_y = vec2(dot(step_y, right), dot(step_y, up));
	vec2 uv_x = dFdx(UV);
	vec2 uv_y = dFdy(UV);

	vec4 cloud = vec4(0.5);
	if (stains + streaks + damp + chips + edges + shuffle.x + moss + dust + soot + scuffs > 0.0) {
		cloud = textureGrad(wear_texture, place * 0.13, place_x * 0.13, place_y * 0.13);
	}
	vec3 orm;
	vec3 paint;
	vec2 bump;
	if (shuffle.x > 0.0) {
		float level = cloud.a * 6.0;
		float self = floor(level);
		vec2 uv = UV + floor(vec2(chance(vec2(self, 3.0)), chance(vec2(self, 7.0))) * shuffle) / shuffle;
		orm = textureGrad(orm_texture, uv, uv_x, uv_y).rgb;
		paint = textureGrad(albedo_texture, uv, uv_x, uv_y).rgb;
		bump = textureGrad(normal_texture, uv, uv_x, uv_y).rg;
		float other = smoothstep(0.55, 1.0, level - self);
		if (other > 0.0) {
			uv = UV + floor(vec2(chance(vec2(self + 1.0, 3.0)), chance(vec2(self + 1.0, 7.0))) * shuffle) / shuffle;
			orm = mix(orm, textureGrad(orm_texture, uv, uv_x, uv_y).rgb, other);
			paint = mix(paint, textureGrad(albedo_texture, uv, uv_x, uv_y).rgb, other);
			bump = mix(bump, textureGrad(normal_texture, uv, uv_x, uv_y).rg, other);
		}
	} else if (rows.x > 0.0) {
		float row = floor(UV.y * rows.x);
		// Two rows at a time, so that the joints still lie in turns.
		vec2 uv = UV + vec2(floor(chance(vec2(row, 2.0)) * rows.y) / rows.y, 2.0 * floor(chance(vec2(row, 9.0)) * rows.x * 0.5) / rows.x);
		orm = textureGrad(orm_texture, uv, uv_x, uv_y).rgb;
		paint = textureGrad(albedo_texture, uv, uv_x, uv_y).rgb;
		bump = textureGrad(normal_texture, uv, uv_x, uv_y).rg;
	} else {
		orm = texture(orm_texture, UV).rgb;
		paint = texture(albedo_texture, UV).rgb;
		bump = texture(normal_texture, UV).rg;
	}
	paint *= COLOR.rgb * tint;
	float rough = orm.g * roughness;
	float metal = orm.b * metallic;

	if (tiles.x > 0.0) {
		vec2 spot = UV * tiles.xy;
		spot.x -= tiles.z * mod(floor(spot.y), 2.0);
		float fine = smoothstep(0.9, 0.3, max(length(uv_x * tiles.xy), length(uv_y * tiles.xy)));
		float shade = chance(floor(spot) + 0.5) - 0.5;
		paint *= 1.0 + tile_shades * shade * fine;
		rough += 0.12 * (fract(shade * 7.0) - 0.5) * fine;
	}
	if (patches > 0.0 && lies) {
		vec2 cell = floor(place / PATCH_GAP);
		if (chance(cell + 5.0) < patches) {
			vec2 half_ = vec2(0.5 + 1.3 * chance(cell + 11.0), 0.4 + 1.1 * chance(cell + 17.0));
			vec2 off = abs(place - (cell + 0.5) * PATCH_GAP) - half_ + 0.02 * (cloud.r - 0.5);
			float inside = -max(off.x, off.y);
			float blurry = length(place_x) + length(place_y);
			float seam = smoothstep(0.035 + blurry, 0.015, abs(inside));
			paint *= 1.0 - 0.3 * smoothstep(-blurry, blurry + 0.001, inside) * (0.4 + chance(cell + 23.0));
			paint = mix(paint, vec3(0.008), seam * 0.8);
			rough = mix(rough, 0.5, seam);
		}
	}
	float away = distance(world_position, CAMERA_POSITION_WORLD);
	vec4 near = vec4(0.0);
	if (detail > 0.0 && away < DETAIL_TO) {
		near = textureGrad(detail_texture, UV * detail_repeats, uv_x * detail_repeats, uv_y * detail_repeats) - 0.5;
		near *= detail * smoothstep(DETAIL_TO, DETAIL_TO * 0.35, away);
		bump += near.rg;
		paint *= 1.0 + 1.4 * near.b;
		rough += 0.7 * near.a;
	}
	// How open this is to the sky. Rain and moss stay outside, dust and soot inside.
	float open = 1.0;
	if (light_volume_on > 0.5 && moss + dust + soot + lime > 0.0) {
		open = smoothstep(0.03, 0.25, texture(light_volume_side, (world_position + out_way * 0.6 - light_volume_origin) / light_volume_size).w);
	}
	if (stains > 0.0) {
		float stain = cloud.a * 0.85 + cloud.r * 0.15 - 0.5;
		paint *= 1.0 + stains * stain * vec3(0.75, 0.80, 0.88);
		rough += 0.3 * stains * (cloud.r - 0.5);
	}
	if (size.y < 0.6 && streaks + damp > 0.0) {
		// Thin and long: the clouds again, drawn out.
		vec2 thin = vec2(0.9, 0.045);
		vec4 run = textureGrad(wear_texture, place * thin, place_x * thin, place_y * thin);
		float wet_line = smoothstep(0.55, 0.95, run.a * 0.75 + cloud.a * 0.35) * streaks;
		paint *= 1.0 - wet_line * vec3(0.42, 0.45, 0.50);
		rough -= 0.16 * wet_line;
		if (lime > 0.0) {
			float white = smoothstep(0.90, 0.99, run.r) * smoothstep(0.45, 0.8, cloud.a) * lime * (0.3 + 0.7 * open);
			paint = mix(paint, vec3(0.50, 0.49, 0.46) * max(COLOR.r, 0.3), white);
			bump = mix(bump, vec2(0.5), white * 0.5);
		}
		float low = smoothstep(1.0, 0.0, world_position.y + 0.9 * (run.a - 0.5) + 0.3 * (cloud.r - 0.5)) * damp;
		paint *= 1.0 - low * vec3(0.50, 0.52, 0.58);
		rough -= 0.12 * low;
	}
	if (soot > 0.0 && size.y < 0.6) {
		vec2 under_top = soot_tops - world_position.y + 0.9 * (cloud.a - 0.5);
		vec2 dark = smoothstep(vec2(1.5), vec2(0.0), under_top) * step(vec2(-0.5), under_top);
		float much = max(dark.x, dark.y) * soot * (1.0 - 0.5 * open);
		paint *= 1.0 - 0.55 * much;
		rough += 0.15 * much;
	}
	if (dust > 0.0 && out_way.y > 0.6) {
		float much = dust * (1.0 - 0.75 * open) * smoothstep(0.15, 0.85, cloud.a * 0.6 + cloud.r * 0.4);
		paint = mix(paint, vec3(0.19, 0.18, 0.165), 0.45 * much);
		rough = mix(rough, 0.95, 0.8 * much);
	}
	if (scuffs > 0.0 && size.y < 0.6) {
		// Drawn out along the wall, the way people pass.
		vec2 wide = vec2(0.22, 1.9);
		vec4 rub = textureGrad(wear_texture, place * wide, place_x * wide, place_y * wide);
		float height = world_position.y - scuff_floor;
		float hand = smoothstep(0.35, 0.0, abs(height - 1.15));
		float foot = smoothstep(0.38, 0.05, height) * step(0.0, height);
		float line = smoothstep(0.86, 0.97, rub.r) * (0.5 * hand + foot) * scuffs;
		paint *= 1.0 - 0.45 * line - 0.12 * scuffs * (foot + 0.4 * hand * rub.a);
		rough += 0.25 * line - 0.10 * scuffs * hand * rub.a;
	}
	if (chips + edges > 0.0) {
		vec4 flake = textureGrad(wear_texture, place * 0.62, place_x * 0.62, place_y * 0.62);
		// A bevel looks halfway between two sides.
		float top = max(size.x, max(size.y, size.z));
		float corner = smoothstep(0.045, 0.01, abs(top - 0.707)) * step(0.66, max(min(size.x, size.z), min(size.y, max(size.x, size.z))));
		float share = chips * 2.2 * smoothstep(0.35, 0.95, cloud.a) + edges * corner * (0.4 + 1.2 * cloud.r);
		float soft = max(0.012, fwidth(flake.r));
		float over = flake.r - 1.0 + share;
		float gone = smoothstep(-soft, soft, over);
		float rim = smoothstep(0.035 + soft, 0.0, abs(over + 0.012)) * (1.0 - gone);
		// The paint has the colour of the part. What is below only has its shade.
		float shade = sqrt(max(COLOR.r, max(COLOR.g, COLOR.b)));
		// Rust where it came off long ago. New marks on edges show the metal.
		float old = 1.0 - rust * (0.85 * corner * smoothstep(0.35, 0.65, cloud.r));
		float halo = smoothstep(-0.10, 0.0, over) * (1.0 - gone) * rust * old * step(0.001, share);
		vec3 under = below * mix(vec3(0.65), vec3(1.35, 1.15, 0.95), flake.a) * shade;
		// Broken stone shows its grains.
		under *= 1.0 + (1.0 - rust) * 2.5 * near.b;
		vec3 bare = mix(vec3(0.14, 0.14, 0.15) * shade, under, old);
		paint = mix(paint, paint * 0.6 + below * 0.25 * shade, halo * 0.55);
		paint = mix(paint, paint * 1.25 + 0.012, rim * 0.5 * step(0.001, share));
		paint = mix(paint, bare, gone);
		rough = mix(rough, mix(0.38, 0.9, old), gone);
		metal = mix(metal, rust * (1.0 - old) * 0.9, gone);
		// The edge of the paint is a small step down.
		vec2 slope = (flake.gb - 0.5) * 2.4 * smoothstep(0.05 + soft, 0.0, abs(over)) * step(0.001, share) * smoothstep(14.0, 5.0, away);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(right * slope.x + up * slope.y, 0.0)).xyz);
	}
	if (moss > 0.0) {
		float low = smoothstep(1.6, 0.0, world_position.y) * (1.0 - size.y);
		float grown = cloud.a * 0.55 + cloud.r * 0.25 + (1.0 - orm.r) * 0.55 + 0.28 * low + 0.12 * max(out_way.y, 0.0);
		float green = smoothstep(0.92 - 0.36 * moss, 1.12 - 0.36 * moss, grown) * open * moss;
		paint = mix(paint, vec3(0.055, 0.072, 0.022) * (0.6 + 0.9 * cloud.r + 1.5 * near.b), 0.85 * green);
		rough = mix(rough, 0.97, green);
	}
	ALBEDO = max(paint, vec3(0.0));
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	NORMAL_MAP = vec3(bump, 1.0);
	AO = orm.r;
	EMISSION = shine * shine_strength * COLOR.rgb;
	if (light_volume_on > 0.5) {
		// The volume ends at the walls. What stands beyond is out in the open.
		vec2 beyond = max(light_volume_origin.xz - world_position.xz, world_position.xz - light_volume_origin.xz - light_volume_size.xz);
		float within = 1.0 - smoothstep(0.0, 3.0, max(beyond.x, beyond.y));
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		// Under a roof there is no sky to mirror.
		RADIANCE = vec4(light.rgb, (1.0 - smoothstep(0.1, 0.6, light.w)) * within);
		if (wetness > 0.0) {
			// Under a roof it stays dry, but for a little that blows in.
			float rained_on = wetness * mix(1.0, smoothstep(0.04, 0.22, light.w), within);
			vec3 up_normal = normalize(world_normal);
			vec3 look = normalize(world_position - CAMERA_POSITION_WORLD);
			float floor_ = smoothstep(0.55, 0.85, up_normal.y) * rained_on;
			if (floor_ > 0.01) {
				float puddle = puddle_at(world_position.xz, 1.0 - orm.r) * smoothstep(0.97, 0.995, up_normal.y) * smoothstep(0.1, 0.6, floor_);
				float away = distance(world_position, CAMERA_POSITION_WORLD);
				vec2 slope = (NORMAL_MAP.xy - 0.5) * 0.22 * (1.0 - puddle);
				if (puddle > 0.01 && away < RINGS_TO) {
					slope += rain_rings(world_position.xz) * 0.22 * puddle * (1.0 - smoothstep(RINGS_TO * 0.4, RINGS_TO, away));
				}
				if (puddle > 0.01) {
					slope += wind_waves(world_position.xz) * puddle;
				}
				vec3 water = normalize(up_normal + vec3(slope.x, 0.0, slope.y));
				ALBEDO *= mix(1.0, mix(0.62, 0.34, puddle), floor_);
				ROUGHNESS = mix(ROUGHNESS, mix(max(0.24, ROUGHNESS * 0.45), 0.04, puddle), floor_);
				METALLIC *= 1.0 - puddle;
				SPECULAR = mix(0.5, 0.75, puddle);
				AO = mix(AO, 1.0, puddle);
				NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(water, 0.0)).xyz, puddle));
				NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), puddle);
				vec4 mirrored = wet_picture(world_position, look, water, 1.0 - puddle, CAMERA_POSITION_WORLD, PROJECTION_MATRIX * VIEW_MATRIX);
				RADIANCE = mix(RADIANCE, vec4(mirrored.rgb, mirrored.w * within), floor_);
			} else if (abs(up_normal.y) < 0.5) {
				// Water runs down the walls in streaks.
				vec2 along = normalize(vec2(-up_normal.z, up_normal.x) + 0.0001);
				float across = dot(world_position.xz, along);
				float streak = smoothstep(0.35, 0.75, wet_noise(vec2(across * 7.0, world_position.y * 0.35 + TIME * 0.12)) * 0.6
						+ wet_noise(vec2(across * 23.0, world_position.y * 0.9 + TIME * 0.35)) * 0.4);
				ALBEDO *= 1.0 - rained_on * (0.14 + 0.16 * streak);
				ROUGHNESS = mix(ROUGHNESS, max(0.28, ROUGHNESS * 0.5), rained_on * (0.25 + 0.6 * streak));
			}
		}
	}
}
