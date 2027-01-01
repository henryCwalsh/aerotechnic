shader_type spatial;
render_mode cull_disabled;
// The silk ribbon. It lies on the left page and its end hangs free and sways.
// UV: across, and tenths of a metre along. UV2: where on the leaf, and how far
// it hangs, also in tenths.
#include "grimoire_fire.gdshaderinc"
#include "grimoire_page.gdshaderinc"

uniform vec3 color : source_color = vec3(0.27, 0.022, 0.026);

vec3 place(float u, float up, float hang) {
	vec2 at = pile(u, HALF, 2.0 * LAYER);
	float free = smoothstep(0.004, 0.06, -hang) * step(up, 0.0);
	vec3 sway = vec3(sin(TIME * 1.9 + hang * 40.0), 0.0, sin(TIME * 1.3 + 1.0 + hang * 30.0)) * 0.0026 * free;
	return vec3(-at.x, at.y + hang, -up) + sway;
}

void vertex() {
	float u = UV2.x * LEAF;
	float hang = UV2.y * 0.1;
	vec3 here = place(u, -VERTEX.z, hang);
	vec3 across = place(u + 0.0005, -VERTEX.z, hang) - here;
	// Around the edge of the page the strip turns from lying to hanging.
	float falls = smoothstep(0.0004, 0.0065, -hang);
	vec3 along = normalize(vec3(0.0, -falls * sign(VERTEX.z), mix(1.0, 0.18, falls)));
	NORMAL = normalize(cross(across, along));
	NORMAL *= VERTEX.z > 0.0 ? sign(NORMAL.y + NORMAL.z * 0.5) : sign(NORMAL.y - NORMAL.z * 0.5);
	TANGENT = normalize(across);
	BINORMAL = along;
	VERTEX = here;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	// Ribs across it and a woven border, which fade out before they shimmer.
	float along = UV.y * 0.1;
	float ribs = sin(along * TAU * 2400.0) * 0.5 + 0.5;
	ribs = mix(ribs, 0.5, smoothstep(0.2, 0.7, fwidth(along * 2400.0)));
	float edge = abs(UV.x * 2.0 - 1.0);
	float border = smoothstep(0.74, 0.78, edge) - 0.6 * smoothstep(0.92, 0.95, edge);
	float faded = texture(fire_noise, vec2(UV.x * 0.12, along * 7.0)).r;
	ALBEDO = color * (0.62 + 0.5 * ribs * (1.0 - border * 0.5) + 0.35 * faded) * mix(1.0, 0.72, border);
	ROUGHNESS = 0.52;
	SPECULAR = 0.4;
	ANISOTROPY = 0.5;
	AO = 0.85;
	EMISSION = ALBEDO * vec3(1.0, 0.4, 0.1) * glow * 0.25;
}
