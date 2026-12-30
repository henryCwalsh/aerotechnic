shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// One bullet impact: sparks that fly out and a puff of dust, on one square that
// faces the camera.

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;
instance uniform vec3 spark_color : source_color = vec3(1.0, 0.8, 0.4);
instance uniform vec3 dust_color : source_color = vec3(0.6);
instance uniform float dust = 0.5;

const float SECTORS = 11.0;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 47453.5453);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(length(MODEL_MATRIX[0].xyz) * vec4(1, 0, 0, 0),
			length(MODEL_MATRIX[1].xyz) * vec4(0, 1, 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	at.y -= 0.35 * age * age;  // Sparks fall.
	float far = length(at);
	float sector = (atan(at.y, at.x) / TAU + 0.5) * SECTORS;
	float id = floor(sector);
	float across = abs(fract(sector) - 0.25 - 0.5 * hash(id)) * far * TAU / SECTORS;
	float reach = (0.35 + 0.6 * hash(id + 31.0)) * (1.0 - pow(1.0 - age, 2.5));
	float tail = reach * (0.35 + 0.65 * age);
	float streak = (1.0 - smoothstep(0.012, 0.036, across)) * smoothstep(tail - 0.05, reach, far) * step(far, reach);
	streak *= 1.0 - smoothstep(0.55, 1.0, age);
	float cloud = 1.0 - smoothstep(0.0, 0.16 + 0.42 * sqrt(age), far + 0.06 * sin(atan(at.y, at.x) * 5.0 + seed * 9.0));
	cloud *= dust * (1.0 - age);
	float hot = (1.0 - smoothstep(0.0, 0.16, far)) * (1.0 - smoothstep(0.0, 0.25, age));
	float bright = clamp(streak + hot, 0.0, 1.0);
	ALBEDO = mix(dust_color, spark_color * 1.4, bright);
	ALPHA = clamp(cloud + bright, 0.0, 1.0);
}
