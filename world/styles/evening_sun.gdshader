shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled;
// The big striped sun that stands behind Afterglow's city. UV runs over its square.

uniform vec3 top : source_color = vec3(1.0, 0.78, 0.32);
uniform vec3 foot : source_color = vec3(1.0, 0.14, 0.52);
uniform float strength = 0.62;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float away = length(at);
	float pixel = fwidth(away);
	float disc = 1.0 - smoothstep(0.72 - pixel, 0.72, away);
	// Stripes get wider towards the foot.
	float low = clamp(at.y * 1.1, 0.0, 1.0);
	float stripe = step(fract(at.y * 9.0), 1.0 - low * 0.62);
	float halo = pow(clamp(1.0 - away, 0.0, 1.0), 2.2) * 0.35;
	ALBEDO = mix(top, foot, smoothstep(-0.6, 0.55, at.y)) * strength;
	ALPHA = clamp(disc * stripe + halo * (1.0 - disc), 0.0, 1.0);
}
