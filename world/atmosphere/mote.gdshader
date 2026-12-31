shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, specular_disabled, fog_disabled;
// A speck of dust. The sun and lamps light it, so it only shows in the light.

uniform vec3 color : source_color = vec3(1.0);

varying float shown;

void vertex() {
	mat4 turned = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	turned = turned * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
	float far = -(MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z;
	// Fades in and out over its life, close to the eye and at the edge.
	float life = INSTANCE_CUSTOM.y;
	shown = smoothstep(0.0, 0.2, life) * smoothstep(1.0, 0.8, life) * smoothstep(1.0, 2.2, far) * smoothstep(9.0, 6.0, far);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
	ALPHA = smoothstep(0.5, 0.1, length(UV - 0.5)) * shown * 0.55;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.32;
}
