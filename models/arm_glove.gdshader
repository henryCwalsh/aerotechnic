shader_type spatial;
// The glove and everything moulded or sewn onto it. art/arm_paint.py paints the
// panels, seams and folds; the grain and the knit are added here.
#include "arm_surface.gdshaderinc"

uniform sampler2D shape : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Red: how open, green: roughness, blue: which fine pattern, alpha: folds at a joint.
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D knit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leather : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
// Of the pictures, in millimetres. PICTURE_WIDTH in art/arm_paint.py.
uniform vec2 picture_size = vec2(405.0, 405.0);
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
	// Leather at 0, no fine pattern at 0.5, knit at 1.
	float leathery = clamp(1.0 - 2.0 * mark.b, 0.0, 1.0) * fine_strength;
	float knitted = clamp(2.0 * mark.b - 1.0, 0.0, 1.0) * fine_strength;
	vec4 loops = pattern(knit, place * fine_repeats, blend);
	vec4 grain = pattern(leather, place * fine_repeats, blend);
	// Folds deepen where a bent finger pushes the glove together, and open on its back.
	float deeper = mix(1.0, clamp(2.4 - 1.4 * stretched(VERTEX), 0.55, 1.9), mark.a);
	float open = clamp(1.0 - (1.0 - mark.r) * deeper, 0.0, 1.0);

	// Alpha is 0.8 on bare skin and 1 on the nails.
	vec4 color = texture(paint, chart);
	float skin = smoothstep(0.3, 0.7, color.a);
	float nail = smoothstep(0.84, 0.96, color.a);
	color.rgb *= tint * (1.0 - leathery * (0.26 - 0.34 * grain.w)) * (1.0 - knitted * (0.48 - 0.72 * loops.w));
	// Cloth has short fibres that catch the light along its outline.
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	color.rgb *= 1.0 + 0.9 * edge * edge * edge * (1.0 - skin) * (1.0 - leathery);
	// Light that comes out of skin in the shade is red.
	ALBEDO = color.rgb * mix(mix(vec3(0.45), vec3(0.55, 0.43, 0.38), skin), vec3(1.0), COLOR.a);
	BACKLIGHT = vec3(0.14, 0.042, 0.026) * skin * (1.0 - 0.6 * nail) * COLOR.a * open;
	ROUGHNESS = clamp(mark.g + 0.16 * (0.6 - grain.w) * leathery, 0.15, 1.0);
	SPECULAR = mix(mix(0.22, 0.5, leathery), 0.45, skin) * mix(0.35, 1.0, open);
	// A thin film of grease on the skin, and the polish of a nail.
	CLEARCOAT = (0.09 * skin + 0.45 * nail) * open;
	CLEARCOAT_ROUGHNESS = mix(0.38, 0.20, nail);
	AO = COLOR.a * open;
	AO_LIGHT_AFFECT = 0.55;
	vec2 rise = painted_rise(texture(shape, chart).rg, picture_size) * deeper;
	rise += pattern_rise(grain.xyz * leathery + loops.xyz * knitted);
	NORMAL = bumped(NORMAL, VERTEX, rise);
}
