shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
// What the railgun leaves in the air: a white-hot line that fades to blue while
// two thin strands unwind around it. A ribbon that always faces the camera.

// 0 is the moment of the shot, 1 is gone.
instance uniform float age = 1.0;
instance uniform float metres = 1.0;
uniform vec3 light : source_color = vec3(0.05, 0.48, 1.0);
uniform float wide = 0.11;

varying float along;

void vertex() {
	vec3 way = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz + way * (UV.y - 0.5);
	vec3 look = at - CAMERA_POSITION_WORLD;
	// Never thinner than a few pixels, so it is also seen from across the map.
	float half_width = max(wide, length(look) * 0.016);
	VERTEX = at + normalize(cross(way, look)) * (UV.x * 2.0 - 1.0) * half_width;
	along = (1.0 - UV.y) * metres;
}

void fragment() {
	float off = UV.x * 2.0 - 1.0;
	float left = 1.0 - age;
	float core = exp(-off * off * mix(70.0, 30.0, age)) * left * left * left * 2.2;
	float haze = exp(-off * off * 9.0) * left * left * 0.32;
	float turn = along * 5.5 - age * 5.0;
	float spread = mix(0.12, 0.62, sqrt(age));
	float strands = 0.0;
	for (int i = 0; i < 2; i++) {
		float gap = off - sin(turn + float(i) * 3.14159) * spread;
		strands += exp(-gap * gap * 260.0) * (0.55 + 0.45 * cos(turn + float(i) * 3.14159));
	}
	// Soft at both ends, and thin right in front of whoever fires.
	float ends = smoothstep(0.0, 0.35, along) * smoothstep(0.0, 0.15, metres - along);
	float sides = smoothstep(1.0, 0.7, abs(off));
	float glow = core + (haze + strands * left * 0.9);
	// More than white, so that it also blooms in front of a bright sky.
	ALBEDO = mix(light * 3.0, vec3(3.0), clamp(core * 0.7, 0.0, 0.85));
	ALPHA = clamp(glow, 0.0, 1.0) * ends * sides;
}
