// Shared by the arm materials. UV and UV2.x hold where a point is on the resting
// hand, in decimetres, so the fine patterns stay put when the fingers bend.
// CUSTOM0 is the place in the painted pictures of art/arm_paint.py. COLOR is the
// resting normal, and how open the point is.
// All bumps are stored as slopes, how fast the height changes, and not as heights
// or normals: that stays smooth however close the hand comes, and needs no tangents.

uniform float z_clip : hint_range(0.01, 1.0) = 0.3;

// STEEPEST in art/arm_paint.py.
const float STEEPEST = 1.6;

varying vec3 place;
varying vec3 facing;
varying vec2 chart;

// For vertex(). The model file stores the second UV coordinate upside down.
#define READ_PLACE \
	place = vec3(UV.x, 1.0 - UV.y, UV2.x); \
	facing = COLOR.rgb * 2.0 - 1.0; \
	chart = CUSTOM0.xy; \
	Z_CLIP_SCALE = z_clip;

vec3 sides(vec3 n) {
	vec3 b = pow(abs(n), vec3(5.0));
	return b / dot(b, vec3(1.0));
}

// A fine pattern seen from three sides. xyz is its slope on the resting hand, w
// its height from 0 to 1.
vec4 pattern(sampler2D image, vec3 p, vec3 blend) {
	vec3 x = texture(image, p.yz).rgb;
	vec3 y = texture(image, p.xz).rgb;
	vec3 z = texture(image, p.xy).rgb;
	vec2 sx = (x.rg * 2.0 - 1.0) * blend.x;
	vec2 sy = (y.rg * 2.0 - 1.0) * blend.y;
	vec2 sz = (z.rg * 2.0 - 1.0) * blend.z;
	return vec4(vec3(sy.x + sz.x, sx.x + sz.y, sx.y + sy.y) * STEEPEST, dot(vec3(x.b, y.b, z.b), blend));
}

// Height one pixel to the right and one down, in millimetres, from the slope of a
// painted picture of this many millimetres.
vec2 painted_rise(vec2 slope, vec2 size) {
	vec2 way = (slope * 2.0 - 1.0) * STEEPEST * size * vec2(1.0, -1.0);
	return vec2(dot(way, dFdx(chart)), dot(way, dFdy(chart)));
}

vec2 pattern_rise(vec3 slope) {
	return vec2(dot(slope, dFdx(place)), dot(slope, dFdy(place))) * 100.0;
}

// Turns a normal by how much the height changes from this pixel to the next ones.
vec3 bumped(vec3 n, vec3 position, vec2 rise) {
	vec3 across = dFdx(position);
	vec3 along = dFdy(position);
	vec3 r1 = cross(along, n);
	vec3 r2 = cross(n, across);
	float size = dot(across, r1);
	return normalize(abs(size) * n - sign(size) * (rise.x * r1 + rise.y * r2) * 0.001);
}

// Below 1 where bending pushes the surface together, above 1 where it is stretched.
float stretched(vec3 position) {
	float now = length(cross(dFdx(position), dFdy(position)));
	float resting = length(cross(dFdx(place), dFdy(place))) * 0.01;
	return now / max(resting, 1e-12);
}
