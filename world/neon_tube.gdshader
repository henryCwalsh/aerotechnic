shader_type spatial;
render_mode unshaded;
// Neon tubes, light bars and paper lanterns of Neon Ward: almost white where the light
// comes straight at you, in full colour towards the edge. The glow around them comes
// from the mood of the map, and takes the colour from here.

uniform vec3 tint : source_color = vec3(1.0);
uniform float strength = 2.0;
// Share of white in the hottest part.
uniform float white = 0.35;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	// One over the radius in metres: thin tubes are above 30, lanterns near 5, bars 0.
	float bend = length(fwidth(NORMAL)) / max(length(fwidth(VERTEX)), 1e-5);
	float lantern = smoothstep(1.5, 3.0, bend) * (1.0 - smoothstep(9.0, 16.0, bend));
	float hot = smoothstep(0.25, 0.95, facing);
	// A flat face is one brightness from edge to edge, so it takes less to dazzle.
	float flat_ = 1.0 - smoothstep(0.2, 1.0, bend);
	// Of a lantern only the lamp inside is that hot. Large faces must not blind.
	float shine = mix(mix(0.45, 1.25, hot), mix(0.18, 0.42, hot * hot), lantern);
	shine = mix(shine, 0.6, flat_);
	vec3 color = mix(tint, vec3(1.0), white * hot * (1.0 - 0.5 * max(lantern, flat_)));
	// A line thinner than a dot would sparkle, so it is calmer far away.
	float far = smoothstep(25.0, 90.0, length(VERTEX));
	ALBEDO = color * COLOR.rgb * strength * shine * mix(1.0, 0.7, far);
}
