shader_type canvas_item;
render_mode blend_disabled, unshaded;
// The picture of FloorMirror as rough wet ground shows it: drawn out up and down.

#include "res://world/atmosphere/mirror_glare.gdshaderinc"

uniform sampler2D sharp : filter_linear, repeat_disable;
// How far, as a share of the height of the picture.
const float TALL = 0.055;
const float WIDE = 0.0035;

void fragment() {
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int i = -8; i <= 8; i++) {
		float off = float(i) / 8.0;
		float much = exp(-off * off * 2.5);
		// Every other one to the left, or a thin light would stay as thin as it is.
		vec2 spot = UV + vec2((i & 1) == 0 ? WIDE : -WIDE, off * TALL);
		sum += with_glare(textureLod(sharp, spot, 0.0).rgb) * much;
		weight += much;
	}
	COLOR = vec4(sum / weight, 1.0);
}
