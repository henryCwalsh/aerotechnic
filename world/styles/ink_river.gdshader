shader_type spatial;
render_mode cull_disabled;
// Running water, drawn with a brush: long strokes of ink and foam that drift with the
// stream. UV.x is the way along the stream in metres and UV.y the way across it, both bent
// around the rocks (see water() in art/maps/inkwash.py), so what drifts along UV.x flows
// around them. COLOR.r is foam, COLOR.g how near the bank is, COLOR.b how deep it lies in the dark.

#include "common.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.50, 0.56, 0.62);
uniform vec3 deep : source_color = vec3(0.24, 0.29, 0.37);
uniform vec3 ink : source_color = vec3(0.08, 0.09, 0.13);
uniform vec3 foam : source_color = vec3(0.90, 0.88, 0.83);
// Metres per second.
uniform float speed = 1.5;
// How long the strokes are, along and across the stream, in repeats per metre.
uniform vec2 stroke = vec2(0.055, 0.34);
uniform float foamy = 0.35;
// A fall far away among the painted mountains, that needs no light.
uniform bool far = false;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// A line of ink where the noise crosses a height. Thick and thin like a stroke, and
// gone where it would be thinner than a pixel.
float drawn_line(float field, float height, float thick) {
	float pixel = fwidth(field);
	float away = abs(field - height);
	return (1.0 - smoothstep(thick, thick + pixel * 1.3, away)) * clamp(1.6 - pixel * 14.0, 0.0, 1.0);
}

// The grain without its finest bumps, so that the lines are as smooth as a brush draws them.
float swell(vec2 spot) {
	float whole = float(textureSize(grain, 0).x);
	float pixel = max(length(dFdx(spot)), length(dFdy(spot))) * whole;
	return textureLod(grain, spot, max(log2(whole / 80.0), log2(max(pixel, 0.001)))).g;
}

void fragment() {
	float run = TIME * speed;
	// The whole stream sways a little, and not everywhere at the same time.
	float sway = swell(vec2((UV.x - run * 0.5) * 0.031, UV.y * 0.05)) - 0.5;
	vec2 spot = vec2(UV.x, UV.y + sway * 0.7);
	vec2 near = vec2((spot.x - run) * stroke.x, spot.y * stroke.y);
	vec2 under = vec2((spot.x - run * 0.62) * stroke.x * 0.7 + 0.4, spot.y * stroke.y * 0.6 + 0.3);
	float a = swell(near);
	float b = swell(under);
	float hair = texture(grain, vec2((spot.x - run) * 0.35, spot.y * 2.6)).b;

	// Broad washes that drift slower, as if they lay deeper.
	vec3 color = mix(deep, pale, smoothstep(0.30, 0.68, b * 0.65 + a * 0.35));
	color = mix(color, deep * 0.72, 0.75 * smoothstep(0.35, 1.0, COLOR.g));
	// Long strokes of ink, and pale ones beside them.
	float dark = max(drawn_line(a, 0.42, 0.012 + 0.022 * hair), 0.8 * drawn_line(b, 0.56, 0.014 * hair + 0.004));
	color = mix(color, ink, dark * 0.72);
	color = mix(color, foam, 0.85 * drawn_line(a, 0.60, 0.010 + 0.030 * smoothstep(0.45, 0.75, hair)));
	// Foam in torn flakes: behind rocks, at the banks and below the fall.
	float torn = a * 0.52 + hair * 0.2 + b * 0.28;
	float much = clamp(COLOR.r + foamy * smoothstep(0.55, 0.8, a) * smoothstep(0.5, 0.7, b), 0.0, 1.0);
	float pixel = fwidth(torn);
	float edge = 0.80 - 0.42 * much;
	color = mix(color, foam, smoothstep(edge - pixel, edge + 0.04 + pixel, torn) * smoothstep(0.02, 0.12, much));
	color *= 1.0 - 0.85 * COLOR.b;
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (far) {
		ALBEDO = vec3(0.0);
		EMISSION = color;
	}
	if (light_volume_on > 0.5) {
		float within = within_volume(world_position);
		vec3 light = light_at(world_position, vec3(0.0, 1.0, 0.0)).rgb;
		float bright = dot(light, vec3(0.2126, 0.7152, 0.0722));
		light = mix(light, vec3(0.62) * (0.6 + 0.4 * bright), 0.6);
		IRRADIANCE = vec4(light, within);
		RADIANCE = vec4(light, within);
	}
}

void light() {
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += (0.55 * smoothstep(0.10, 0.20, lit) + 0.45 * smoothstep(0.42, 0.52, lit)) * LIGHT_COLOR / PI;
}
