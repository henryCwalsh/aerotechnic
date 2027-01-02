shader_type spatial;
// Polished quartz and its relatives: marble, lapis, jasper. The veins run through the stone
// in three directions, so they go on around every edge and column. A second, paler layer
// lies a few centimetres deeper and moves against the first, which makes it look clear.

#include "common.gdshaderinc"

uniform vec3 base : source_color = vec3(0.85, 0.83, 0.79);
// What shines through from further inside.
uniform vec3 deep : source_color = vec3(0.68, 0.72, 0.74);
uniform vec3 vein : source_color = vec3(0.55, 0.5, 0.45);
uniform float vein_share = 0.6;
// Repeats of the noise in a metre, and the width of a vein as a share of the noise.
uniform float veins = 0.12;
uniform float vein_width = 0.012;
uniform float cloudy = 0.5;
// Metres between joints along a wall and up it. 0 is none. Every other row is shifted by half.
uniform vec2 joints = vec2(0.0);
uniform float joint_dark = 0.4;
// How much blocks differ, and how much darker every other slab of a floor is.
uniform float blocks = 0.0;
uniform float checker = 0.0;
uniform float rough = 0.35;
uniform float sparkle = 0.5;
// Specks of metal, as in lapis.
uniform vec3 fleck : source_color = vec3(0.9, 0.66, 0.25);
uniform float flecks = 0.0;
// A pattern laid into the stone, by the UVs of the model.
uniform sampler2D inlay : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform vec3 inlay_color : source_color = vec3(0.83, 0.6, 0.24);
uniform float inlay_metal = 0.75;

// Its columns are not in line with any wall of a map.
const mat3 SKEW = mat3(vec3(0.74, 0.46, -0.49), vec3(-0.38, 0.89, 0.26), vec3(0.55, -0.01, 0.83));

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Noise all through the room, from a flat picture. Around 0, mostly within 0.25.
float through(vec3 at) {
	return (texture(grain, at.xy).g + texture(grain, at.yz + 0.37).g + texture(grain, at.zx + 0.71).g) / 3.0 - 0.498;
}

// A thin line where the noise is 0. Far away it gets fainter instead of shimmering.
float line(float noise, float width) {
	float pixel = fwidth(noise);
	return (1.0 - smoothstep(width * 0.3, width + pixel, abs(noise))) * width / (width + pixel);
}

void fragment() {
	vec2 spot = flat_spot(world_position, world_normal);
	bool wall = abs(world_normal.y) < 0.7;
	float pixel = max(fwidth(spot.x), fwidth(spot.y));
	vec3 inward = -normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) * 0.07 - world_normal * 0.03;

	float row = 0.0;
	vec2 cell = vec2(0.0);
	vec3 shift = vec3(0.0);
	float dark = 0.0;
	if (joints.y > 0.0) {
		vec2 along = spot;
		row = floor(spot.y / joints.y);
		if (wall) {
			along.x += mod(row, 2.0) * joints.x * 0.5;
		}
		dark = thin_lines(spot.y, joints.y, 0.007);
		if (joints.x > 0.0) {
			dark = max(dark, thin_lines(along.x, joints.x, 0.007));
			cell = vec2(floor(along.x / joints.x), row);
			// Each block was cut from another place.
			shift = blocks * vec3(hash(cell), hash(cell + 7.3), hash(cell + 3.1)) * 9.0;
		}
	}

	vec3 at = SKEW * (world_position + shift);
	float bend = through(at * veins * 0.35);
	float noise = through(at * veins + bend * 0.5);
	float inside = through(SKEW * (world_position + shift + inward) * veins * 1.7 + bend * 0.9 + 0.43);
	float fine = texture(grain, spot * 0.9).r;

	vec3 color = mix(base, deep, clamp(0.35 + inside * 3.2, 0.0, 1.0) * cloudy);
	float thread = line(noise, vein_width);
	float halo = (1.0 - smoothstep(0.0, vein_width * 7.0, abs(noise))) * 0.35;
	float under = line(inside, vein_width * 1.4) * 0.5;
	color = mix(color, vein, clamp((thread + halo) * (0.55 + 1.6 * clamp(bend + 0.22, 0.0, 0.5)) + under, 0.0, 1.0) * vein_share);
	color *= 1.0 + 0.05 * (fine - 0.5);
	if (blocks > 0.0) {
		color *= 1.0 + 0.10 * blocks * (hash(cell + 1.7) - 0.5);
	}
	if (checker > 0.0 && !wall) {
		color *= 1.0 - checker * mod(cell.x + cell.y, 2.0);
	}
	color *= COLOR.rgb;
	color *= 1.0 - dark * joint_dark;

	float near = clamp(1.3 - pixel * 110.0, 0.0, 1.0);
	float glint = 0.0;
	if (near > 0.0 && sparkle + flecks > 0.0) {
		vec2 grid = floor(spot * 70.0);
		float chance = hash(grid);
		vec2 inner = fract(spot * 70.0) - 0.5;
		float dot_of = (1.0 - smoothstep(0.2, 0.45, length(inner))) * near;
		float turned = sin(chance * 91.0 + dot(VIEW, vec3(23.0, 19.0, 29.0)) + world_position.x * 3.0);
		glint = dot_of * step(0.86, chance) * smoothstep(0.8, 1.0, turned) * sparkle;
		if (flecks > 0.0) {
			float gold = dot_of * step(1.0 - flecks * (0.6 + 3.0 * max(bend, 0.0)), hash(grid + 5.0));
			color = mix(color, fleck, gold * 0.85);
		}
	}
	color += glint * 0.22;

	float laid = texture(inlay, UV).r;
	color = mix(color, inlay_color * COLOR.rgb * (0.92 + 0.16 * fine), laid);
	ALBEDO = color;
	METALLIC = laid * inlay_metal;
	SPECULAR = 0.55;
	ROUGHNESS = clamp(mix(rough + 0.10 * (fine - 0.5) + dark * 0.4 - thread * 0.1, 0.36, laid), 0.04, 1.0);
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position);
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		RADIANCE = vec4(light.rgb, (1.0 - smoothstep(0.1, 0.6, light.w)) * within);
	}
}
