shader_type spatial;
// Weapon surface like worn_metal.gdshader, with ornaments cut into it. Their
// ground is dark, and what stands is polished.
// Vertex colour red marks edges, green is how open the surface is to light.

#include "player_rim.gdshaderinc"

uniform vec3 finish_color : source_color = vec3(0.9, 0.6, 0.2);
uniform float finish_metallic : hint_range(0.0, 1.0) = 1.0;
uniform float finish_roughness : hint_range(0.0, 1.0) = 0.3;
uniform vec3 worn_color : source_color = vec3(1.0, 0.8, 0.45);
uniform float worn_metallic : hint_range(0.0, 1.0) = 1.0;
uniform float worn_roughness : hint_range(0.0, 1.0) = 0.2;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float bump : hint_range(0.0, 2.0) = 0.1;
// Repeats per metre.
uniform float detail_scale = 14.0;
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
uniform vec3 ground_color : source_color = vec3(0.1, 0.05, 0.02);
uniform float cut_depth : hint_range(0.0, 2.0) = 1.0;
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Red and green: slope along the barrel and across. Blue: how deep it is cut.
uniform sampler2D engraving : filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 place;
varying vec3 blend;

void vertex() {
	place = VERTEX;
	blend = pow(abs(NORMAL), vec3(6.0));
	blend /= dot(blend, vec3(1.0));
	// Along the barrel, and up on both sides.
	vec3 along = vec3(0.0, 0.0, -1.0) + vec3(0.0, 0.002, 0.0);
	TANGENT = normalize(along - NORMAL * dot(along, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT) * (NORMAL.x < -0.01 ? -1.0 : 1.0);
	Z_CLIP_SCALE = z_clip;
}

vec3 three_way(sampler2D image, float scale) {
	return texture(image, place.zy * scale).rgb * blend.x
			+ texture(image, place.xz * scale).rgb * blend.y
			+ texture(image, place.xy * scale).rgb * blend.z;
}

void fragment() {
	float grime = three_way(surface, detail_scale * 0.35).g;
	float fine = three_way(surface, detail_scale).g;
	vec3 ornament = texture(engraving, UV).rgb;
	float ground = ornament.b;
	float worn = smoothstep(1.05 - wear, 1.35 - wear, COLOR.r * 0.75 + (fine + grime) * 0.55 - 0.05) * COLOR.r;
	vec3 metal = mix(finish_color * (0.75 + 0.6 * grime), worn_color, worn);
	ALBEDO = mix(metal, ground_color * (0.6 + 0.8 * fine), ground) * mix(0.45, 1.0, COLOR.g);
	METALLIC = mix(mix(finish_metallic, worn_metallic, worn), 0.5, ground);
	ROUGHNESS = clamp(mix(mix(finish_roughness + (grime - 0.42) * 0.55, worn_roughness, worn), 0.75, ground), 0.05, 1.0);
	vec2 slope = (three_way(surface_normal, detail_scale).rg * 2.0 - 1.0) * bump + (ornament.rg * 2.0 - 1.0) * cut_depth;
	NORMAL_MAP = vec3(slope * 0.5 + 0.5, 1.0);
	AO = COLOR.g * COLOR.g * (1.0 - 0.5 * ground);
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = player_light(ALBEDO, NORMAL, VIEW, VERTEX);
}
