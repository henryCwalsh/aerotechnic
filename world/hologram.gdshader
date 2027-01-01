shader_type spatial;
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Pictures made of light that hang in the air. Only adds light, and little of it,
// so that a player behind one stays visible.

const vec2 CELLS = vec2(2.0, 2.0);
const float ROWS = 70.0;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float strength = 0.95;

void fragment() {
	vec2 along = dFdx(UV), down = dFdy(UV);
	vec2 spot = clamp(UV, 0.0, 0.9999) * CELLS;
	vec2 cell = floor(spot);
	vec2 at = spot - cell;
	float mine = cell.x + cell.y * 2.0;
	// Seen from behind it is the right way round too.
	at.x = FRONT_FACING ? at.x : 1.0 - at.x;
	// It sways, and a slip runs through it now and then.
	float slip = smoothstep(0.05, 0.0, abs(at.y - fract(TIME * 0.11 + mine * 0.27) * 1.6 + 0.3));
	at.x += 0.006 * sin(at.y * 7.0 + TIME * 0.9 + mine) + 0.016 * slip;
	at.y += 0.010 * sin(TIME * 0.6 + mine * 1.7);
	at = clamp(at, 0.003, 0.997);
	vec3 color = textureGrad(picture, (cell + at) / CELLS, along, down).rgb;
	float fine = 1.0 - smoothstep(0.25, 0.6, fwidth(spot.y) * ROWS);
	float rows = mix(0.8, 0.8 + 0.2 * sin((at.y * ROWS - TIME * 2.0) * TAU), fine);
	float soft = 0.92 + 0.05 * sin(TIME * 2.3 + mine) + 0.03 * sin(TIME * 5.1 + mine * 2.0);
	ALBEDO = color * COLOR.rgb * strength * rows * soft * (1.0 + 0.5 * slip);
	ALPHA = 0.0;
}
