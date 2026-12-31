shader_type spatial;
render_mode unshaded, shadows_disabled;
// The bright middle of the core: slow plasma with thin veins of light.
#include "core_noise.gdshaderinc"

// The colour of the glow, set per mesh. A core in play takes a team's colour.
instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
uniform float strength = 1.0;
uniform float z_clip : hint_range(0.01, 1.0) = 1.0;

varying vec3 place;

void vertex() {
	place = normalize(VERTEX);
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	vec3 drift = vec3(TIME * 0.22, -TIME * 0.31, TIME * 0.17);
	float big = soft(place * 2.6 + drift);
	float small = soft(place * 6.5 - drift * 2.3 + big * 2.5);
	// Bright where the noise crosses its middle, which makes long thin lines.
	float veins = 1.0 - smoothstep(0.0, 0.17, abs(small - 0.5));
	float wide = 1.0 - smoothstep(0.0, 0.35, abs(big - 0.5));
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float beat = heartbeat(TIME);
	float heat = 0.10 + 0.40 * facing * facing + 0.55 * veins * wide + 0.20 * beat;
	vec3 deep = tint * tint * 0.95;
	vec3 color = mix(deep, tint * 1.5, smoothstep(0.1, 0.55, heat));
	color = mix(color, vec3(1.9, 1.85, 1.75), smoothstep(0.55, 1.15, heat));
	ALBEDO = color * (0.95 + 0.25 * beat) * strength;
}
