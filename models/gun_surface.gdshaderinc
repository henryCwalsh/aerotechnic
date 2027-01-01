// What every gun is made of: a grain of its own, then broad changes, worn edges,
// dirt in the gaps, scratches and fingerprints. Pictures by art/gun_surfaces.py.
// Vertex colour red marks edges, green is how open the surface is to light, and
// blue is how much hands, holster and bolt rub there.

uniform vec3 finish_color : source_color = vec3(0.1);
uniform float finish_metallic : hint_range(0.0, 1.0) = 0.5;
uniform float finish_roughness : hint_range(0.0, 1.0) = 0.5;
// What shows where the finish is gone.
uniform vec3 worn_color : source_color = vec3(0.6);
uniform float worn_metallic : hint_range(0.0, 1.0) = 1.0;
uniform float worn_roughness : hint_range(0.0, 1.0) = 0.3;
uniform float wear : hint_range(0.0, 1.0) = 0.5;
uniform float bump : hint_range(0.0, 2.0) = 0.4;
// How much the grain changes the colour.
uniform float tone : hint_range(0.0, 2.0) = 0.5;
uniform float scratched : hint_range(0.0, 1.0) = 0.6;
uniform float smudged : hint_range(0.0, 1.0) = 0.5;
uniform float dusty : hint_range(0.0, 1.0) = 0.4;
// Repeats of the grain per metre.
uniform float detail_scale = 8.0;
// In metres. Moves the marks, so that not every material has the same ones.
uniform vec3 detail_shift = vec3(0.0);
uniform float z_clip : hint_range(0.01, 1.0) = 0.3;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scratches : filter_linear_mipmap_anisotropic, repeat_enable;

const vec3 OIL = vec3(0.012, 0.010, 0.008);
const vec3 DUST = vec3(0.13, 0.115, 0.095);
// Repeats per metre of the clouds and fingerprints, the nicks and dust, and the scratches.
const float BROAD = 2.7;
const float FINE = 7.3;
const float SCRATCH = 4.4;

varying vec3 place;
varying vec3 share;

// Reads a picture from the three sides, and only from those that count: on a flat
// side that is one. Its first axis always runs along the barrel.
vec4 three_way(sampler2D image, float scale, vec3 part) {
	vec3 at = (place + detail_shift) * scale;
	vec3 right = dFdx(at);
	vec3 down = dFdy(at);
	vec4 sum = vec4(0.0);
	if (part.x > 0.0) {
		sum += textureGrad(image, at.zy, right.zy, down.zy) * part.x;
	}
	if (part.y > 0.0) {
		sum += textureGrad(image, at.zx, right.zx, down.zx) * part.y;
	}
	if (part.z > 0.0) {
		sum += textureGrad(image, at.xy, right.xy, down.xy) * part.z;
	}
	return sum;
}

// Which way a slope of three_way leans, in the space of the model.
vec3 lean(vec2 slope, vec3 part) {
	slope = slope * 2.0 - 1.0;
	return vec3(slope.y * part.y + slope.x * part.z, slope.y * (part.x + part.z), slope.x * (part.x + part.y));
}

struct Skin {
	vec3 color;
	float metallic;
	float roughness;
	float ao;
	vec3 slope;
};

