shader_type spatial;
// The machined cage of the core. The energy inside shines on every surface that
// looks inwards, without a real light.
// Vertex colour red marks edges, green is how open the surface is to light.
#include "core_noise.gdshaderinc"

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
uniform vec3 finish_color : source_color = vec3(0.3);
uniform float finish_metallic : hint_range(0.0, 1.0) = 0.8;
uniform float finish_roughness : hint_range(0.0, 1.0) = 0.4;
uniform vec3 worn_color : source_color = vec3(0.8);
uniform float worn_roughness : hint_range(0.0, 1.0) = 0.25;
uniform float wear : hint_range(0.0, 1.0) = 0.6;
uniform float bump : hint_range(0.0, 2.0) = 0.2;
// Repeats per metre.
uniform float detail_scale = 7.0;
uniform float spill = 1.0;
// 0 is a clean polish, without the pattern of the texture.
uniform float grimy : hint_range(0.0, 1.0) = 1.0;
// Turns per second around its own Y. Only for the rings inside.
uniform float spin = 0.0;
uniform float z_clip : hint_range(0.01, 1.0) = 1.0;
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 place;
varying vec3 blend;
varying float lit;

void vertex() {
	place = VERTEX;
	blend = pow(abs(NORMAL), vec3(6.0));
	blend /= dot(blend, vec3(1.0));
	float far = length(VERTEX);
	float inwards = dot(NORMAL, -VERTEX / far);
	lit = smoothstep(-0.35, 0.9, inwards) * smoothstep(0.29, 0.17, far);
	float turn = TIME * spin * TAU;
	mat3 turned = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn)));
	TANGENT = turned * normalize(vec3(0.0, 0.0, -1.0) * abs(NORMAL.x) + vec3(1.0, 0.0, 0.0) * (abs(NORMAL.y) + abs(NORMAL.z)));
	BINORMAL = turned * normalize(vec3(0.0, 1.0, 0.0) * (abs(NORMAL.x) + abs(NORMAL.z)) + vec3(0.0, 0.0, -1.0) * abs(NORMAL.y));
	NORMAL = turned * NORMAL;
	VERTEX = turned * VERTEX;
	Z_CLIP_SCALE = z_clip;
}

vec3 three_way(sampler2D image, float scale) {
	return texture(image, place.zy * scale).rgb * blend.x
			+ texture(image, place.xz * scale).rgb * blend.y
			+ texture(image, place.xy * scale).rgb * blend.z;
}

void fragment() {
	float grime = three_way(surface, detail_scale * 0.35).g;
	grime = mix(0.42, grime, grimy);
	float fine = three_way(surface, detail_scale).g;
	fine = mix(0.42, fine, grimy);
	float worn = smoothstep(1.05 - wear, 1.35 - wear, COLOR.r * 0.75 + (fine + grime) * 0.55 - 0.05) * smoothstep(0.45, 1.0, COLOR.r);
	ALBEDO = mix(finish_color * (0.75 + 0.6 * grime), worn_color, worn) * mix(0.4, 1.0, COLOR.g);
	METALLIC = mix(finish_metallic, 1.0, worn);
	ROUGHNESS = clamp(mix(finish_roughness + (grime - 0.42) * 0.55, worn_roughness, worn), 0.08, 1.0);
	NORMAL_MAP = three_way(surface_normal, detail_scale);
	NORMAL_MAP_DEPTH = bump * (1.0 - 0.7 * worn);
	AO = COLOR.g * COLOR.g;
	AO_LIGHT_AFFECT = 0.4;
	EMISSION = tint * lit * spill * (0.8 + 0.35 * heartbeat(TIME)) * (0.7 + 0.6 * fine);
}
