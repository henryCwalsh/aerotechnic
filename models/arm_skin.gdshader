shader_type spatial;
// Bare skin: pores, fine lines, veins and uneven colour.
#include "arm_surface.gdshaderinc"

uniform vec3 skin_color : source_color = vec3(0.72, 0.52, 0.41);
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	READ_PLACE
}

float vein(vec3 p, vec3 blend) {
	// The border between light and dark patches makes a branching line.
	float n = three_way(detail, p * vec3(0.9, 0.42, 0.9) + 0.37, blend).g;
	return 1.0 - smoothstep(0.0, 0.05, abs(n - 0.5));
}

float height(vec3 p, vec3 blend) {
	return three_way(detail, p * 3.2, blend).r * 0.00022 + vein(p, blend) * 0.00011;
}

void fragment() {
	vec3 blend = sides(facing);
	vec3 fine = three_way(detail, place * 3.2, blend);
	float broad = three_way(detail, place * 0.7, blend).g;
	float line = vein(place, blend);
	vec3 color = skin_color * mix(vec3(0.90, 0.80, 0.78), vec3(1.06, 1.05, 1.02), broad);
	color *= 0.86 + 0.2 * fine.b;
	color = mix(color, color * vec3(0.86, 0.93, 0.98), line * 0.35);
	// Freckles.
	float spot = smoothstep(0.80, 0.90, three_way(detail, place * 1.7 + 0.2, blend).b);
	color *= mix(vec3(1.0), vec3(0.80, 0.70, 0.62), spot * 0.7);
	ALBEDO = color * mix(0.6, 1.0, COLOR.a);
	ROUGHNESS = clamp(0.50 + (0.5 - fine.r) * 0.22 + (broad - 0.5) * 0.2, 0.2, 1.0);
	SPECULAR = 0.4;
	float here = height(place, blend);
	NORMAL = bumped(NORMAL, VERTEX, here, height(place + dFdx(place), blend), height(place + dFdy(place), blend));
	// A little red light bleeds through at the edges.
	RIM = 0.12;
	RIM_TINT = 0.8;
}
