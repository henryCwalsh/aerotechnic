shader_type spatial;
// What the detailed maps are made of: the textures of art/maps/map_textures.py,
// in the light that art/bake_light.gd worked out. Colours of the corners vary a
// texture from piece to piece.

#include "res://world/atmosphere/light_volume.gdshaderinc"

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
	}
}
