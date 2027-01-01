shader_type spatial;
// Copper of the railgun: the coils and the inner faces of the rails. Plain metal
// at rest, and lit from back to front while the gun charges.
// Vertex colour: red marks edges, green is how open the surface is to light, and
// blue is when this place lights up. Alpha 0 is dark glass instead of copper.

// 0 is at rest and dark, 1 is ready to fire. Set per mesh, so every gun has its own.
instance uniform float charge : hint_range(0.0, 1.0), instance_index(0) = 0.0;
uniform vec3 copper : source_color = vec3(0.74, 0.40, 0.26);
uniform vec3 light : source_color = vec3(0.04, 0.48, 1.0);
uniform float strength = 2.4;
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;

varying float lit;
varying vec2 place;

void vertex() {
	float now = charge * 1.18 - COLOR.b;
	// A short flare as each one comes on, and a fast hum after it.
	lit = smoothstep(0.0, 0.17, now) * (1.0 + 0.7 * exp(-abs(now - 0.12) * 14.0) + 0.06 * sin(TIME * 47.0 + COLOR.b * 21.0));
	place = VERTEX.zy + VERTEX.xx * 0.7;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	float grime = texture(surface, place * 14.0).g;
	ALBEDO = mix(vec3(0.02, 0.025, 0.035), copper * (0.65 + 0.7 * grime) * mix(0.35, 1.0, COLOR.g), COLOR.a);
	METALLIC = COLOR.a;
	ROUGHNESS = mix(0.12, clamp(0.36 + (grime - 0.42) * 0.6, 0.1, 1.0), COLOR.a);
	AO = COLOR.g * COLOR.g;
	AO_LIGHT_AFFECT = 0.45;
	// Hottest in the middle of each turn, deep blue in the grooves between them.
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float heat = facing * facing * mix(1.0, 0.45, COLOR.r) * mix(0.4, 1.0, COLOR.g);
	EMISSION = mix(light * 0.5, light + vec3(0.12, 0.22, 0.10), heat) * lit * strength;
}
