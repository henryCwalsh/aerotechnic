shader_type spatial;
render_mode cull_disabled;
// The wings of the golden core. They beat, bend with every beat and can fold
// around the ball. Vertex colour red is the way across a feather, blue along it.

instance uniform vec3 tint : source_color, instance_index(0) = vec3(1.0, 0.72, 0.34);
// How far they beat, from 0 to 1.
instance uniform float flap : instance_index(1) = 1.0;
// 1 lies around the ball.
instance uniform float fold : instance_index(2) = 0.0;
uniform vec3 color : source_color = vec3(0.95, 0.86, 0.66);
uniform vec3 vein_color : source_color = vec3(0.86, 0.6, 0.22);
uniform float finish_metallic : hint_range(0.0, 1.0) = 0.75;
uniform float finish_roughness : hint_range(0.0, 1.0) = 0.3;
// The arm is plain metal.
uniform float veins : hint_range(0.0, 1.0) = 1.0;
uniform float beats = 7.0;
uniform float z_clip : hint_range(0.01, 1.0) = 1.0;

// The same as in art/snitch.py, turned to Godot's axes.
const vec2 ROOT = vec2(0.262, 0.070);
const vec3 ACROSS = vec3(0.0, 0.768, 0.64);
const vec3 AWAY = vec3(0.0, 0.64, -0.768);
const float BALL = 0.283;

void vertex() {
	float side = sign(VERTEX.x);
	vec3 from_root = vec3(abs(VERTEX.x) - ROOT.x, VERTEX.y - ROOT.y, VERTEX.z);
	float along = max(from_root.x, 0.0);
	float high = dot(from_root, ACROSS);
	float off = dot(from_root, AWAY);
	// Open: the whole wing turns up and down, and the tip comes later.
	float beat = TIME * beats * TAU - along * 3.2;
	float turn = 0.16 + flap * (0.62 + along * 0.5) * sin(beat);
	float twist = flap * 0.45 * cos(beat) * smoothstep(0.0, 0.3, along);
	vec3 leaf = vec3(from_root.x, ACROSS.yz * high + AWAY.yz * off);
	leaf.yz = mat2(vec2(cos(twist), sin(twist)), vec2(-sin(twist), cos(twist))) * leaf.yz;
	vec2 beaten = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * leaf.xy;
	vec3 open = vec3(ROOT.x + beaten.x, ROOT.y + beaten.y, leaf.z);
	// Folded: around the back of the ball, and it still trembles a little.
	float around = from_root.x * 0.80 / BALL;
	float up = asin(ROOT.y / BALL) + high * 0.95 / BALL;
	float out_to = BALL + 0.004 + off + along * (0.035 + 0.02 * sin(TIME * 23.0) * pow(max(0.0, sin(TIME * 1.7)), 6.0));
	vec3 folded = out_to * vec3(cos(up) * cos(around), sin(up), cos(up) * sin(around));
	VERTEX = mix(open, folded, fold);
	VERTEX.x *= side;
	Z_CLIP_SCALE = z_clip;
}

void fragment() {
	// Bent this much, the normals of the mesh are no use any more.
	vec3 flat_normal = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	NORMAL = dot(flat_normal, VIEW) < 0.0 ? -flat_normal : flat_normal;
	float across = abs(COLOR.r * 2.0 - 1.0);
	float fine = fwidth(COLOR.r) * 3.0;
	float stem = 1.0 - smoothstep(0.07, 0.12 + fine, across);
	float barbs = abs(fract(COLOR.b * 26.0 - across * 1.6) - 0.5) * 2.0;
	barbs = mix(barbs, 0.5, clamp(fwidth(COLOR.b) * 26.0, 0.0, 1.0));
	float edge = smoothstep(0.80, 0.97, across);
	float golden = max(max(stem, edge * 0.8), barbs * 0.30) * veins + (1.0 - veins);
	ALBEDO = mix(color * (0.82 + 0.18 * barbs), vein_color, golden);
	METALLIC = finish_metallic;
	ROUGHNESS = finish_roughness + 0.12 * barbs * veins;
	// Light falls through, and the team's colour runs along the stems.
	BACKLIGHT = color * 0.2 * veins;
	EMISSION = tint * (0.10 + 0.55 * stem * (1.0 - COLOR.b)) * veins;
}
