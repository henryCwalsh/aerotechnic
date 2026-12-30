shader_type canvas_item;
// Everything outside the round window is the inside of the scope. Lengths are
// shares of the screen height.

uniform vec2 screen = vec2(1920.0, 1080.0);
uniform vec2 drift = vec2(0.0);
// 0 to 1: the eye coming up to the scope.
uniform float open = 1.0;

const float RADIUS = 0.455;

float bar(float off, float half_width, float pixel) {
	return 1.0 - smoothstep(half_width, half_width + pixel, abs(off));
}

void fragment() {
	float pixel = 1.0 / screen.y;
	vec2 at = (UV - 0.5) * vec2(screen.x / screen.y, 1.0);
	float far = length(at);
	float window = RADIUS * mix(0.72, 1.0, open);

	// Edge of the glass, and a soft shadow that slides over it on turns.
	float shade = smoothstep(window - 0.075, window, length(at - drift)) * 0.85;
	float outside = smoothstep(window - pixel, window + pixel, far);
	float rim = smoothstep(window + 0.022, window + 0.016, far) * smoothstep(window + 0.001, window + 0.006, far);
	vec3 metal = vec3(0.012) + vec3(0.05, 0.055, 0.06) * rim * (0.35 + 0.65 * clamp(-at.y / window, 0.0, 1.0));

	// Thin cross with thick ends and a mark every tenth of the window.
	float line = max(bar(at.x, 0.55 * pixel, pixel), bar(at.y, 0.55 * pixel, pixel)) * step(0.007, far);
	float post = max(bar(at.x, 0.0026, pixel) * step(0.24, at.y), bar(at.y, 0.0026, pixel) * step(0.24, abs(at.x)));
	vec2 near_mark = (fract(at / 0.04 + 0.5) - 0.5) * 0.04;
	float inside = step(0.02, far) * step(far, 0.225);
	float marks = max(bar(near_mark.x, 0.6 * pixel, pixel) * bar(at.y, 0.0055, pixel),
			bar(near_mark.y, 0.6 * pixel, pixel) * bar(at.x, 0.0055, pixel)) * inside;
	float dot_red = 1.0 - smoothstep(0.0016, 0.0016 + pixel, far);
	float ink = max(line, max(post, marks)) * 0.92;

	vec3 color = mix(vec3(0.0), vec3(0.01), ink);
	float alpha = max(shade, ink);
	color = mix(color, vec3(1.0, 0.12, 0.06), dot_red);
	alpha = max(alpha, dot_red);
	color = mix(color, metal, outside);
	alpha = max(alpha, outside);
	COLOR = vec4(color, alpha * smoothstep(0.0, 0.35, open));
}
