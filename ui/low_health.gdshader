shader_type canvas_item;
// A soft glow from the borders inwards, strongest in the corners. See LowHealth.

uniform vec2 screen = vec2(1920.0, 1080.0);
// How far it comes in, in pixels.
uniform float reach = 300.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	// 0 where it ends, 1 at the border and 2 in the corners. Never quite solid.
	vec2 near = max(1.0 - min(at, screen - at) / reach, 0.0);
	float far = dot(near, near);
	float glow = 1.0 - exp(-0.7 * far * far);
	// A little noise, so that no steps show on an even wall or sky.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR.a *= clamp(glow + grain * 0.012 * step(0.001, glow), 0.0, 1.0);
}
