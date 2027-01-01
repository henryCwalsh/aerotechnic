shader_type spatial;
// Polished metal like gun_metal.gdshader, with ornaments cut into it. Their
// ground is dark, and what stands is polished.

#include "gun_surface.gdshaderinc"

uniform vec3 ground_color : source_color = vec3(0.1, 0.05, 0.02);
uniform float cut_depth : hint_range(0.0, 2.0) = 1.0;
// Red and green: slope along the barrel and across. Blue: how deep it is cut.
uniform sampler2D engraving : filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	place = VERTEX;
	share = sides(NORMAL);
	// Along the barrel, and up on both sides.
	vec3 along = vec3(0.0, 0.0, -1.0) + vec3(0.0, 0.002, 0.0);
	TANGENT = normalize(along - NORMAL * dot(along, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT) * (NORMAL.x < -0.01 ? -1.0 : 1.0);
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	Skin skin = gun_skin(COLOR.rgb, length(VERTEX));
	vec3 ornament = texture(engraving, UV).rgb;
	float ground = ornament.b;
	vec2 cut = (ornament.rg * 2.0 - 1.0) * cut_depth;
	ALBEDO = mix(skin.color, ground_color, ground);
	METALLIC = mix(skin.metallic, 0.5, ground);
	ROUGHNESS = mix(skin.roughness, 0.75, ground);
	NORMAL = tilt(NORMAL, mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * skin.slope) - TANGENT * cut.x - BINORMAL * cut.y);
	AO = skin.ao * (1.0 - 0.5 * ground);
	AO_LIGHT_AFFECT = 0.45;
}
