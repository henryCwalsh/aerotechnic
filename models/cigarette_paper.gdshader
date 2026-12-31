shader_type spatial;
// Thin white paper: faint bands, fibres, a glued seam, and a scorched front.
#include "cigarette_surface.gdshaderinc"

uniform vec3 color : source_color = vec3(0.80, 0.78, 0.735);
// Length of the paper in millimetres before any of it has burnt.
uniform float full_length = 85.0;

varying float to_front;

void vertex() {
	place = VERTEX * 1000.0;
	// The node is squashed as it burns. This keeps the pattern as it was.
	float left = length(MODEL_MATRIX[2].xyz) / max(length(MODEL_MATRIX[0].xyz), 0.0001);
	to_front = (full_length + place.z) * left;
	place.z *= left;
	Z_CLIP_SCALE = z_clip;
}

float seam_side(vec3 p) {
	// Millimetres around the paper from the seam, which is up and to the left.
	vec2 way = normalize(vec2(-0.75, 0.66));
	return dot(p.xy, way) > 0.0 ? dot(p.xy, vec2(-way.y, way.x)) : 9.0;
}

float height(vec3 p) {
	float side = seam_side(p);
	return soft(p * vec3(2.2, 2.2, 1.2)) * 0.00003 + soft(p * vec3(6.0, 6.0, 3.0)) * 0.000012
			+ smoothstep(-0.06, 0.06, side) * smoothstep(1.6, 0.4, side) * 0.00005;
}

void fragment() {
	float band = sin(place.z * 5.2) * 0.5 + 0.5;
	float wide = smoothstep(0.80, 0.95, sin(place.z * 0.52) * 0.5 + 0.5);
	vec3 tint = color * (0.94 + 0.06 * band) * (1.0 - 0.09 * wide);
	tint *= 0.93 + 0.12 * layered(place * vec3(1.6, 1.6, 0.8));
	// Two layers at the seam let less light through.
	float side = seam_side(place);
	tint *= 1.0 - 0.09 * smoothstep(-0.05, 0.05, side) * smoothstep(1.3, 1.2, side);
	tint *= 1.0 - 0.30 * smoothstep(0.13, 0.0, abs(side));
	// Scorched near the fire: yellow, brown, then black, with a ragged border.
	float ragged = to_front + (layered(place * vec3(0.8, 0.8, 0.5)) - 0.5) * 3.4;
	tint = mix(tint, tint * vec3(0.93, 0.74, 0.44), smoothstep(6.5, 3.6, ragged));
	tint = mix(tint, vec3(0.20, 0.085, 0.03), smoothstep(4.4, 2.9, ragged));
	tint = mix(tint, vec3(0.018, 0.014, 0.012), smoothstep(3.1, 2.4, ragged));
	// A shadow right behind the tipping paper.
	tint *= 0.72 + 0.28 * smoothstep(0.0, 0.5, -place.z);
	ALBEDO = tint;
	ROUGHNESS = 0.88;
	SPECULAR = 0.3;
	float here = height(place);
	NORMAL = bumped(NORMAL, VERTEX, here, height(place + dFdx(place)), height(place + dFdy(place)));
}
