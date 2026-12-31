shader_type spatial;
// The burning front. Vertex colour red = deep in the coal.
#include "cigarette_surface.gdshaderinc"

// Set per mesh with set_instance_shader_parameter. 0 is a dim, deep red, 1 is a blaze during a puff.
instance uniform float glow : hint_range(0.0, 1.0) = 0.25;
uniform float strength = 1.0;

void vertex() {
	place = VERTEX * 1000.0;
	Z_CLIP_SCALE = z_clip;
}

float height(vec3 p) {
	return layered(p * 1.3) * 0.0008;
}

void fragment() {
	// Hot spots creep over the coal, and the whole of it flickers.
	float speed = TIME * mix(0.5, 1.6, glow);
	float spots = layered(place * 0.75 + vec3(0.0, speed * 0.35, speed));
	float quick = soft(place * 1.7 + vec3(speed * 1.3, 0.0, -speed * 2.1));
	float flicker = 0.92 + 0.08 * sin(TIME * 11.0) * sin(TIME * 7.3 + 1.0);
	float heat = smoothstep(0.24, 0.72, spots * 0.7 + quick * 0.3 + (COLOR.r - 0.5) * 0.25 + glow * 0.16);
	// Flakes of ash and coal on top, which burn away in a puff.
	float grain = layered(place * 1.5 + 40.0);
	float crust = smoothstep(0.53, 0.60, grain) * mix(0.85, 0.35, glow);
	float split = cracks(place * 0.62 + (grain - 0.5) * 0.8, 0.12);
	crust *= 1.0 - split;
	// Charred towards the paper, with a ragged border.
	float char_edge = smoothstep(0.75, 1.75, place.z + (layered(place * vec3(0.9, 0.9, 0.2) + 90.0) - 0.5) * 2.2);
	heat = clamp(heat + split * 0.25, 0.0, 1.0) * (1.0 - crust) * (1.0 - char_edge);

	float level = heat * mix(0.34, 0.98, glow);
	vec3 fire = mix(vec3(0.22, 0.006, 0.0), vec3(1.0, 0.07, 0.005), smoothstep(0.05, 0.45, level));
	fire = mix(fire, vec3(1.0, 0.24, 0.012), smoothstep(0.42, 0.72, level));
	fire = mix(fire, vec3(1.0, 0.56, 0.10), smoothstep(0.78, 1.05, level));
	EMISSION = fire * smoothstep(0.0, 0.3, heat) * mix(0.38, 1.9, sqrt(glow)) * flicker * strength;
	vec3 coal = mix(vec3(0.045, 0.035, 0.03), vec3(0.27, 0.24, 0.22), crust * smoothstep(0.5, 0.66, grain));
	ALBEDO = mix(coal, vec3(0.012, 0.010, 0.009), char_edge);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	float here = height(place);
	NORMAL = bumped(NORMAL, VERTEX, here, height(place + dFdx(place)), height(place + dFdy(place)));
}
