shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The health of another player, like the bar at the bottom of the screen: one
// slanted white piece on black for each tick. Always faces the camera.

instance uniform float shown = 5.0;
instance uniform float lost = 5.0;
instance uniform float ticks = 5.0;
instance uniform float low = 0.0;
// Width and height in pieces of the height.
const float WIDE = 11.0;
const float SLANT = 0.45;
const float FRAME = 0.17;

void vertex() {
	float grow = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * grow, INV_VIEW_MATRIX[1] * grow, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float inside(float x, float from, float to, float soft) {
	return smoothstep(from - soft, from + soft, x) * (1.0 - smoothstep(to - soft, to + soft, x));
}

void fragment() {
	float up = 1.0 - UV.y;
	float x = UV.x * WIDE - up * SLANT;
	float width = WIDE - SLANT;
	float soft = max(fwidth(x), 0.0001) * 0.7;
	float back = inside(x, 0.0, width, soft);
	float within = inside(up, FRAME, 1.0 - FRAME, max(fwidth(up), 0.0001) * 0.7);
	float along = (x - FRAME) / (width - FRAME * 2.0) * ticks;
	float part = fract(along);
	float gap = 0.035 * ticks / 5.0;
	float edge = max(fwidth(along), 0.0001) * 0.7;
	float piece = within * inside(along, 0.0, ticks, edge) * (1.0 - smoothstep(1.0 - gap * 2.0 - edge, 1.0 - gap * 2.0, part) * step(along, ticks - 1.0));
	float full = piece * (1.0 - smoothstep(shown - edge, shown + edge, along)) * step(0.01, shown);
	float gone = piece * (1.0 - smoothstep(lost - edge, lost + edge, along));
	vec3 color = mix(vec3(1.0), vec3(0.96, 0.38, 0.32), low);
	ALBEDO = mix(mix(vec3(0.015, 0.015, 0.02), color * 0.45, gone), color, full);
	ALPHA = back * 0.9;
}
