// Signs are far brighter than a picture can show them next to dark walls, and wet
// ground shows that. What is brighter than GLARE_FROM gets up to this much more.
// Walls and players do not.
const float GLARE = 3.0;
const float GLARE_FROM = 0.25;

vec3 with_glare(vec3 color) {
	return color * (1.0 + GLARE * smoothstep(GLARE_FROM, 1.0, max(color.r, max(color.g, color.b))));
}
