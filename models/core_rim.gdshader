shader_type spatial;
// The ring of a goal: it shines in the team's colour, with a gray back on the
// outside.

instance uniform vec3 color : source_color, instance_index(0) = vec3(1.0, 0.3, 0.2);
instance uniform vec3 flash_color : source_color, instance_index(1) = vec3(1.0);
instance uniform float flash : instance_index(2) = 0.0;
uniform vec3 body_color : source_color = vec3(0.17, 0.18, 0.20);

varying vec2 ring;

void vertex() {
	ring = UV;
}

float band(float at, float middle, float half_wide) {
	float blur = fwidth(at) + 0.0001;
	return 1.0 - smoothstep(half_wide - blur, half_wide + blur, abs(at - middle));
}

void fragment() {
	// ring.x goes around the opening, ring.y around the tube.
	float around = fract(ring.y);
	vec3 glow = mix(color, flash_color, smoothstep(0.0, 0.3, flash));
	float light = 1.0 - band(around, 0.5, 0.15);
	light *= 1.0 - 0.55 * (band(around, 0.25, 0.012) + band(around, 0.75, 0.012));
	float run = 0.85 + 0.15 * sin(ring.x * TAU * 6.0 - TIME * 2.4);
	ALBEDO = mix(body_color, glow * 0.4, light);
	ROUGHNESS = 0.55;
	EMISSION = mix(glow, vec3(1.0), 0.02 + 0.22 * clamp(flash, 0.0, 1.0)) * light * run * (1.1 + 1.0 * flash);
}
