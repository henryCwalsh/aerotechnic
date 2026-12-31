shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
// A mouthful of smoke from your own mouth. Every square is one puff, moved from here, so the whole
// cloud is drawn at once. It is blown along -Z.

instance uniform float age = 0.0;  // 0 to 1.
instance uniform float seed = 0.0;

varying flat float id;
varying flat float puff_age;

float hash(float n) {
	return fract(sin(n * 91.345 + seed * 17.13) * 47453.5453);
}

void vertex() {
	id = float(INSTANCE_ID);
	float share = id / 12.0;
	// Blown out one after another.
	float birth = share * 0.28;
	puff_age = clamp((age - birth) / (0.72 - 0.10 * hash(id)), 0.0, 1.0);
	float blown = 1.0 - pow(1.0 - puff_age, 3.0);
	float size = 0.05 + 0.20 * blown;
	float rise = 0.06 * puff_age * puff_age;
	// Parts to both sides, low in the view.
	float side = mod(id, 2.0) * 2.0 - 1.0;
	vec3 at = vec3(side * (0.10 + (0.35 + 0.55 * hash(id + 11.0)) * blown), -0.20 - 0.22 * blown, -0.42 - 0.55 * blown);
	// Not born yet, or gone: no size.
	size *= step(0.001, puff_age) * step(puff_age, 0.999);
	vec4 world = MODEL_MATRIX * vec4(at, 1.0);
	world.y += rise;
	float spin = (hash(id + 6.0) - 0.5) * 1.6 * puff_age;
	vec2 corner = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * VERTEX.xy;
	VERTEX = (VIEW_MATRIX * world).xyz + vec3(corner * size * 2.0, 0.0);
}

void fragment() {
	vec2 at = (UV - 0.5) * 2.0;
	at.y = -at.y;
	float around = atan(at.y, at.x);
	float far = length(at);
	// Round bulges along the edge, like a drawn cloud.
	float bulge = abs(sin(around * 3.5 + id * 1.7 + seed)) * 0.12 + abs(sin(around * 2.0 - id)) * 0.06;
	bulge = mix(0.10, bulge, smoothstep(0.35, 0.8, far));
	float edge = 0.72 + bulge;
	float body = smoothstep(edge, edge - mix(0.16, 0.65, puff_age), far);
	float light = clamp(0.55 + 0.5 * at.y / 0.8, 0.0, 1.0);
	float fade = 1.0 - smoothstep(0.35, 1.0, puff_age);
	ALBEDO = mix(vec3(0.52, 0.53, 0.57), vec3(0.95, 0.95, 0.96), light);
	ALPHA = body * fade * 0.22;
	// Never over the middle of the view, whichever way you turn.
	vec2 view = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	ALPHA *= smoothstep(0.14, 0.34, length(view)) * smoothstep(-0.02, 0.12, view.y);
	// Thins out right in front of the camera.
	ALPHA *= smoothstep(0.12, 0.45, -VERTEX.z);
}
