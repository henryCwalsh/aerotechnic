shader_type spatial;
// Weapon surface with a finish that wears off at the edges.
// Vertex colour red marks edges, green is how open the surface is to light.

#include "player_rim.gdshaderinc"

uniform vec3 finish_color : source_color = vec3(0.1);
uniform float finish_metallic : hint_range(0.0, 1.0) = 0.5;
uniform float finish_roughness : hint_range(0.0, 1.0) = 0.5;
uniform vec3 worn_color : source_color = vec3(0.6);
uniform float worn_metallic : hint_range(0.0, 1.0) = 1.0;
uniform float worn_roughness : hint_range(0.0, 1.0) = 0.3;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float bump : hint_range(0.0, 2.0) = 0.4;
// Repeats per metre.
uniform float detail_scale = 14.0;
// In metres. Moves the seam of the texture, which is at the origin, off a big flat side.
uniform vec3 detail_shift = vec3(0.0);
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 place;
varying vec3 blend;

void vertex() {
	place = VERTEX + detail_shift;
	blend = pow(abs(NORMAL), vec3(6.0));
	blend /= dot(blend, vec3(1.0));
	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * abs(NORMAL.x) + vec3(1.0, 0.0, 0.0) * (abs(NORMAL.y) + abs(NORMAL.z)));
	BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * (abs(NORMAL.x) + abs(NORMAL.z)) + vec3(0.0, 0.0, -1.0) * abs(NORMAL.y));
	Z_CLIP_SCALE = z_clip;
}

vec3 three_way(sampler2D image, float scale) {
	return texture(image, place.zy * scale).rgb * blend.x
			+ texture(image, place.xz * scale).rgb * blend.y
			+ texture(image, place.xy * scale).rgb * blend.z;
}

void fragment() {
	// At the rim of tiny triangles they can come out far above 1, which sparkles.
	float edge = clamp(COLOR.r, 0.0, 1.0);
	float open = clamp(COLOR.g, 0.0, 1.0);
	float grime = three_way(surface, detail_scale * 0.35).g;
	float fine = three_way(surface, detail_scale).g;
	float worn = smoothstep(1.05 - wear, 1.35 - wear, edge * 0.75 + (fine + grime) * 0.55 - 0.05) * edge;
	ALBEDO = mix(finish_color * (0.75 + 0.6 * grime), worn_color, worn) * mix(0.45, 1.0, open);
	METALLIC = mix(finish_metallic, worn_metallic, worn);
	ROUGHNESS = clamp(mix(finish_roughness + (grime - 0.42) * 0.55, worn_roughness, worn), 0.05, 1.0);
	NORMAL_MAP = three_way(surface_normal, detail_scale);
	NORMAL_MAP_DEPTH = bump * (1.0 - 0.7 * worn);
	AO = open * open;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = player_light(ALBEDO, NORMAL, VIEW, VERTEX);
}
