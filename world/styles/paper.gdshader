shader_type spatial;
render_mode cull_disabled;
// Folded paper and cardboard: creases, fibres, and lines like those of a notebook.
// Or a drawing of art/maps/paper_art.py, which may be cut out.

#include "common.gdshaderinc"

uniform vec3 base : source_color = vec3(0.9);
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform bool drawn = false;
uniform bool cut_out = false;
uniform vec3 line_color : source_color = vec3(0.55, 0.68, 0.85);
// Metres between the lines: upright and across. 0 is none.
uniform vec2 ruled = vec2(0.0);
// The end of a stack: many sheets, seen from the side.
uniform float sheets = 0.0;
uniform float creases = 1.0;
// Seen from behind too, so the light shines through.
uniform float thin = 0.0;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Flat pieces between straight folds: lighter on one side of a fold, darker on the other.
float folds(vec2 spot, out vec2 lean) {
	float sum = 0.0;
	lean = vec2(0.0);
	for (int i = 0; i < 5; i++) {
		float turn = float(i) * 1.27 + 0.35;
		vec2 way = vec2(cos(turn), sin(turn));
		float at = dot(spot, way) * (0.13 + 0.05 * float(i)) + float(i) * 0.37;
		float piece = fract(at) - 0.5;
		sum += piece;
		lean += way * piece;
	}
	return sum;
}

void fragment() {
	vec2 spot = flat_spot(world_position, world_normal);
	bool wall = abs(world_normal.y) < 0.7;
	float fibre = texture(grain, spot * 1.3).b;
	float fine = texture(grain, spot * 0.9).r;
	vec3 color = base;
	if (drawn) {
		vec4 picture = texture(art, UV);
		if (cut_out && picture.a < 0.5) {
			discard;
		}
		color = picture.rgb;
	}
	color *= COLOR.rgb;
	if (ruled.x > 0.0) {
		color = mix(color, line_color, 0.65 * thin_lines(spot.x, ruled.x, 0.010));
	}
	if (ruled.y > 0.0) {
		color = mix(color, line_color, 0.65 * thin_lines(spot.y, ruled.y, 0.010));
	}
	if (sheets > 0.0 && wall) {
		float sheet = spot.y / 0.035;
		float pixel = fwidth(sheet);
		color *= 1.0 + sheets * (hash(vec2(floor(sheet), 1.0)) - 0.6) * clamp(1.2 - pixel, 0.25, 1.0);
	}
	vec2 lean;
	float fold = folds(spot, lean) * creases;
	color *= 1.0 + 0.085 * fold + 0.10 * (fibre - 0.5) + 0.06 * (fine - 0.5);
	ALBEDO = color;
	ROUGHNESS = 0.94;
	SPECULAR = 0.15;
	vec3 right = wall ? (abs(world_normal.x) > abs(world_normal.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0)) : vec3(1.0, 0.0, 0.0);
	vec3 up = wall ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 bent = normalize(world_normal + (right * lean.x + up * lean.y) * 0.07 * creases);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	BACKLIGHT = color * thin;
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position) * (1.0 - smoothstep(14.0, 16.0, world_position.y));
		vec4 light = light_at(world_position, bent);
		IRRADIANCE = vec4(light.rgb, within);
		RADIANCE = vec4(light.rgb, within);
	}
}
