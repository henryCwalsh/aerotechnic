// What the mirrored picture of FloorMirror is raised by. Real water mirrors little
// from above, and a wall would be lost in it, so all of it is RAISED times as bright.
// Signs are far brighter than a picture can show them next to dark walls: what is
// brighter than GLARE_FROM gets up to GLARE times more, and a bit whiter.
const float RAISED = 2.2;
const float GLARE = 1.6;
const float GLARE_FROM = 0.25;
const float GLARE_WHITE = 0.10;

vec3 with_glare(vec3 color) {
	float most = max(color.r, max(color.g, color.b));
	float glare = smoothstep(GLARE_FROM, 1.0, most);
	return mix(color, vec3(most), GLARE_WHITE * glare) * RAISED * (1.0 + GLARE * glare);
}
