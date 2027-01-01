shader_type spatial;
// Old stone and sand on the bottom of the sea. Light from the waves runs over all that
// the sun would reach, and things grow where it is bright.

#include "common.gdshaderinc"

uniform vec3 base : source_color = vec3(0.6);
uniform vec3 growth : source_color = vec3(0.18, 0.34, 0.24);
uniform float grown = 0.5;
uniform vec2 joints = vec2(0.0);
uniform float ripples = 0.0;
uniform float caustics = 0.9;
uniform vec3 caustic_color : source_color = vec3(0.65, 1.0, 0.95);

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Bright lines where waves far above bundle the light.
float waves(vec2 at, float time) {
	float sum = 0.0;
	vec2 p = at;
	for (int i = 0; i < 3; i++) {
		float t = time * (0.8 + 0.25 * float(i)) + float(i) * 2.1;
		p += vec2(sin(p.y * 1.35 + t), cos(p.x * 1.2 - t * 0.9)) * 0.55;
		sum += abs(sin(p.x * 1.1 + p.y * 0.7 + t * 0.4));
	}
	return pow(1.0 - clamp(sum / 3.0, 0.0, 1.0), 3.0) * 4.0;
}

void fragment() {
	vec2 spot = flat_spot(world_position, world_normal);
	bool wall = abs(world_normal.y) < 0.7;
	float broad = texture(grain, spot * 0.05).g;
	float middle = texture(grain, spot * 0.27 + 0.2).g;
	float fine = texture(grain, spot * 0.9).r;
	vec3 color = base * COLOR.rgb * (1.0 + 0.3 * (broad - 0.5) + 0.25 * (middle - 0.5) + 0.15 * (fine - 0.5));
	if (joints.x > 0.0) {
		// Every other row of stones is half a stone further.
		float row = floor(spot.y / joints.y);
		float line = max(thin_lines(spot.x + (wall ? mod(row, 2.0) * joints.x * 0.5 : 0.0), joints.x, 0.02), thin_lines(spot.y, joints.y, 0.02));
		color *= (1.0 - 0.45 * line) * (0.94 + 0.12 * hash(vec2(row, floor((spot.x + mod(row, 2.0) * joints.x * 0.5) / joints.x))));
	}
	if (ripples > 0.0 && !wall) {
		float ridge = sin(spot.y * 7.0 + sin(spot.x * 0.9) * 1.6 + broad * 9.0);
		color *= 1.0 + ripples * ridge * clamp(1.0 - fwidth(spot.y) * 3.0, 0.0, 1.0);
	}
	float green = smoothstep(0.52, 0.72, broad * 0.6 + middle * 0.4 + 0.16 * world_normal.y + 0.12 * grown) * grown;
	color = mix(color, growth * (0.7 + 0.6 * fine), green);
	ALBEDO = color;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	vec2 over = world_position.xz + world_position.y * vec2(0.35, 0.12);
	float sunny = clamp(0.35 + 0.65 * world_normal.y + 0.25 * world_normal.x, 0.0, 1.0);
	float open = 1.0;
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position);
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		RADIANCE = vec4(light.rgb, within);
		open = mix(1.0, smoothstep(0.05, 0.45, light.w), within);
	}
	float far = clamp(1.0 - length(VERTEX) / 70.0, 0.0, 1.0);
	EMISSION = color * caustic_color * waves(over * 0.85, TIME * 0.9) * caustics * sunny * open * far;
}
