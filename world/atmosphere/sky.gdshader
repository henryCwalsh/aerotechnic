shader_type sky;
// One sky for every map: a gradient, soft clouds that drift and a sun. The
// values come from MapMood. MapMood.sky_at() is the same without the detail.

uniform vec3 zenith : source_color = vec3(0.36, 0.44, 0.55);
uniform vec3 horizon : source_color = vec3(0.72, 0.76, 0.80);
uniform vec3 below : source_color = vec3(0.45, 0.48, 0.52);
uniform float haze = 0.35;
uniform float clouds = 0.4;
uniform vec3 cloud_color : source_color = vec3(0.95);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_glow_strength = 0.35;
uniform float sun_size = 1.6;
uniform vec3 sun_way = vec3(0.7, 0.7, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0);
uniform float sun_energy = 1.8;
uniform float sky_light = 0.7;
uniform bool cloud_sea = false;
uniform vec3 city_glow : source_color = vec3(1.0, 0.45, 0.6);
uniform float city_glow_strength = 0.0;
uniform float city_glow_height = 0.15;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

// Counts up slowly. Not TIME: that would make Godot work out the light of the
// sky again on every frame.
global uniform float cloud_drift;

float cloud(vec2 spot) {
	vec2 slow = spot + vec2(cloud_drift, cloud_drift * 0.35);
	float shape = textureLod(grain, slow * 0.11, 2.0).g * 0.62
			+ textureLod(grain, slow * 0.29 + 0.4, 1.5).g * 0.26
			+ textureLod(grain, slow * 0.83 + cloud_drift * 0.6, 1.0).g * 0.12;
	return shape;
}

void sky() {
	vec3 way = EYEDIR;
	float toward = max(dot(way, sun_way), 0.0);
	vec3 glow = sun_glow * sun_glow_strength * (pow(toward, 6.0) * 0.5 + pow(toward, 40.0));
	vec3 color = mix(horizon, zenith, 1.0 - exp(-max(way.y, 0.0) / max(haze, 0.01)));

	if (way.y > 0.0) {
		float covered = clouds * smoothstep(0.02, 0.3, way.y);
		if (AT_CUBEMAP_PASS) {
			color = mix(color, cloud_color, covered * 0.5);
		} else {
			vec2 spot = way.xz / (way.y + 0.12);
			float shape = cloud(spot);
			float edge = 1.0 - clouds * 0.62;
			float thick = smoothstep(edge - 0.10, edge + 0.32, shape + 0.12);
			// Darker where there is more cloud between here and the sun.
			float shade = clamp((cloud(spot + sun_way.xz * 0.25) - shape) * 2.2 + thick * 0.35, 0.0, 1.0);
			vec3 lit = mix(cloud_color, mix(zenith, cloud_color, 0.35), shade);
			color = mix(color, lit, thick * smoothstep(0.02, 0.25, way.y) * 0.92);
		}
		color += glow;
		if (city_glow_strength > 0.0) {
			color += city_glow * city_glow_strength * exp(-way.y / city_glow_height);
		}
	} else if (AT_CUBEMAP_PASS || !cloud_sea) {
		// What the floor throws back up. This lights the undersides of people
		// and guns.
		color = mix(horizon, below, smoothstep(0.0, -0.25, way.y));
		if (!AT_CUBEMAP_PASS && city_glow_strength > 0.0) {
			// No hard line at the horizon.
			color += city_glow * city_glow_strength * exp(way.y / city_glow_height);
		}
	} else {
		vec2 spot = way.xz / (0.06 - way.y) * 1.6;
		float shape = cloud(spot + 0.3);
		vec3 sea = mix(mix(zenith, cloud_color, 0.35), cloud_color, smoothstep(0.35, 0.7, shape));
		color = mix(horizon, sea, smoothstep(0.0, -0.18, way.y)) + glow * 0.5;
	}

	if (AT_CUBEMAP_PASS) {
		color *= sky_light;
	} else {
		float size = cos(radians(sun_size));
		color += sun_color * sun_energy * 3.0 * smoothstep(size, size + 0.00012, dot(way, sun_way)) * step(0.0, way.y);
	}
	COLOR = color;
}
