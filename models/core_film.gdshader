shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// The energy in the opening of a goal, and the glow around its ring. Thin
// enough to see players through it.
#include "core_noise.gdshaderinc"

instance uniform vec3 color : source_color, instance_index(0) = vec3(1.0, 0.3, 0.2);
instance uniform vec3 flash_color : source_color, instance_index(1) = vec3(1.0);
instance uniform float flash : instance_index(2) = 0.0;
// In metres: half of the square, the opening, and half the tube.
instance uniform float reach : instance_index(3) = 4.0;
instance uniform float radius : instance_index(4) = 2.6;
instance uniform float rim : instance_index(5) = 0.22;

void fragment() {
	vec2 at = (UV - 0.5) * 2.0 * reach;
	float far = length(at);
	float share = far / radius;
	float lit = smoothstep(0.0, 0.3, flash);
	// Slow waves that are drawn towards the middle.
	float cloud = soft(vec3(at * 0.75, TIME * 0.22));
	float swirl = soft(vec3(at * 1.6 + cloud * 2.2, 5.0 + TIME * 0.4));
	float lines = 1.0 - smoothstep(0.0, 0.09, abs(swirl - 0.5));
	float rings = pow(0.5 + 0.5 * sin(far * 5.0 + TIME * 2.2 + cloud * 5.0), 6.0);
	float film = 0.035 + 0.07 * lines + 0.05 * rings;
	film *= 0.55 + 0.9 * share * share;
	film += 0.30 * pow(clamp(share, 0.0, 1.0), 9.0);
	film *= step(far, radius + rim) * (1.0 + 3.5 * flash);
	float outside = far - radius - rim;
	float around = exp(-max(outside, 0.0) * 3.0) * smoothstep(reach, reach * 0.8, far) * step(0.0, outside) * 0.38 * (1.0 + 1.2 * flash);
	vec3 glow = mix(color, flash_color, lit);
	float level = film + around;
	ALBEDO = mix(glow, vec3(1.0), 0.25 * lines + 0.1 * lit) * level * 1.1;
	ALPHA = clamp(level * 0.9, 0.0, 0.85);
}
