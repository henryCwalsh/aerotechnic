shader_type spatial;
// The white face of the filter: a dense bundle of fibres seen from the end.
#include "cigarette_surface.gdshaderinc"

uniform vec3 color : source_color = vec3(0.93, 0.90, 0.83);

void vertex() {
	place = VERTEX * 1000.0;
	Z_CLIP_SCALE = z_clip;
}

float fibres(vec3 p) {
	// Two crimped layers that cross each other.
	vec2 bent = p.xy + 0.5 * vec2(soft(p * 0.9), soft(p * 0.9 + 20.0));
	return soft(vec3(bent.x * 6.0, bent.y * 1.4, 1.0)) * 0.5 + soft(vec3(bent.x * 1.6, bent.y * 7.0, 9.0)) * 0.5;
}

void fragment() {
	float here = fibres(place);
	float rim = smoothstep(4.7, 3.7, length(place.xy));
	ALBEDO = color * (0.62 + 0.55 * here) * mix(0.55, 1.0, rim);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	NORMAL = bumped(NORMAL, VERTEX, here * 0.0002, fibres(place + dFdx(place)) * 0.0002, fibres(place + dFdy(place)) * 0.0002);
	BACKLIGHT = color * 0.15;
}
