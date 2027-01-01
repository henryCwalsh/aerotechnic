shader_type spatial;
// Steel of the blades, painted in pictures of its own. Fine scratches and
// fingerprints go on top, the same as on the guns.

#include "gun_surface.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Red: how open to light, green: roughness, blue: metallic.
uniform sampler2D picture_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D picture_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float picture_bump : hint_range(0.0, 2.0) = 0.35;

void vertex() {
	place = VERTEX;
	share = sides(NORMAL);
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	vec3 part = max(share - 0.06, 0.0);
	part /= part.x + part.y + part.z;
	vec3 orm = texture(picture_orm, UV).rgb;
	vec4 broad = three_way(marks, BROAD, part);
	vec4 cuts = three_way(scratches, SCRATCH, part);
	vec4 coat = three_way(grain, detail_scale, part);
	float busy = 0.35 + 0.65 * smoothstep(0.3, 0.9, broad.r);
	float bare = clamp(max(cuts.b * 0.35, cuts.a * 0.8) * busy * scratched, 0.0, 1.0);

	ALBEDO = mix(texture(picture, UV).rgb * finish_color * (1.0 + (coat.b - 0.5) * 2.0 * tone), worn_color, bare);
	METALLIC = mix(orm.b, worn_metallic, bare);
	float rough = mix(orm.g + (coat.a - 0.5) * 0.3 + (0.5 - broad.r) * 0.12, worn_roughness, bare);
	ROUGHNESS = clamp(mix(rough, 0.42, broad.b * smudged), 0.08, 1.0);
	AO = orm.r;
	vec2 bend = (texture(picture_normal, UV).rg * 2.0 - 1.0) * picture_bump;
	vec3 slope = lean(coat.rg, part) * bump + lean(cuts.rg, part) * scratched * busy * 0.5;
	NORMAL = tilt(NORMAL, mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * slope) - TANGENT * bend.x - BINORMAL * bend.y);
}
