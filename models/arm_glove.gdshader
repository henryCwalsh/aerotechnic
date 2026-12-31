shader_type spatial;
// The glove and everything moulded or sewn onto it. art/arm_paint.py paints the
// panels, seams and folds; the grain and the knit are added here.
#include "arm_surface.gdshaderinc"

uniform sampler2D shape : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Red: how open, green: roughness, blue: leather or knit, alpha: folds at a joint.
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D knit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leather : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
// Of the pictures, in millimetres. PICTURE_WIDTH in art/arm_paint.py.
uniform vec2 picture_size = vec2(580.0, 290.0);
// The fine patterns repeat every 50 mm.
uniform float fine_repeats = 2.0;
// Moulded rubber hardly has any.
uniform float fine_strength : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	READ_PLACE
}

void fragment() {
	vec3 blend = sides(facing);
	vec4 mark = texture(marks, chart);
	float cloth = mark.b;
	vec4 loops = pattern(knit, place * fine_repeats, blend);
	vec4 grain = pattern(leather, place * fine_repeats, blend);
	// Folds deepen where a bent finger pushes the glove together, and open on its back.
	float deeper = mix(1.0, clamp(2.4 - 1.4 * stretched(VERTEX), 0.55, 1.9), mark.a);
	float open = clamp(1.0 - (1.0 - mark.r) * deeper, 0.0, 1.0);

	vec3 color = texture(paint, chart).rgb * tint;
	color *= mix(1.0, mix(0.74 + 0.34 * grain.w, 0.52 + 0.72 * loops.w, cloth), fine_strength);
	ALBEDO = color * mix(0.45, 1.0, COLOR.a);
	ROUGHNESS = clamp(mark.g + mix(0.16 * (0.6 - grain.w), 0.0, cloth), 0.15, 1.0);
	SPECULAR = mix(0.5, 0.25, cloth) * mix(0.35, 1.0, open);
	AO = COLOR.a * open;
	AO_LIGHT_AFFECT = 0.55;
	vec2 rise = painted_rise(texture(shape, chart).rg, picture_size) * deeper;
	rise += pattern_rise(mix(grain.xyz, loops.xyz, cloth)) * fine_strength;
	NORMAL = bumped(NORMAL, VERTEX, rise);
}
