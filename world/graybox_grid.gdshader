shader_type spatial;
// Every block of every map. Concrete, sheet metal, timber or marker paint, with
// 1 metre grid lines, so size and speed are easy to judge. Everything is placed
// by where it is in the world, so it lines up from one block to the next.

#include "res://world/atmosphere/light_volume.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.55);
// Surfaces.Kind
uniform int kind = 0;
// Of a box, in metres. Zero for other shapes, which have no bright edges.
uniform vec3 half_size = vec3(0.0);
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

const int METAL = 1;
const int WOOD = 2;
const int MARKER = 3;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 own_position;

void vertex() {
	own_position = VERTEX;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Lines every so many metres. Fades out far away instead of shimmering.
float lines(vec2 point, vec2 every, float width) {
	vec2 at = point / every;
	vec2 pixel = fwidth(point);
	vec2 edge = abs(fract(at - 0.5) - 0.5) * every;
	vec2 line = 1.0 - smoothstep(vec2(width), vec2(width) + pixel * 1.5, edge);
	vec2 near = clamp(1.0 - pixel / every * 2.0, vec2(0.0), vec2(1.0));
	return max(line.x * near.x, line.y * near.y);
}

void fragment() {
	vec3 facing = abs(world_normal);
	// The two directions along the surface.
	vec2 point = world_position.xz;
	vec3 right = vec3(1.0, 0.0, 0.0);
	vec3 up = vec3(0.0, 0.0, 1.0);
	bool wall = true;
	if (facing.x > facing.y && facing.x > facing.z) {
		point = world_position.zy;
		right = vec3(0.0, 0.0, 1.0);
		up = vec3(0.0, 1.0, 0.0);
	} else if (facing.z > facing.y) {
		point = world_position.xy;
		up = vec3(0.0, 1.0, 0.0);
	} else {
		wall = false;
	}

	float broad = texture(grain, point * 0.043).g;
	float middle = texture(grain, point * 0.31 + 0.37).g;
	float fine = texture(grain, point * 0.9).r;
	vec3 bump = texture(grain_normal, point * 0.9).xyz * 2.0 - 1.0;

	vec3 color = base_color;
	float rough = 0.82;
	float metal = 0.0;
	float depth = 0.10;
	float grid = lines(point, vec2(1.0), 0.008) * 0.17;
	if (kind == METAL) {
		// Sheets, brushed along their length.
		float brushed = texture(grain, point * 0.8).b;
		rough = 0.50 + 0.16 * (brushed - 0.5);
		metal = 0.35;
		depth = 0.03;
		color *= 0.95 + 0.10 * brushed;
	} else if (kind == WOOD) {
		// Boards of a quarter metre.
		float board = floor(point.y * 4.0);
		float strand = texture(grain, vec2(point.x * 0.35 + board * 0.37, point.y * 1.1)).b;
		color *= 0.90 + 0.14 * strand + 0.07 * (fract(sin(board * 12.99) * 43758.5) - 0.5);
		grid = max(grid, lines(vec2(0.5, point.y), vec2(1000.0, 0.25), 0.004) * 0.28);
		rough = 0.74;
	} else if (kind == MARKER) {
		rough = 0.55;
		depth = 0.04;
	} else {
		// Cast in panels of 4 by 2 metres, with the holes of the bolts.
		vec2 panel = wall ? vec2(4.0, 2.0) : vec2(4.0);
		grid = max(grid, lines(point, panel, 0.014) * 0.5);
		vec2 bolt = abs(fract(point / panel) - 0.5) * panel - (panel * 0.5 - 0.5);
		float away = length(bolt);
		float pixel = max(fwidth(point.x), fwidth(point.y));
		if (wall) {
			grid = max(grid, (1.0 - smoothstep(0.03, 0.03 + pixel * 1.5, away)) * 0.5 * clamp(1.0 - pixel * 20.0, 0.0, 1.0));
		}
		color *= 1.0 + 0.10 * (fine - 0.5);
	}
	// Large, soft changes, so that a long wall is not one flat colour.
	color *= 1.0 + 0.11 * (broad - 0.5) + 0.07 * (middle - 0.5);
	color *= 1.0 - grid;
	rough += 0.16 * (middle - 0.5) + 0.12 * (fine - 0.5);

	if (half_size.x > 0.0) {
		// Edges catch the light, one and a half centimetres wide.
		vec3 to_side = half_size - abs(own_position);
		float nearest = min(to_side.x, min(to_side.y, to_side.z));
		float farthest = max(to_side.x, max(to_side.y, to_side.z));
		float edge = to_side.x + to_side.y + to_side.z - nearest - farthest;
		float pixel = max(length(dFdx(own_position)), length(dFdy(own_position)));
		float shine = (1.0 - smoothstep(0.012, 0.012 + pixel, edge)) * clamp(0.03 / pixel, 0.0, 1.0);
		color = mix(color, color * 1.35 + 0.04, shine * (0.6 + fine * 0.5));
		rough -= 0.2 * shine;
	}

	ALBEDO = color;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.3, 0.98);
	float close = clamp(1.0 + VERTEX.z / 30.0, 0.0, 1.0);
	vec3 bent = normalize(world_normal + (right * bump.x + up * bump.y) * depth * close);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);

	if (light_volume_on > 0.5) {
		vec4 light = light_at(world_position, bent);
		IRRADIANCE = vec4(light.rgb, 1.0);
		// Under a roof there is no sky to mirror.
		RADIANCE = vec4(light.rgb, 1.0 - smoothstep(0.1, 0.6, light.w));
	}
}
