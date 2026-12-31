shader_type spatial;
render_mode unshaded, shadows_disabled;
// Light behind the vents and around the hubs of the core.
#include "core_noise.gdshaderinc"

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
uniform float strength = 1.0;
uniform float z_clip : hint_range(0.01, 1.0) = 1.0;

varying vec3 place;

void vertex() {
	place = VERTEX;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	// A brighter patch runs around, so the light never stands still.
	float run = soft(place * 9.0 + vec3(0.0, TIME * 0.9, TIME * 0.4));
	float level = 0.70 + 0.45 * run + 0.30 * heartbeat(TIME);
	ALBEDO = mix(tint * sqrt(tint), vec3(1.0), 0.35 * smoothstep(0.55, 0.85, run)) * level * strength;
}
