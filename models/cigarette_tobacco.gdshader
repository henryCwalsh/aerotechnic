shader_type spatial;
render_mode cull_disabled;
// Dry brown shreds. Vertex colour blue is a different number for every shred.
#include "cigarette_surface.gdshaderinc"

uniform vec3 light_color : source_color = vec3(0.50, 0.27, 0.10);
uniform vec3 dark_color : source_color = vec3(0.16, 0.07, 0.025);

void vertex() {
	place = VERTEX * 1000.0;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	float grain = layered(place * 3.5 + COLOR.b * 40.0);
	ALBEDO = mix(dark_color, light_color, clamp(COLOR.b * 0.8 + (grain - 0.4) * 0.7, 0.0, 1.0));
	// Deeper is darker.
	ALBEDO *= mix(0.35, 1.0, smoothstep(-83.9, -84.8, place.z));
	ROUGHNESS = 0.8;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
