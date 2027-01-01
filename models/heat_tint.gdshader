shader_type spatial;
// Bare steel that was hot: straw, then purple, then blue. Used by the railgun's rails.
// Vertex colour: red marks edges, green is how open the surface is to light, and
// blue is how hot this place gets.

#include "player_rim.gdshaderinc"

uniform vec3 steel : source_color = vec3(0.64, 0.635, 0.625);
uniform vec3 straw : source_color = vec3(0.72, 0.55, 0.30);
uniform vec3 purple : source_color = vec3(0.42, 0.27, 0.38);
uniform vec3 blue : source_color = vec3(0.24, 0.33, 0.50);
uniform float roughness : hint_range(0.0, 1.0) = 0.32;
uniform float bump : hint_range(0.0, 2.0) = 0.12;
// Repeats per metre.
uniform float detail_scale = 20.0;
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 place;

void vertex() {
	// Around the rail and along it. Stretched along it, like brushed metal.
	place = vec2(VERTEX.z * 0.25, abs(NORMAL.x) > 0.7 ? VERTEX.y : VERTEX.x);
	TANGENT = normalize(vec3(0.0, 0.0, 1.0) - NORMAL * NORMAL.z);
	BINORMAL = cross(NORMAL, TANGENT);
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	float grime = texture(surface, place * detail_scale * 0.35).g;
	float fine = texture(surface, place * detail_scale).g;
	// The colours run in uneven bands, never along a straight line.
	float heat = COLOR.b + (grime - 0.42) * 0.9 * COLOR.b;
	vec3 tint = mix(steel, straw, smoothstep(0.08, 0.35, heat));
	tint = mix(tint, purple, smoothstep(0.38, 0.62, heat));
	tint = mix(tint, blue, smoothstep(0.62, 0.88, heat));
	float worn = COLOR.r * smoothstep(0.38, 0.50, fine);
	ALBEDO = mix(tint * (0.8 + 0.45 * grime), steel * 1.15, worn * 0.7) * mix(0.4, 1.0, COLOR.g);
	METALLIC = 1.0;
	ROUGHNESS = clamp(roughness + (grime - 0.42) * 0.5 + (fine - 0.42) * 0.25, 0.08, 1.0);
	NORMAL_MAP = texture(surface_normal, place * detail_scale).rgb;
	NORMAL_MAP_DEPTH = bump;
	AO = COLOR.g * COLOR.g;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = player_light(ALBEDO, NORMAL, VIEW, VERTEX);
}
