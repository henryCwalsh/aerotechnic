shader_type spatial;
// Cork-patterned paper around the filter, with a thin double gold ring.
#include "cigarette_surface.gdshaderinc"

uniform vec3 cork_color : source_color = vec3(0.72, 0.38, 0.13);
uniform vec3 gold_color : source_color = vec3(1.0, 0.74, 0.26);

void vertex() {
	place = VERTEX * 1000.0;
	Z_CLIP_SCALE = z_clip;
}

float height(vec3 p) {
	return soft(p * vec3(3.0, 3.0, 2.0)) * 0.000022;
}

void fragment() {
	float broad = layered(place * vec3(0.7, 0.7, 0.45));
	vec3 color = cork_color * (0.80 + 0.42 * broad);
	// Fine speckles, stretched a little along the cigarette, light and dark.
	float dark = smoothstep(0.66, 0.76, soft(place * vec3(3.4, 3.4, 1.9)));
	float tiny = smoothstep(0.70, 0.80, soft(place * vec3(7.5, 7.5, 5.0) + 31.0));
	float light = smoothstep(0.68, 0.80, soft(place * vec3(2.6, 2.6, 1.5) + 63.0));
	color = mix(color, vec3(0.90, 0.62, 0.32), light * 0.6);
	color = mix(color, vec3(0.33, 0.13, 0.035), dark * 0.7);
	color = mix(color, vec3(0.28, 0.11, 0.03), tiny * 0.5);
	float along = -place.z;
	float fuzz = fwidth(along);
	float ring = smoothstep(0.50 + fuzz, 0.50, abs(along - 25.2)) + smoothstep(0.24 + fuzz, 0.24, abs(along - 26.7));
	ring *= step(0.5, along);
	// The cut edge at the end of the paper.
	color *= 1.0 - 0.35 * smoothstep(29.6, 30.0, along);
	// Darker where the lip rolls in to the filter face.
	color *= mix(0.55, 1.0, smoothstep(4.7, 5.05, length(place.xy)));
	ALBEDO = mix(color, gold_color, ring);
	METALLIC = ring * 0.4;
	ROUGHNESS = mix(0.62 + 0.15 * broad, 0.27, ring);
	SPECULAR = 0.4;
	float here = height(place);
	NORMAL = bumped(NORMAL, VERTEX, here, height(place + dFdx(place)), height(place + dFdy(place)));
}
