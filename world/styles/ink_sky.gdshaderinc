// The sky of Inkwash near the horizon, as sky.gdshader draws it. What fades into this
// is lost in the mist: the far layers of the skyline have no lower edge.

uniform vec3 sky_low : source_color = vec3(0.937, 0.910, 0.847);
uniform vec3 sky_high : source_color = vec3(0.851, 0.831, 0.776);
uniform float haze = 0.6;
uniform vec3 ink : source_color = vec3(0.14, 0.16, 0.21);

vec3 mist_toward(vec3 way) {
	return mix(sky_low, sky_high, 1.0 - exp(-max(way.y, 0.0) / haze));
}

// Mixed as the eye sees it, so that pale washes stay pale.
vec3 washed(vec3 below, vec3 over, float much) {
	return pow(mix(pow(below, vec3(0.4545)), pow(over, vec3(0.4545)), clamp(much, 0.0, 1.0)), vec3(2.2));
}
