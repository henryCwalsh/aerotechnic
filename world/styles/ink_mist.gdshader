shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// A painted layer of the skyline of Inkwash: mountains, pines, the sun. The picture says
// how much ink lies there (grey) and where the layer is at all (alpha). No ink is mist.

#include "ink_sky.gdshaderinc"

uniform sampler2D art : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float strength = 1.0;
// How often the grain of the paper repeats over the picture.
uniform vec2 fibres = vec2(12.0, 2.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 picture = texture(art, UV).ra;
	float paper = texture(grain, UV * fibres).g - 0.5;
	float tone = picture.x * strength * COLOR.r * (1.0 + 0.35 * paper);
	ALBEDO = washed(mist_toward(normalize(place - CAMERA_POSITION_WORLD)), ink, tone);
	ALPHA = picture.y;
}
