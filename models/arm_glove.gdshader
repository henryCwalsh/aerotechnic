shader_type spatial;
// Knit back and leather palm, joined by a stitched seam along each finger.
#include "arm_surface.gdshaderinc"

uniform vec3 knit_color : source_color = vec3(0.16, 0.165, 0.175);
uniform vec3 leather_color : source_color = vec3(0.09, 0.085, 0.08);
uniform vec3 thread_color : source_color = vec3(0.34, 0.34, 0.33);
uniform sampler2D knit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leather : filter_linear_mipmap_anisotropic, repeat_enable;
// Height of the seam on the side of a finger, in millimetres.
uniform float seam = -1.5;

void vertex() {
	READ_PLACE
}

float along_seam(vec3 p) {
	return dot(p, vec3(0.35, 1.0, 0.0)) * 100.0;
}

float stitches(vec3 p, float level) {
	float row = 1.0 - smoothstep(0.30, 0.50, abs(level - 1.7));
	return row * smoothstep(0.18, 0.32, abs(fract(along_seam(p) / 2.6) - 0.5));
}

float height(vec3 p, float level, vec3 blend) {
	float soft = three_way(knit, p * 1.9, blend).r * 0.00030;
	float hide = three_way(leather, p * 2.2, blend).r * 0.00026 + 0.00035;
	float h = mix(hide, soft, smoothstep(-0.25, 0.25, level));
	h -= exp(-level * level * 6.0) * 0.0005;
	return h + stitches(p, level) * 0.00035;
}

void fragment() {
	vec3 blend = sides(facing);
	float level = height_on_finger - seam;
	float cloth = smoothstep(-0.2, 0.2, level);
	vec3 k = three_way(knit, place * 1.9, blend);
	vec3 l = three_way(leather, place * 2.2, blend);
	float broad = three_way(leather, place * 0.8, blend).g;
	vec3 color = mix(leather_color * (0.65 + 0.7 * l.b) * (0.8 + 0.4 * l.r), knit_color * (0.45 + 0.75 * k.r) * (0.85 + 0.3 * k.b), cloth);
	color *= 0.8 + 0.4 * broad;
	// Worn paler where the leather rubs.
	color = mix(color, leather_color * 1.9, (1.0 - cloth) * smoothstep(0.58, 0.8, broad) * l.r * 0.5);
	color *= 1.0 - 0.5 * exp(-level * level * 5.0);
	color = mix(color, thread_color, stitches(place, level) * 0.8);
	ALBEDO = color * mix(0.35, 1.0, COLOR.a);
	ROUGHNESS = mix(0.52 + (0.5 - l.r) * 0.25 + (broad - 0.5) * 0.25, 0.92, cloth);
	SPECULAR = mix(0.45, 0.25, cloth);
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.4;
	vec3 px = dFdx(place);
	vec3 py = dFdy(place);
	float here = height(place, level, blend);
	NORMAL = bumped(NORMAL, VERTEX, here, height(place + px, level + dFdx(level), blend), height(place + py, level + dFdy(level), blend));
}
