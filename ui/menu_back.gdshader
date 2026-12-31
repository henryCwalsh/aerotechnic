shader_type canvas_item;
// Behind the main menu: the game out of focus, nearly black on the left where
// the words are.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
// 0 is the menu during a game, 1 the start screen.
uniform float start = 1.0;

void fragment() {
	vec3 color = vec3(0.0);
	float sum = 0.0;
	vec2 step_size = SCREEN_PIXEL_SIZE * 9.0;
	for (int x = -2; x <= 2; x++) {
		for (int y = -2; y <= 2; y++) {
			float weight = exp(-0.35 * float(x * x + y * y));
			color += textureLod(screen, SCREEN_UV + vec2(float(x), float(y)) * step_size, 3.0).rgb * weight;
			sum += weight;
		}
	}
	color /= sum;
	color = vec3(dot(color, vec3(0.3, 0.55, 0.15)));
	float light = mix(0.05, mix(0.34, 0.22, start), smoothstep(0.1, 1.0, UV.x));
	// A little noise, or the dark shades show as stripes.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(color * light + vec3(0.012, 0.012, 0.015) + grain / 160.0, 1.0);
}
