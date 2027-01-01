shader_type canvas_item;
render_mode blend_premul_alpha;
// Small flames along the borders while you burn, highest at the bottom. The
// middle stays clear, and the red glow of LowHealth still shows between them.
// See BurnScreen.

uniform vec2 screen = vec2(1920.0, 1080.0);
// How far they come in, in pixels: at the sides, the top and the bottom.
uniform vec3 reach = vec3(150.0, 80.0, 210.0);
uniform float strength = 0.0;
uniform sampler2D fire_noise : filter_linear_mipmap, repeat_enable;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	// 0 where it ends, 1 at the border.
	float side = 1.0 - min(at.x, screen.x - at.x) / reach.x;
	float top = 1.0 - at.y / reach.y;
	float bottom = 1.0 - (screen.y - at.y) / reach.z;
	float near = max(max(side, top), bottom);
	vec2 place = at / screen.y;
	float lick = texture(fire_noise, vec2(place.x * 1.5, place.y * 0.85 + TIME * 0.55)).r - 0.5;
	float fine = texture(fire_noise, vec2(place.x * 2.3 + 0.4, place.y * 1.4 + TIME * 0.80)).g - 0.5;
	float spark = texture(fire_noise, vec2(place.x * 2.0 + lick * 0.05, place.y * 1.7 + TIME * 0.42)).b;
	near = clamp(near, 0.0, 1.0);
	// Always gone before the end of the strip.
	float inside = smoothstep(0.0, 0.25, near);
	float heat = near * (0.35 + 0.65 * strength) + (lick * 1.10 + fine * 0.65) * (1.0 - 0.2 * near) - 0.52;
	float shape = smoothstep(0.0, 0.34, heat) * inside;
	float hot = smoothstep(0.16, 0.85, heat);
	vec3 fire = mix(vec3(0.72, 0.13, 0.02), vec3(1.0, 0.42, 0.06), smoothstep(0.0, 0.5, hot));
	fire = mix(fire, vec3(1.0, 0.78, 0.34), smoothstep(0.5, 1.0, hot));
	float solid = shape * mix(0.26, 0.55, hot);
	float warm = near * near * 0.22;
	float point = smoothstep(0.62, 0.95, spark) * inside * (1.0 - shape) * 0.7;
	vec3 light = fire * solid + vec3(1.0, 0.36, 0.06) * warm * (1.0 - solid) + vec3(1.0, 0.55, 0.15) * point;
	COLOR = vec4(light, solid * 0.85 + warm * 0.3) * strength;
}
