shader_type canvas_item;
render_mode blend_disabled, unshaded;
// The picture of FloorMirror as rough wet ground shows it: drawn out up and down.

#include "res://world/atmosphere/mirror_glare.gdshaderinc"

uniform sampler2D sharp : filter_linear, repeat_disable;
// How far, as a share of the height of the picture.
const float TALL = 0.055;
const float WIDE = 0.002;

void fragment() {
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int i = -12; i <= 12; i++) {
		float off = float(i) / 12.0;
		float much = exp(-off * off * 2.5);
		vec2 spot = UV + vec2(0.0, off * TALL);
		sum += (with_glare(textureLod(sharp, spot - vec2(WIDE, 0.0), 0.0).rgb) + with_glare(textureLod(sharp, spot + vec2(WIDE, 0.0), 0.0).rgb)) * much;
		weight += much * 2.0;
	}
	COLOR = vec4(sum / weight, 1.0);
}
