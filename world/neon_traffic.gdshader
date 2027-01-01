shader_type spatial;
render_mode unshaded, shadows_disabled;
// Moves everything in world/neon_traffic.gd along its lane, over and over. Each one looks
// to its own -Z, and its custom numbers are: where it starts (0 to 1), rounds per second,
// the length of the lane in metres, and its size.

uniform float grow = 0.0;
uniform float shine = 2.4;

varying vec4 look;

void vertex() {
	float done = fract(INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.y);
	// Small at both ends, so that nothing pops up.
	float size = INSTANCE_CUSTOM.w * smoothstep(0.0, 0.015, done) * smoothstep(1.0, 0.985, done);
	vec3 move = vec3(0.0, 0.0, -done * INSTANCE_CUSTOM.z);
	float away = distance((MODEL_MATRIX * vec4(move, 1.0)).xyz, CAMERA_POSITION_WORLD);
	VERTEX = VERTEX * size * (1.0 + grow * away * 0.006) + move;
	// The hull is a bit brighter on top and dark below: there is no light out here.
	vec3 own = NORMAL.y > 0.5 ? vec3(0.16) : NORMAL.y < -0.5 ? vec3(0.035) : vec3(0.08);
	// COLOR holds corner times instance. Hulls have white corners, or dark ones for glass.
	look = vec4(COLOR.rgb * (COLOR.a > 0.01 ? vec3(COLOR.a * shine) : own), 1.0);
}

void fragment() {
	ALBEDO = look.rgb;
}
