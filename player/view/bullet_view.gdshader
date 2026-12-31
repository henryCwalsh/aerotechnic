shader_type canvas_item;
// Over the whole picture while the camera follows a bullet: the edges rush by,
// and the hit splits the colors for a moment.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float rush = 0.0;  // 0 to 1.
uniform float hit = 0.0;  // 0 to 1.
uniform float shown = 0.0;  // How much of the darker, colder grade.

const int STEPS = 9;

void fragment() {
	vec2 away = SCREEN_UV - 0.5;
	float far = length(away * vec2(1.0, 0.75)) * 1.6;
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float reach = (rush * 0.10 + hit * 0.14) * smoothstep(0.18, 1.0, far);
	float split = (rush * 0.0025 + hit * 0.016) * far;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < STEPS; i++) {
		float back = 1.0 - reach * (float(i) + noise) / float(STEPS);
		vec2 at = 0.5 + away * back;
		sum.r += texture(screen, at - away * split).r;
		sum.g += texture(screen, at).g;
		sum.b += texture(screen, at + away * split).b;
	}
	vec3 color = sum / float(STEPS);
	float grey = dot(color, vec3(0.3, 0.55, 0.15));
	vec3 graded = mix(vec3(grey), color, 0.72) * vec3(0.97, 1.0, 1.04);
	graded *= 1.0 - 0.45 * smoothstep(0.45, 1.25, far);
	color = mix(color, graded, shown);
	COLOR = vec4(mix(color, vec3(1.0), hit * hit * 0.30), 1.0);
}
