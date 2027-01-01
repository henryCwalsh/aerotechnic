shader_type canvas_item;
// The ground of the minimap: a part of the picture of a floor, on black, in a round
// or square shape with a thin edge. The picture turns and moves by these numbers
// only, so nothing has to be drawn again.

uniform sampler2D now : repeat_disable, filter_linear_mipmap;
// The floor before this one, and how much of the new one shows already.
uniform sampler2D before : repeat_disable, filter_linear_mipmap;
uniform float fresh = 1.0;
// The place in the picture under the middle, and how far it is from the left end to
// the right, and from the top to the bottom.
uniform vec2 middle = vec2(0.5);
uniform vec2 across = vec2(1.0, 0.0);
uniform vec2 down = vec2(0.0, 1.0);
// In pixels.
uniform vec2 area = vec2(200.0);
uniform float edge = 1.2;
uniform bool is_round = true;
uniform float opacity = 0.7;
uniform vec4 back : source_color = vec4(0.015, 0.015, 0.02, 0.88);

void fragment() {
	vec2 at = UV - 0.5;
	vec2 place = middle + across * at.x + down * at.y;
	vec4 picture = mix(texture(before, place), texture(now, place), fresh);
	vec2 inside = step(vec2(0.0), place) * step(place, vec2(1.0));
	picture.a *= inside.x * inside.y;
	// Walls stay readable when the floor is nearly see-through.
	float line = smoothstep(0.62, 0.9, picture.g);
	picture.a *= mix(opacity, 0.35 + 0.65 * opacity, line);
	float ground = back.a * opacity;
	float alpha = picture.a + ground * (1.0 - picture.a);
	vec3 color = (picture.rgb * picture.a + back.rgb * ground * (1.0 - picture.a)) / max(alpha, 0.001);
	// Pixels to the edge of the shape.
	vec2 from = abs(at) * area;
	float left = is_round ? area.x * 0.5 - length(at * area) : min(area.x * 0.5 - from.x, area.y * 0.5 - from.y);
	float rim = 1.0 - clamp(left - edge, 0.0, 1.0);
	color = mix(color, vec3(1.0), rim * 0.55);
	alpha = max(alpha, rim * 0.55) * clamp(left, 0.0, 1.0);
	COLOR = vec4(color, alpha);
}
