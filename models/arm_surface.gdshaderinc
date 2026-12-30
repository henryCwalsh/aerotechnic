// Shared by the arm materials. They paint by where a point is on the resting
// hand, so the pattern stays put when the fingers bend, without any seams.
// UV and UV2 hold that place in decimetres; UV2.y is the height above the
// middle of its finger. COLOR is the resting normal, and how open it is.

uniform float z_clip : hint_range(0.01, 1.0) = 0.3;

varying vec3 place;
varying vec3 facing;
varying float height_on_finger;

// For vertex(). The model file stores the second UV coordinate upside down.
#define READ_PLACE \
	place = vec3(UV.x, 1.0 - UV.y, UV2.x); \
	height_on_finger = (1.0 - UV2.y) * 100.0; \
	facing = COLOR.rgb * 2.0 - 1.0; \
	Z_CLIP_SCALE = z_clip;

vec3 sides(vec3 n) {
	vec3 b = pow(abs(n), vec3(5.0));
	return b / dot(b, vec3(1.0));
}

vec3 three_way(sampler2D image, vec3 p, vec3 blend) {
	return texture(image, p.yz).rgb * blend.x + texture(image, p.xz).rgb * blend.y + texture(image, p.xy).rgb * blend.z;
}

// Turns a normal by a height in metres, given here and one pixel to each side.
vec3 bumped(vec3 n, vec3 position, float here, float right, float up) {
	vec3 across = dFdx(position);
	vec3 along = dFdy(position);
	vec3 r1 = cross(along, n);
	vec3 r2 = cross(n, across);
	float size = dot(across, r1);
	return normalize(abs(size) * n - sign(size) * ((right - here) * r1 + (up - here) * r2));
}
