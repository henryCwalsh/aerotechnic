// Shared by everything of the grimoire that can burn.

// 0 is dark ink, 1 is a blaze. Set per mesh, see models/grimoire.gd.
instance uniform float glow : hint_range(0.0, 1.0), instance_index(0) = 0.0;
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
uniform sampler2D fire_noise : filter_linear_mipmap, repeat_enable;

// Embers that creep along the lines. mark is how much of a line is here, halo
// the shine around it, at a place in metres.
vec3 embers(float mark, float halo, vec2 at, vec3 paper) {
	float slow = texture(fire_noise, at * 9.0 + vec2(TIME * 0.021, TIME * 0.055)).r;
	float quick = texture(fire_noise, at * 21.0 + vec2(-TIME * 0.05, TIME * 0.13)).g;
	float lively = slow * 0.65 + quick * 0.35;
	// It starts at the hottest places and spreads from there.
	float heat = smoothstep(1.02 - glow * 1.1, 1.42 - glow * 1.05, lively + 0.42 * glow) * mark;
	vec3 fire = mix(vec3(0.50, 0.012, 0.0), vec3(1.0, 0.105, 0.004), smoothstep(0.05, 0.45, heat));
	fire = mix(fire, vec3(1.0, 0.33, 0.025), smoothstep(0.45, 1.0, heat * (0.15 + 1.25 * lively)));
	float shine = halo * glow * glow * (0.55 + 0.7 * slow);
	return fire * heat * mix(0.5, 2.1, glow) + paper * vec3(1.0, 0.20, 0.03) * shine * 1.1;
}
