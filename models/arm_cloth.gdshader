shader_type spatial;
// One plain surface: the sleeve, the strap and the moulded pads.
#include "arm_surface.gdshaderinc"
#include "player_rim.gdshaderinc"

uniform vec3 color : source_color = vec3(0.2);
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float repeats = 2.0;
uniform float bump_mm = 0.3;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float contrast : hint_range(0.0, 1.0) = 0.5;

void vertex() {
	READ_PLACE
}

float height(vec3 p, vec3 blend) {
	return three_way(detail, p * repeats, blend).r * bump_mm * 0.001;
}

void fragment() {
	vec3 blend = sides(facing);
	vec3 fine = three_way(detail, place * repeats, blend);
	float broad = three_way(detail, place * repeats * 0.35, blend).g;
	ALBEDO = color * mix(1.0, (0.55 + 0.7 * fine.r) * (0.8 + 0.4 * fine.b) * (0.75 + 0.5 * broad), contrast) * mix(0.4, 1.0, COLOR.a);
	ROUGHNESS = clamp(roughness + (broad - 0.5) * 0.25, 0.1, 1.0);
	SPECULAR = 0.35;
	NORMAL = bumped(NORMAL, VERTEX, height(place, blend), height(place + dFdx(place), blend), height(place + dFdy(place), blend));
	EMISSION = player_light(ALBEDO, NORMAL, VIEW, VERTEX);
}
