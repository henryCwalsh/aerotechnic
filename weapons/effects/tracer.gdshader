shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

instance uniform float strength = 1.0;
varying float along;

void vertex() {
	along = 0.5 - VERTEX.z;
}

void fragment() {
	// Pale and never brighter than white, so it does not glow. It is thinnest
	// where it starts, near the eye of whoever fires.
	ALBEDO = vec3(0.86, 0.87, 0.88);
	ALPHA = strength * smoothstep(0.0, 0.6, along);
}
