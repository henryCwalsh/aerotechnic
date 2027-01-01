shader_type spatial;
render_mode unshaded, shadows_disabled;
// Panes of shop windows: a thin reflection of the lights across the street, wiped
// smears and dirt along the frame. Nobody may be harder to see behind one, so all
// but the dirt at the frame stays below the 7 percent that plain glass had.
// UV runs from 0 to 1 over every pane.

#include "res://world/atmosphere/light_volume.gdshaderinc"

const float MOST = 0.07;

uniform sampler2D wear_texture : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 out_way = normalize(world_normal);
	vec3 look = normalize(world_position - CAMERA_POSITION_WORLD);
	vec3 away = reflect(look, out_way);
	float facing = abs(dot(look, out_way));
	float mirror = 0.25 + 0.75 * pow(1.0 - facing, 3.0);
	vec2 place = vec2(world_position.x + world_position.z, world_position.y);
	// Wiped in arcs, never quite clean.
	float smear = texture(wear_texture, vec2(place.x * 0.5 + 0.3 * sin(place.y * 1.3), place.y * 0.16)).a;
	vec4 spot = texture(wear_texture, place * 0.7);
	vec3 here = light_at(world_position, out_way).rgb;
	vec3 there = max(light_at(world_position + away * 3.0, -away).rgb, light_at(world_position + away * 9.0, -away).rgb);
	vec2 pane = fract(UV);
	vec2 to_edge = min(pane, 1.0 - pane);
	to_edge.y = min(to_edge.y, pane.y > 0.5 ? (1.0 - pane.y) * 0.6 : 1.0);
	float dirt = smoothstep(0.045, 0.0, min(to_edge.x, to_edge.y) + 0.03 * (spot.a - 0.5)) * (0.4 + 0.6 * spot.r);
	vec3 shine = min(there * 1.3, vec3(1.4)) * mirror;
	vec3 film = here * 0.35 * smoothstep(0.45, 0.95, smear);
	ALBEDO = mix(shine + film, here * vec3(0.16, 0.14, 0.12), dirt);
	ALPHA = mix(MOST * (0.55 + 0.45 * max(mirror, smear)), 0.45, dirt);
}
