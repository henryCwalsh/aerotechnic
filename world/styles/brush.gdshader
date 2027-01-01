shader_type spatial;
// A stroke of a dry brush along the edge of a thing. Across it UV.y runs from the
// edge at 0 to 1, and UV.x along it in metres.

#include "common.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.06, 0.06, 0.08);

void fragment() {
	float swell = texture(grain, vec2(UV.x * 0.09, 0.37)).g;
	float hair = texture(grain, vec2(UV.x * 0.5, UV.y * 0.6)).b;
	if (UV.y > 0.25 + 1.1 * (swell - 0.3) + 0.35 * (hair - 0.5)) {
		discard;
	}
	ALBEDO = ink;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
