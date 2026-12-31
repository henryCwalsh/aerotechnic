shader_type spatial;
// The sleeve. Its picture runs once around the arm: slope in red and green, how
// open the folds are in blue, and how bright the cloth is in alpha.
#include "arm_surface.gdshaderinc"
#include "player_rim.gdshaderinc"

uniform vec3 color : source_color = vec3(0.2);
uniform sampler2D shape : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
// SLEEVE_ROUND and the length of the sleeve in art/arm_paint.py.
uniform vec2 picture_size = vec2(285.0, 444.0);
// The weave repeats every 40 mm.
uniform float repeats = 2.5;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;

void vertex() {
	READ_PLACE
}

void fragment() {
	vec4 weave = pattern(detail, place * repeats, sides(facing));
	vec4 made = texture(shape, chart);
	ALBEDO = color * (made.a / 0.6) * (0.68 + 0.56 * weave.w) * mix(0.5, 1.0, COLOR.a * made.b);
	ROUGHNESS = roughness;
	SPECULAR = 0.3 * made.b;
	AO = COLOR.a * made.b;
	AO_LIGHT_AFFECT = 0.5;
	NORMAL = bumped(NORMAL, VERTEX, painted_rise(made.rg, picture_size) + pattern_rise(weave.xyz));
	EMISSION = player_light(ALBEDO, NORMAL, VIEW, VERTEX);
}
