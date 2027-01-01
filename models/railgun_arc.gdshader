shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// The light between the rails of the railgun: a haze with thin arcs that jump
// from rail to rail. Nothing is drawn while the gun is at rest.
// Vertex colour blue is when this place lights up.

// The same as in railgun_charge.gdshader.
instance uniform float charge : hint_range(0.0, 1.0), instance_index(0) = 0.0;
uniform vec3 light : source_color = vec3(0.04, 0.48, 1.0);
uniform float strength = 1.0;
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
// Middle of the gap and half of its height, as in art/railgun.py.
uniform float bore = 0.082;
uniform float gap = 0.015;

varying vec2 place;
varying float lit;

void vertex() {
	place = vec2(-VERTEX.z / gap, (VERTEX.y - bore) / gap);
	// Fades out before the muzzle.
	lit = smoothstep(0.0, 0.17, charge * 1.18 - COLOR.b) * smoothstep(-0.760, -0.715, VERTEX.z);
	if (charge < 0.001) {
		VERTEX = vec3(0.0);
	}
	Z_CLIP_SCALE = z_clip;
}

// A thin crooked line from the lower to the upper rail, somewhere new every beat.
float arc(float seed, float speed) {
	float beat = floor(TIME * speed + seed);
	float cell = floor((place.x + seed * 3.0) / 6.0);
	float at = fract(sin(cell * 12.99 + beat * 78.23 + seed) * 4375.85);
	float bend = sin(place.y * 3.1 + at * 40.0) * 0.55 + sin(place.y * 9.7 + at * 70.0) * 0.22;
	float off = abs(fract((place.x + seed * 3.0) / 6.0) * 6.0 - 1.2 - at * 3.6 - bend);
	return step(0.45, at) * (0.028 / (off * off + 0.018)) * smoothstep(1.2, 0.5, off);
}

void fragment() {
	// Brightest along the rails.
	float haze = 0.16 + 0.34 * place.y * place.y;
	haze *= 0.85 + 0.15 * sin(place.x * 0.7 - TIME * 31.0);
	float arcs = arc(0.0, 17.0) + arc(0.37, 23.0);
	ALBEDO = (light * haze + mix(light, vec3(1.0), 0.6) * arcs * 0.9) * lit * strength;
}
