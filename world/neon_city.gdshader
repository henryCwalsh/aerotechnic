shader_type spatial;
// The near houses around Neon Ward: the same textures as in the map, in light that is
// made up here, because the baked light ends at the walls of the map and there are no
// lamps out there. The street lights them from below, in the colour of their side of
// the city, and signs throw patches of colour on them. See art/maps/neon_skyline.py.

uniform vec3 tint : source_color = vec3(1.0);
uniform float metallic = 1.0;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

/// How strong all of the made up light is.
uniform float strength = 1.0;
uniform vec3 west : source_color = vec3(1.0, 0.42, 0.66);
uniform vec3 east : source_color = vec3(0.66, 0.46, 1.0);
uniform vec3 north : source_color = vec3(0.4, 0.74, 1.0);
uniform vec3 south : source_color = vec3(1.0, 0.64, 0.36);

global uniform float wetness;

varying vec3 place;
varying vec3 out_way;
varying vec3 street;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec2 side = place.xz / vec2(44.0, 72.0);
	vec2 share = side * side / max(dot(side, side), 0.01);
	street = (side.x > 0.0 ? east : west) * share.x + (side.y > 0.0 ? south : north) * share.y;
}

void fragment() {
	vec3 orm = texture(orm_texture, UV).rgb;
	vec3 paint = texture(albedo_texture, UV).rgb * COLOR.rgb * tint;
	ALBEDO = paint;
	METALLIC = orm.b * metallic * 0.5;
	ROUGHNESS = orm.g * mix(1.0, 0.6, wetness);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	AO = orm.r;
	vec3 way = normalize(out_way);
	// From the street: strong near the ground and on what looks down.
	float low = exp(-max(place.y, 0.0) / 22.0);
	vec3 light = street * (0.16 + 0.55 * low) * (0.62 - 0.38 * way.y);
	// From the glow over the map itself, on what looks at it.
	light += vec3(0.34, 0.3, 0.5) * 0.35 * max(dot(way.xz, -normalize(place.xz)), 0.0);
	// Signs across the street. Soft patches, each in its own colour.
	vec3 wave = sin(place * vec3(0.19, 0.27, 0.17) + 1.7 * sin(place.yzx * vec3(0.11, 0.07, 0.09)));
	float patch_ = smoothstep(0.25, 0.95, wave.x * wave.y * 0.5 + wave.z * 0.5) * (1.0 - 0.7 * abs(way.y));
	vec3 hue = 0.55 + 0.45 * cos(vec3(0.0, 2.1, 4.2) + dot(place, vec3(0.043, 0.031, 0.037)));
	light += hue * patch_ * 0.75;
	// Streets take the light from all sides, and more of it when they are wet.
	light += street * max(way.y, 0.0) * low * (0.35 + 0.4 * wetness);
	EMISSION = paint * light * strength * orm.r;
}
