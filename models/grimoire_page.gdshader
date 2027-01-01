shader_type spatial;
render_mode cull_disabled;
// Old paper with our own letters on it. For the two piles of pages and for the
// loose leaves that turn. UV2 is how far along a leaf and how high in the pile.
#include "grimoire_fire.gdshaderinc"
#include "grimoire_page.gdshaderinc"

// Which picture is on the front and on the back, 0 to 5. The front is what you
// see on the right side of the book, the back on the left.
instance uniform vec2 cells : instance_index(2) = vec2(1.0, 0.0);
// Only for loose leaves: 0 lies on the right, 1 on the left.
instance uniform float turn : hint_range(0.0, 1.0), instance_index(3) = 0.0;
instance uniform float bend : hint_range(-2.0, 2.0), instance_index(4) = 0.0;
instance uniform vec2 lifts : instance_index(5) = vec2(1.0, 1.0);

uniform bool loose = false;
uniform vec3 paper_color : source_color = vec3(0.80, 0.66, 0.43);
uniform vec3 aged_color : source_color = vec3(0.34, 0.19, 0.085);
uniform vec3 ink_color : source_color = vec3(0.045, 0.024, 0.017);
uniform vec3 burnt_color : source_color = vec3(0.17, 0.026, 0.015);
// Red ink, green what can burn, blue the shine around it, alpha the paper.
uniform sampler2D pages : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paper_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Only its blue streaks, for the edges of the leaves.
uniform sampler2D streaks : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec2 leaf_at;  // Along the leaf in metres and up the page.

float side_of(vec4 color) {
	return color.g > 0.5 ? 1.0 : -1.0;
}

vec3 place(float u, float up, float high, float side) {
	if (loose) {
		// The lower outer corner has been touched the most, and the heat lifts it.
		float corner = smoothstep(0.9, 1.9, u / LEAF - up / TALL);
		float curl = corner * corner * (0.0050 + 0.0014 * glow * sin(TIME * 5.0 + lifts.x * 2.0));
		vec2 at = sheet(u, turn, bend * (1.0 - 0.3 * up / TALL), lifts, curl);
		return vec3(at, -up);
	}
	vec2 at = pile(u, high, 0.0);
	return vec3(at.x * side, at.y, -up);
}

void vertex() {
	float u = UV2.x * LEAF;
	float high = UV2.y * HALF;
	float up = -VERTEX.z;
	float side = side_of(COLOR);
	leaf_at = vec2(u, up);
	vec3 here = place(u, up, high, side);
	vec3 up_way = vec3(0.0, 0.0, -1.0);
	vec3 along = place(u + 0.0005, up, high, side) - here;
	if (COLOR.r < 0.25) {
		if (loose) {
			up_way = place(u, up + 0.0005, high, side) - here;
		}
		NORMAL = normalize(cross(along, up_way)) * side;
	} else if (COLOR.r < 0.75) {
		float step_up = high > HALF * 0.5 ? -0.0004 : 0.0004;
		NORMAL = normalize(cross(up_way, (place(u, up, high + step_up, side) - here) * sign(step_up))) * side;
	} else {
		NORMAL = vec3(0.0, 0.0, -sign(up));
	}
	TANGENT = normalize(along) * side;
	BINORMAL = normalize(up_way);
	VERTEX = here;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	float u = leaf_at.x;
	float side = side_of(COLOR);
	if (COLOR.r > 0.2) {
		// The edges of hundreds of leaves: light paper, dark gaps, no two alike.
		float high = UV2.y;
		float along = COLOR.r < 0.75 ? leaf_at.y : u;
		float fine = texture(streaks, vec2(along * 11.0 + side * 0.3, high * 0.42)).b;
		float broad = texture(streaks, vec2(along * 6.0, high * 0.11 + 0.4)).b;
		float lines = sin((high + (broad - 0.5) * 0.03) * TAU * 46.0) * 0.5 + 0.5;
		lines = mix(lines, 0.5, smoothstep(0.25, 0.9, fwidth(high * 46.0)));
		float gather = abs(fract(high * 6.0 + 0.5) - 0.5) * 2.0;
		float light = 0.34 + 0.38 * fine + 0.26 * lines + 0.22 * (COLOR.b - 0.5);
		light *= mix(0.50, 1.0, smoothstep(0.0, 0.16, gather));
		ALBEDO = mix(aged_color * 0.55, paper_color * 0.86, clamp(light, 0.0, 1.0)) * mix(0.42, 1.0, smoothstep(0.0, 0.16, high));
		ROUGHNESS = 0.95;
		SPECULAR = 0.2;
		AO = mix(0.4, 1.0, smoothstep(0.0, 0.2, high));
		EMISSION = ALBEDO * vec3(1.0, 0.25, 0.05) * glow * 0.10 * high;
	} else {
		bool back = loose ? !FRONT_FACING : side < 0.0;
		float cell = back ? cells.y : cells.x;
		vec2 on_page = vec2(back ? 1.0 - u / LEAF : u / LEAF, leaf_at.y / TALL * 0.5 + 0.5);
		on_page = clamp(on_page, vec2(0.002), vec2(0.998));
		vec4 page = texture(pages, vec2((mod(cell, 3.0) + on_page.x) / 3.0, 1.0 - (floor(cell / 3.0) + on_page.y) * 0.5));
		vec3 paper = mix(aged_color, paper_color, page.a);
		vec3 ink = mix(ink_color, burnt_color, page.g / max(page.r, 0.05) * 0.8);
		// The fold is deep and gets little light.
		float fold = smoothstep(-0.003, HALF * 1.75, u);
		float open_to_light = mix(0.22, 1.0, fold);
		ALBEDO = mix(paper, ink, clamp(page.r * 1.35, 0.0, 1.0) * 0.96) * mix(0.55, 1.0, fold);
		// What burns scorches the paper beside it, or it would not show in the sun.
		float scorched = glow * smoothstep(0.02, 0.55, page.b);
		ALBEDO *= mix(vec3(1.0), vec3(0.30, 0.20, 0.15), scorched) * mix(1.0, 0.52, glow);
		ROUGHNESS = mix(0.86, 0.55, page.r);
		SPECULAR = 0.28;
		AO = open_to_light;
		AO_LIGHT_AFFECT = 0.55;
		NORMAL_MAP = texture(paper_normal, leaf_at * 16.0).rgb;
		NORMAL_MAP_DEPTH = 0.55;
		if (loose) {
			BACKLIGHT = paper * 0.22;
		}
		EMISSION = embers(page.g, page.b, on_page * vec2(LEAF, TALL * 2.0), paper);
	}
}
