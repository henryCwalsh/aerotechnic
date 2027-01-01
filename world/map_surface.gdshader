shader_type spatial;
// What the detailed maps are made of: the textures of art/maps/map_textures.py,
// in the light that art/bake_light.gd worked out. Colours of the corners vary a
// texture from piece to piece.

#include "res://world/atmosphere/light_volume.gdshaderinc"
#include "res://world/wet.gdshaderinc"

// From the mood of the map. 0 is dry, and then nothing here differs.
global uniform float wetness;

uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness = 1.0;
uniform float metallic = 1.0;
uniform vec3 shine : source_color = vec3(0.0);
uniform float shine_strength = 0.0;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Hollows, roughness and metal in red, green and blue.
uniform sampler2D orm_texture : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 orm = texture(orm_texture, UV).rgb;
	ALBEDO = texture(albedo_texture, UV).rgb * COLOR.rgb * tint;
	METALLIC = orm.b * metallic;
	ROUGHNESS = orm.g * roughness;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	AO = orm.r;
	EMISSION = shine * shine_strength * COLOR.rgb;
	if (light_volume_on > 0.5) {
		// The volume ends at the walls. What stands beyond is out in the open.
		vec2 beyond = max(light_volume_origin.xz - world_position.xz, world_position.xz - light_volume_origin.xz - light_volume_size.xz);
		float within = 1.0 - smoothstep(0.0, 3.0, max(beyond.x, beyond.y));
		vec4 light = light_at(world_position, normalize(world_normal));
		IRRADIANCE = vec4(light.rgb, within);
		// Under a roof there is no sky to mirror.
		RADIANCE = vec4(light.rgb, (1.0 - smoothstep(0.1, 0.6, light.w)) * within);
		if (wetness > 0.0) {
			// Under a roof it stays dry, but for a little that blows in.
			float rained_on = wetness * mix(1.0, smoothstep(0.04, 0.22, light.w), within);
			vec3 up_normal = normalize(world_normal);
			vec3 look = normalize(world_position - CAMERA_POSITION_WORLD);
			float floor_ = smoothstep(0.55, 0.85, up_normal.y) * rained_on;
			if (floor_ > 0.01) {
				float puddle = puddle_at(world_position.xz, 1.0 - orm.r) * smoothstep(0.97, 0.995, up_normal.y) * smoothstep(0.1, 0.6, floor_);
				float away = distance(world_position, CAMERA_POSITION_WORLD);
				vec2 slope = (NORMAL_MAP.xy - 0.5) * 0.22 * (1.0 - puddle);
				if (puddle > 0.01 && away < RINGS_TO) {
					slope += rain_rings(world_position.xz) * 0.22 * puddle * (1.0 - smoothstep(RINGS_TO * 0.4, RINGS_TO, away));
				}
				if (puddle > 0.01) {
					slope += wind_waves(world_position.xz) * puddle;
				}
				vec3 water = normalize(up_normal + vec3(slope.x, 0.0, slope.y));
				ALBEDO *= mix(1.0, mix(0.62, 0.34, puddle), floor_);
				ROUGHNESS = mix(ROUGHNESS, mix(max(0.24, ROUGHNESS * 0.45), 0.04, puddle), floor_);
				METALLIC *= 1.0 - puddle;
				SPECULAR = mix(0.5, 0.75, puddle);
				AO = mix(AO, 1.0, puddle);
				NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(water, 0.0)).xyz, puddle));
				NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), puddle);
				vec4 mirrored = wet_picture(world_position, look, water, 1.0 - puddle, CAMERA_POSITION_WORLD, PROJECTION_MATRIX * VIEW_MATRIX);
				RADIANCE = mix(RADIANCE, vec4(mirrored.rgb, mirrored.w * within), floor_);
			} else if (abs(up_normal.y) < 0.5) {
				// Water runs down the walls in streaks.
				vec2 along = normalize(vec2(-up_normal.z, up_normal.x) + 0.0001);
				float across = dot(world_position.xz, along);
				float streak = smoothstep(0.35, 0.75, wet_noise(vec2(across * 7.0, world_position.y * 0.35 + TIME * 0.12)) * 0.6
						+ wet_noise(vec2(across * 23.0, world_position.y * 0.9 + TIME * 0.35)) * 0.4);
				ALBEDO *= 1.0 - rained_on * (0.14 + 0.16 * streak);
				ROUGHNESS = mix(ROUGHNESS, max(0.28, ROUGHNESS * 0.5), rained_on * (0.25 + 0.6 * streak));
			}
		}
	}
}
