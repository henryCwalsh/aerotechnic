// Makes players easy to find: a thin bright outline and a least brightness, so
// that nobody vanishes in the shade. Off for anything that is no player.

uniform vec3 rim_color : source_color = vec3(1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.0;
uniform float least_light : hint_range(0.0, 0.5) = 0.0;

// position is seen from the camera. The outline grows a little with distance.
vec3 player_light(vec3 color, vec3 normal, vec3 view, vec3 position) {
	float edge = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 2.5);
	float far = smoothstep(4.0, 35.0, length(position));
	return color * least_light + rim_color * edge * rim_strength * mix(0.45, 1.0, far);
}
