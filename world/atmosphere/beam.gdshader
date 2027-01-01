shader_type spatial;
render_mode skip_vertex_transform, unshaded, blend_mul, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// One shaft of light below a lamp, or the haze before a sign. See beams.gd, which gives
// the width, the height and the kind (1 is a shaft) as custom numbers.
// It makes what is behind it brighter by a share of itself, and adds no light of its own:
// that would wash out the dark, and with it players who stand out from it.

uniform float strength = 0.5;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;

varying flat vec3 tint;
varying flat float shaft;
varying vec2 at;
varying vec3 place;

void vertex() {
	vec3 spot = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - spot;
	float away = length(to_eye);
	to_eye /= max(away, 0.01);
	shaft = INSTANCE_CUSTOM.z;
	// A shaft stays upright. Haze looks straight at the eye.
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye) + vec3(0.0001, 0.0, 0.0));
	vec3 up = mix(normalize(cross(to_eye, right)), vec3(0.0, 1.0, 0.0), shaft);
	// Across from -1 to 1, and down from 0 to 1.
	at = vec2(VERTEX.x * 2.0, 0.5 - VERTEX.y);
	place = spot + right * at.x * 0.5 * INSTANCE_CUSTOM.x + up * (mix(0.42, 0.0, shaft) - at.y) * INSTANCE_CUSTOM.y;
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	// An upright card has no side to show to an eye right above or below it. White
	// light looks brighter than coloured light, so it gets less.
	tint = COLOR.rgb / (0.5 + dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722)));
	tint *= mix(1.0, 1.0 - smoothstep(0.5, 0.9, abs(to_eye.y)), shaft) * (1.0 - smoothstep(55.0, 90.0, away));
}

void fragment() {
	// A cone that widens downwards and is brightest at the lamp.
	float beside = at.x / mix(0.16, 0.6, at.y);
	float high = clamp(1.0 - at.y, 0.0, 1.0);
	float cone = exp(-beside * beside * 2.2) * high * sqrt(high) * smoothstep(0.0, 0.05, at.y);
	cone *= smoothstep(1.0, 0.7, abs(at.x));
	// A ball, a little longer below.
	vec2 off = vec2(at.x, (at.y - 0.42) / (at.y < 0.42 ? 0.42 : 0.58));
	float ball = pow(max(1.0 - dot(off, off), 0.0), 2.0);
	// Less in the middle: a sign that got brighter would glare over whoever is next to it.
	ball *= smoothstep(-0.05, 0.3, dot(off, off));
	float shape = mix(ball * 0.28, cone * 1.5, shaft);
	float slow = TIME * 0.012;
	float drift = texture(grain, place.xy * 0.09 + place.z * 0.07 + vec2(slow, slow * 0.6)).g + texture(grain, place.zy * 0.17 - vec2(slow * 1.3, slow)).g;
	shape *= mix(0.55, 1.35, smoothstep(0.45, 1.25, drift));
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	// Soft where it meets a wall. Haze is deep: it covers the wall of its sign and whoever
	// is just in front of it, or they would stand out less from the brighter wall.
	shape *= smoothstep(mix(-4.0, 0.0, shaft), mix(-2.5, 0.8, shaft), gap);
	// Gone right in front of the eye.
	shape *= smoothstep(1.0, 5.0, -VERTEX.z);
	ALBEDO = 1.0 + tint * shape * strength;
}
