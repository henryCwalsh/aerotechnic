shader_type spatial;
// Worn goat skin over boards, with a pattern pressed into the outside. Some gold
// leaf is left in the grooves, and part of the pattern can burn.
// Vertex colour red marks edges, green is how open the surface is to light.
#include "grimoire_fire.gdshaderinc"

// -1 on the left cover, which is a mirror image.
instance uniform float side : instance_index(1) = 1.0;
uniform vec3 color : source_color = vec3(0.215, 0.080, 0.045);
uniform vec3 deep_color : source_color = vec3(0.050, 0.018, 0.013);
uniform vec3 worn_color : source_color = vec3(0.50, 0.29, 0.15);
uniform vec3 gold_color : source_color = vec3(0.86, 0.60, 0.24);
// 1 on the covers, 0 on the spine, which has plain lines beside its bands.
uniform float pressed : hint_range(0.0, 1.0) = 1.0;
// As in art/grimoire.py.
uniform vec2 cover_size = vec2(0.121, 0.173);
uniform vec4 bands = vec4(-0.056, -0.019, 0.019, 0.056);
uniform float repeats = 23.0;
uniform float bump : hint_range(0.0, 2.0) = 0.62;
// Red is how high the grain is, green clouds.
uniform sampler2D leather : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leather_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Red grooves, green what can burn, blue scuffs.
uniform sampler2D pattern : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pattern_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 place;
varying vec3 blend;
varying float outside;

void vertex() {
	place = VERTEX;
	blend = pow(abs(NORMAL), vec3(6.0));
	blend /= dot(blend, vec3(1.0));
	outside = smoothstep(-0.7, -0.95, NORMAL.y);
	TANGENT = normalize(vec3(0.0, 0.0, -1.0) * abs(NORMAL.x) + vec3(side, 0.0, 0.0) * (abs(NORMAL.y) + abs(NORMAL.z)));
	BINORMAL = normalize(vec3(0.0, 1.0, 0.0) * (abs(NORMAL.x) + abs(NORMAL.z)) + vec3(0.0, 0.0, -1.0) * abs(NORMAL.y));
	Z_CLIP_SCALE = z_clip;
}

vec3 three_way(sampler2D image, float scale) {
	return texture(image, place.zy * scale).rgb * blend.x
			+ texture(image, vec2(place.x * side, place.z) * scale).rgb * blend.y
			+ texture(image, place.xy * scale).rgb * blend.z;
}

void fragment() {
	vec3 grain = three_way(leather, repeats);
	float clouds = three_way(leather, repeats * 0.27).g;
	vec3 slope = three_way(leather_normal, repeats);
	float groove = 0.0;
	float burns = 0.0;
	float scuffs = clouds * 0.75;
	float flat_here = outside * pressed;
	vec2 on_cover = vec2(place.x * side / cover_size.x, 0.5 + place.z / cover_size.y);
	if (pressed > 0.5) {
		vec3 made = texture(pattern, on_cover).rgb;
		groove = made.r * flat_here;
		burns = made.g * flat_here;
		scuffs = mix(scuffs, made.b, flat_here);
		vec2 tooled = (slope.xy - 0.5) * mix(1.0, 0.45, groove) + (texture(pattern_normal, on_cover).xy - 0.5) * 1.5;
		slope.xy = mix(slope.xy, tooled + 0.5, flat_here);
	} else {
		vec4 far = abs(vec4(-place.z) - bands);
		float nearest = min(min(far.x, far.y), min(far.z, far.w));
		groove = (1.0 - smoothstep(0.0003, 0.0007, abs(nearest - 0.0050))) * outside * step(abs(place.x), 0.0104);
	}
	float worn = smoothstep(0.62, 1.12, COLOR.r * 0.72 + scuffs * 0.55 + (grain.r - 0.5) * 0.32) * (1.0 - groove);
	worn = max(worn, smoothstep(0.56, 0.80, scuffs) * 0.55 * grain.r * (1.0 - groove));
	vec3 skin = mix(deep_color, color * (0.65 + 0.75 * clouds), smoothstep(0.05, 0.75, grain.r));
	skin = mix(skin, worn_color * (0.7 + 0.5 * grain.r), worn);
	skin = mix(skin, deep_color * 0.8, groove * 0.85);
	// Most of the gold has gone.
	float gold = smoothstep(0.45, 0.8, groove) * smoothstep(0.50, 0.66, clouds * 0.7 + grain.g * 0.4) * 0.85;
	ALBEDO = mix(skin, gold_color, gold) * mix(0.42, 1.0, COLOR.g);
	METALLIC = gold * 0.9;
	ROUGHNESS = mix(mix(0.50, 0.70, worn) + (1.0 - grain.r) * 0.22, 0.40, gold);
	SPECULAR = 0.38;
	NORMAL_MAP = slope;
	NORMAL_MAP_DEPTH = bump;
	AO = COLOR.g * COLOR.g;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = embers(burns, burns * 0.5, on_cover * cover_size, skin);
}
