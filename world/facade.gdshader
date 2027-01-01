shader_type spatial;
// Fronts of houses far away. Which windows are lit differs from one repeat of the
// picture to the next, so that it does not look like wallpaper.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shine_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Across and up in one picture.
uniform vec2 windows = vec2(10.0, 8.0);
uniform float strength = 1.5;
// Share of the windows that are lit.
uniform float awake = 0.42;

float chance(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 window = floor(UV * windows) + 500.0;
	// Some floors are busier than others.
	float busy = awake + 0.35 * (chance(vec2(floor(window.x / windows.x), window.y) + 7.0) - 0.5);
	float lit = mix(0.03, 1.0, step(chance(window), busy)) * (0.45 + 0.75 * chance(window + 31.0));
	// Where windows are smaller than a dot, the usual share.
	float far = smoothstep(0.5, 1.2, max(fwidth(UV.x) * windows.x, fwidth(UV.y) * windows.y));
	lit = mix(lit, awake * 0.82, far);
	ALBEDO = texture(albedo_texture, UV).rgb * COLOR.rgb;
	ROUGHNESS = 0.75;
	METALLIC = 0.0;
	EMISSION = texture(shine_texture, UV).rgb * lit * strength * COLOR.rgb;
}
