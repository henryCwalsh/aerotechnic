shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, fog_disabled;
// The surface of the sea, seen from the bottom.

uniform vec3 deep : source_color = vec3(0.05, 0.42, 0.5);
uniform vec3 bright : source_color = vec3(0.75, 1.0, 0.95);
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
// Over the middle of the map the sun breaks through.
uniform vec2 sun = vec2(-30.0, 0.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = place.xz * 0.02;
	float a = texture(grain, at + vec2(TIME * 0.008, 0.0)).g;
	float b = texture(grain, at * 1.7 - vec2(0.0, TIME * 0.011)).g;
	float line = pow(1.0 - abs(a - b) * 2.4, 9.0);
	float near = exp(-length(place.xz - sun) * 0.022);
	float far = exp(-length(place.xz) * 0.012);
	ALBEDO = mix(deep * 0.55, mix(deep, bright, clamp(near * 0.9 + line * 0.5, 0.0, 1.0)), far);
}