Skin gun_skin(vec3 paint, float away) {
	// At the rim of tiny triangles they can come out far above 1, which sparkles.
	float edge = clamp(paint.r, 0.0, 1.0);
	float open = clamp(paint.g, 0.0, 1.0);
	float rubbed = clamp(paint.b, 0.0, 1.0);
	vec3 part = max(share - 0.06, 0.0);
	part /= part.x + part.y + part.z;

	vec4 broad = three_way(marks, BROAD, part);
	vec4 coat = vec4(0.5);
	vec4 fine = vec4(0.5, 0.5, 0.0, 0.0);
	vec4 cuts = vec4(0.5, 0.5, 0.0, 0.0);
	// On the gun of somebody far away none of this can be seen.
	float near = 1.0 - smoothstep(3.0, 7.0, away);
	if (near > 0.0) {
		coat = mix(coat, three_way(grain, detail_scale, part), near);
		fine = mix(fine, three_way(marks, FINE, part), near);
		cuts = mix(cuts, three_way(scratches, SCRATCH, part), near);
	}

	// Things rub in some places more than in others, also where nobody painted it.
	float busy = clamp(rubbed + smoothstep(0.45, 0.95, broad.r) * 0.45 + 0.12, 0.0, 1.0);

	Skin skin;
	skin.color = finish_color * (1.0 + (coat.b - 0.5) * 2.0 * tone) * (0.86 + 0.28 * broad.r);
	skin.roughness = finish_roughness + (coat.a - 0.5) * 0.35 + (0.5 - broad.r) * 0.14;
	skin.metallic = finish_metallic;
	skin.slope = lean(coat.rg, part) * bump;

	// Nicks along the edges, and a finish rubbed thin beside them.
	float limit = 1.0 - wear * edge * (0.35 + 0.75 * busy);
	float nicks = fine.g * 0.72 + broad.g * 0.28;
	// No harder than a pixel, or they flicker when the gun sways.
	float soft = 0.05 + fwidth(nicks) * 0.8;
	float worn = smoothstep(limit - soft, limit + soft, nicks + 0.05) * smoothstep(0.0, 0.2, edge * wear);
	float thin = max(edge * wear * (0.3 + 0.5 * broad.g), rubbed * rubbed * 0.65 * smoothstep(0.2, 0.8, broad.r * 0.55 + nicks * 0.45));
	// Scratches: the light ones only polish, the deep ones go through the finish.
	float hair = cuts.b * scratched * (0.25 + 0.75 * busy);
	float deep = cuts.a * scratched * smoothstep(0.2, 0.6, busy);
	float bare = clamp(max(max(worn, thin), max(hair * 0.30, deep * 0.85)), 0.0, 1.0);
	skin.color = mix(skin.color, worn_color * (0.8 + 0.4 * coat.b), bare);
	skin.metallic = mix(skin.metallic, worn_metallic, bare);
	skin.roughness = mix(skin.roughness, worn_roughness + (coat.a - 0.5) * 0.3, max(bare, hair * 0.5));
	skin.slope = skin.slope * (1.0 - 0.6 * bare) + lean(cuts.rg, part) * scratched * busy * 0.7;

	// Skin leaves grease: glossy on dull parts, dull on glossy ones.
	skin.roughness = mix(skin.roughness, 0.42, broad.b * smudged * (0.5 + 0.5 * busy));

	// Old oil deep in the gaps, and dust on top of it and a little everywhere.
	float oil = smoothstep(0.68, 0.25, open + (fine.g - 0.5) * 0.12);
	float dust = smoothstep(0.3, 0.5, open) * smoothstep(0.85, 0.55, open) * (0.5 + 0.5 * broad.r) * 0.22;
	dust = clamp(dust + fine.a * 0.75 * (1.0 - 0.5 * rubbed), 0.0, 1.0) * dusty;
	skin.color = mix(mix(skin.color, OIL, oil * 0.8), DUST, dust);
	skin.metallic *= (1.0 - 0.6 * oil) * (1.0 - dust);
	skin.roughness = mix(mix(skin.roughness, 0.5, oil * 0.6), 0.95, dust);
	skin.roughness = clamp(skin.roughness, 0.08, 1.0);
	skin.ao = open * open;
	return skin;
}

// The slope of a surface, taken off its normal. Both are seen from the camera.
vec3 tilt(vec3 normal, vec3 slope) {
	return normalize(normal - slope + normal * dot(normal, slope));
}

vec3 sides(vec3 normal) {
	vec3 part = pow(abs(normal), vec3(6.0));
	return part / (part.x + part.y + part.z);
}
