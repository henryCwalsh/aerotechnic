shader_type spatial;
render_mode unshaded, shadows_disabled;
// Neon tubes and screens. Strength above 1 blooms.

uniform vec3 color : source_color = vec3(1.0, 0.2, 0.5);
uniform float strength = 2.0;
// Pale in the middle of a tube.
uniform float core = 0.25;
// How much it breathes, and how far it buzzes now and then.
uniform float breathe = 0.0;
uniform float scan = 0.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 shown = mix(color, vec3(1.0), core * facing * facing * facing * 0.7);
	float beat = 1.0 - breathe * (0.5 + 0.5 * sin(TIME * 2.1 + world_position.x));
	float lines = 1.0 - scan * (0.5 + 0.5 * sin((world_position.y + TIME * 0.35) * 46.0));
	ALBEDO = shown * strength * beat * lines * COLOR.rgb;
}
