shader_type spatial;
// Flaky grey ash. Vertex colour red = in a crack, green = broken end, blue = a
// different number for every lump.
#include "cigarette_surface.gdshaderinc"

uniform vec3 light_color : source_color = vec3(0.70, 0.69, 0.665);
uniform vec3 mid_color : source_color = vec3(0.36, 0.35, 0.34);
uniform vec3 dark_color : source_color = vec3(0.085, 0.080, 0.078);

void vertex() {
	place = VERTEX * 1000.0 + floor(COLOR.b * 20.0) * 17.0;
	Z_CLIP_SCALE = z_clip;
}

float height(vec3 p) {
	return layered(p * vec3(1.1, 1.1, 1.7)) * 0.0005 + soft(p * 6.0) * 0.00004;
}

void fragment() {
	// The ash lies in thin layers across the cigarette.
	float layers = layered(place * vec3(0.55, 0.55, 1.9));
	float patches = layered(place * vec3(0.20, 0.20, 0.34) + 11.0);
	float grain = soft(place * 7.0);
	float split = cracks(place * vec3(0.20, 0.20, 0.27) + (layered(place * 0.6) - 0.5) * 0.55, 0.045);
	vec3 color = mix(mid_color, light_color, smoothstep(0.36, 0.60, layers * 0.45 + patches * 0.55));
	color = mix(color, dark_color, smoothstep(0.47, 0.34, patches * 0.65 + layers * 0.35) * 0.8);
	color *= 0.88 + 0.2 * grain;
	color = mix(color, dark_color * 0.6, smoothstep(0.80, 0.86, soft(place * 1.9 + 5.0)) * 0.7);
	color = mix(color, dark_color * 0.45, max(split * 0.85, smoothstep(0.25, 0.9, COLOR.r) * 0.85));
	color = mix(color, mix(dark_color, mid_color, layers) * 0.8, COLOR.g * 0.75);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
	float here = height(place);
	NORMAL = bumped(NORMAL, VERTEX, here, height(place + dFdx(place)), height(place + dFdy(place)));
}
