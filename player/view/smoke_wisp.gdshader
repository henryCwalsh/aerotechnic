shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// Smoke curling up from something that glows. Each square is one small puff;
// close together they make a thread.

instance uniform float strength = 1.0;
uniform float lifetime = 0.9;

varying flat float share;

void vertex() {
	share = INSTANCE_CUSTOM.y;
	// The sway belongs to the moment a puff was born, so the thread snakes.
	float born = TIME - share * lifetime;
	float sway = 0.045 * share * (0.4 + share);
	vec4 world = MODEL_MATRIX[3];
	world.x += sin(born * 7.0) * sway + sin(born * 3.1) * sway * 0.7;
	world.z += cos(born * 5.6) * sway;
	float size = mix(0.008, 0.042, share) * (0.6 + 0.6 * strength);
	VERTEX = (VIEW_MATRIX * world).xyz + vec3(VERTEX.xy * size * 2.0, 0.0);
}

void fragment() {
	float far = length((UV - 0.5) * 2.0);
	ALBEDO = vec3(0.80, 0.81, 0.84);
	ALPHA = smoothstep(1.0, 0.1, far) * smoothstep(0.0, 0.05, share) * pow(1.0 - share, 1.4) * mix(0.12, 0.36, strength);
	ALPHA *= smoothstep(0.08, 0.25, -VERTEX.z);
}
