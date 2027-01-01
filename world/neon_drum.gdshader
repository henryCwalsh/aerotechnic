shader_type spatial;
render_mode unshaded, shadows_disabled;
// The front of a washing machine in the shops of Neon Ward, drawn over the flat one of
// the map's model: a steel ring, a glass door with the drum behind it, and a panel with
// a display above. x and y are metres from the middle of the door. COLOR lights the drum.

const float DOOR = 0.165;
const float RING = 0.255;
// How far behind the door the drum ends.
const float DEEP = 0.34;

varying vec2 spot;
varying vec3 eye;
varying flat vec3 glow;
varying flat float which;

void vertex() {
	spot = VERTEX.xy;
	// From the front of the machine to the eye, as the machine sees it.
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	glow = COLOR.rgb;
	which = INSTANCE_CUSTOM.x;
}

float box(vec2 p, vec2 middle, vec2 half_size) {
	vec2 d = abs(p - middle) - half_size;
	float soft = max(fwidth(p.x), 0.0005);
	return 1.0 - smoothstep(-soft, soft, max(d.x, d.y));
}

void fragment() {
	float r = length(spot);
	float soft = max(fwidth(r), 0.0005);
	float panel = box(spot, vec2(0.0, 0.40), vec2(0.315, 0.058));
	if (r > RING && panel < 0.5) {
		discard;
	}
	vec3 look = normalize(eye);
	vec3 color;
	if (r < RING) {
		// The ring is round: lit from above, dark in the groove at the glass.
		float across = (r - DOOR) / (RING - DOOR);
		float round_ = sin(clamp(across, 0.0, 1.0) * PI);
		vec2 out_way = spot / max(r, 0.001);
		vec3 ring = vec3(0.10, 0.11, 0.12) * (0.35 + 0.9 * round_) + vec3(0.42, 0.46, 0.5) * pow(max(out_way.y * mix(1.0, -1.0, smoothstep(0.35, 0.65, across)), 0.0), 2.0) * round_;
		// Where the line of sight meets the side or the back of the drum.
		vec2 slope = -look.xy / max(look.z, 0.15);
		vec2 back = spot + slope * DEEP;
		float deep = 1.0;
		if (length(back) > DOOR) {
			float a = dot(slope, slope), b = dot(spot, slope), c = dot(spot, spot) - DOOR * DOOR;
			deep = clamp((-b + sqrt(max(b * b - a * c, 0.0))) / max(a, 0.0001) / DEEP, 0.0, 1.0);
			back = spot + slope * DEEP * deep;
		}
		float turn = TIME * (which > 0.35 ? 0.9 : 0.0) + which * 9.0;
		float angle = atan(back.y, back.x) + turn;
		float side = 1.0 - smoothstep(0.97, 1.0, deep);
		float far = length(back) / DOOR;
		// Three ribs along the side, rows of holes, and the washing that tumbles below.
		float rib = smoothstep(0.90, 0.98, cos(angle * 3.0));
		float holes = smoothstep(0.55, 0.8, sin(angle * 24.0) * sin(mix(far, deep, side) * 38.0));
		vec3 inside = glow * mix(0.55 - 0.3 * far, 0.16 + 0.5 * deep * deep, side) * (1.0 - 0.5 * holes) * (1.0 + 0.9 * rib * side);
		vec2 heap = back - vec2(0.02 * sin(turn * 2.0), -0.10 + 0.012 * sin(turn * 3.0));
		float cloth = smoothstep(0.085, 0.07, length(heap * vec2(0.62, 1.0)) + 0.008 * sin(heap.x * 90.0 + turn));
		inside = mix(inside, glow.gbr * 0.22 * (0.7 + 0.5 * sin(heap.x * 55.0 + heap.y * 30.0 + which * 20.0)), cloth);
		// The glass bulges out: a bright rim, and a streak of the lamp above.
		float bulge = r / DOOR;
		inside *= 1.0 - 0.55 * smoothstep(0.80, 1.0, bulge);
		inside += glow * 0.25 * smoothstep(0.86, 0.94, bulge) * smoothstep(1.0, 0.95, bulge);
		vec2 streak = spot / DOOR + look.xy * 0.25 - vec2(-0.30, 0.52);
		inside += vec3(0.5, 0.55, 0.6) * smoothstep(0.30, 0.0, length(streak * vec2(0.8, 2.4)));
		color = mix(inside, ring, smoothstep(-soft, soft, r - DOOR));
	} else {
		vec2 p = spot - vec2(0.0, 0.40);
		color = vec3(0.035, 0.038, 0.045) * (1.0 + 4.0 * smoothstep(0.045, 0.056, p.y));
		// A display with the minutes left, a knob and three small lights.
		float shown = box(p, vec2(-0.13, 0.0), vec2(0.095, 0.03));
		vec2 digit = vec2(fract((p.x + 0.215) / 0.055) - 0.5, p.y / 0.021);
		float bars = max(box(digit, vec2(0.0), vec2(0.30, 1.0)) - box(digit, vec2(0.0), vec2(0.14, 0.72)) * step(0.16, abs(digit.y)), 0.0);
		color = mix(color, glow * 0.06 + glow * 1.5 * bars * step(abs(p.x + 0.13), 0.083), shown);
		float knob = length(p - vec2(0.05, 0.0));
		color = mix(color, vec3(0.16, 0.17, 0.18) * (1.0 + 18.0 * p.y), smoothstep(0.032, 0.029, knob));
		color = mix(color, vec3(0.5), box(p, vec2(0.05, 0.017), vec2(0.003, 0.010)));
		vec2 light = vec2((fract((p.x - 0.12) / 0.05) - 0.5) * 0.05, p.y);
		float lit = step(0.12, p.x) * step(p.x, 0.27) * smoothstep(0.012, 0.009, length(light));
		color += lit * (floor((p.x - 0.12) / 0.05) == floor(which * 2.99) ? vec3(0.25, 1.6, 0.5) : vec3(0.10, 0.03, 0.02));
	}
	ALBEDO = color;
}
