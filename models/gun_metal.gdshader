shader_type spatial;
// Any part of a gun: steel, aluminium, polymer, rubber. See gun_surface.gdshaderinc.

#include "gun_surface.gdshaderinc"

void vertex() {
	place = VERTEX;
	share = sides(NORMAL);
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	Skin skin = gun_skin(COLOR.rgb, length(VERTEX));
	ALBEDO = skin.color;
	METALLIC = skin.metallic;
	ROUGHNESS = skin.roughness;
	NORMAL = tilt(NORMAL, mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * skin.slope));
	AO = skin.ao;
	AO_LIGHT_AFFECT = 0.45;
}
