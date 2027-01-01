shader_type spatial;
render_mode cull_disabled;
// Fish that swim in a circle around the middle of the map. The mesh stays where it is,
// so this costs as much as one still picture.

uniform vec3 color : source_color = vec3(0.7, 0.8, 0.85);
uniform float speed = 0.06;

void vertex() {
	// UV.x is a number of its own for each fish, UV.y goes from nose to tail.
	float turn = TIME * speed * (0.9 + 0.2 * UV.x);
	VERTEX.y += sin(TIME * 0.7 + UV.x * 40.0) * 0.35;
	vec2 wag = normalize(VERTEX.xz + vec2(0.001)) * sin(TIME * 9.0 + UV.x * 60.0) * 0.10 * UV.y;
	VERTEX.xz += wag;
	VERTEX.xz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xz;
}

void fragment() {
	ALBEDO = color * COLOR.rgb;
	ROUGHNESS = 0.35;
	METALLIC = 0.3;
}
