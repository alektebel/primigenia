// The painted meadow (docs/plans/painted-world.md 4.1): ONE function for the terrain and for the grass root, so the grass and the ground are one
// surface. Albedos are display hex divided by PAINT_SUN, so under the midday sun they land on screen as written.
#include "res://game/shaders/land.gdshaderinc"
#include "res://game/shaders/painted.gdshaderinc"

const vec3 PM_BASE_LO = vec3(0.1531, 0.4951, 0.1489);   // #73BE62
const vec3 PM_BASE_HI = vec3(0.2452, 0.5742, 0.1522);   // #8FCB63
const vec3 PM_LIGHT = vec3(0.3405, 0.7024, 0.1365);     // #A6DE5E, light patches
const vec3 PM_DARK = vec3(0.0811, 0.3019, 0.1458);      // #559861, dark patches
const vec3 PM_TIP_SUN = vec3(0.4817, 0.7460, 0.3099);   // #C2E48A, blade tips in sun patches
const vec3 PM_TIP = vec3(0.2269, 0.4893, 0.2501);       // #8ABD7D, blade tips elsewhere
const vec3 PM_FLOWER_WHITE = vec3(0.8077, 0.8458, 0.9461);   // #F4F1E4, speckle of the flower drifts beyond the flowers' reach
const vec3 PM_FLOWER_YELLOW = vec3(0.8929, 0.6197, 0.0606);  // #FFD23F
const vec2 PM_WIND = vec2(0.8, 0.6);                    // direction of meadowWave
const float PM_DRIFT = 0.3;                             // m/s, the patches travel with the wind
const float PM_PATCH_SCALE = 0.012;                     // 1 / m

// Wind-drifted, warped noise (0..1) of the large patches. Two octaves; the warp keeps the edges from looking like grid noise.
float pm_patch_noise(vec2 xz, float t) {
	vec2 q = xz - PM_WIND * (PM_DRIFT * t);
	vec2 w = vec2(landNoise(q * 0.02 + vec2(5.2, 1.3)), landNoise(q * 0.02 + vec2(1.7, 9.2))) - 0.5;
	q += w * 70.0;
	return landNoise(q * PM_PATCH_SCALE) * 0.55 + landNoise(q * PM_PATCH_SCALE * 2.6 + vec2(13.0, 7.0)) * 0.45;
}

// 0 outside, 1 inside a flower drift (about 12 % of the meadow): the same mask places the flowers (grass.gd) and paints the speckle beyond them.
float pm_flower_mask(vec2 xz) {
	float n = landNoise(xz * 0.021 + vec2(31.0, 17.0)) * 0.65 + landNoise(xz * 0.047 + vec2(3.0, 41.0)) * 0.35;
	return smoothstep(0.685, 0.715, n);   // the 88th percentile of the noise is 0.69: about 12 % of the meadow
}

// Light patch mask (x) and dark patch mask (y) at xz.
vec2 pm_patches(vec2 xz, float t) {
	float n = pm_patch_noise(xz, t);
	// Edges of 1-2 m: a noise step of 0.025 is about 1 m where the field's slope is typical (about 0.025 per m). Light patches cover about 15 % of the meadow, dark ones 12 %.
	return vec2(smoothstep(0.645, 0.67, n), 1.0 - smoothstep(0.30, 0.325, n));
}

// Meadow albedo (linear). `light_k` is the light patch mask, returned through the optional out parameter so the blade tip can take the sun tone.
vec3 paint_meadow_k(vec2 xz, float t, out float sun_patch) {
	vec3 c = mix(PM_BASE_LO, PM_BASE_HI, smoothstep(0.22, 0.8, tone(xz)));
	vec2 p = pm_patches(xz, t);
	c = mix(c, PM_LIGHT, p.x);
	c = mix(c, PM_DARK, p.y * (1.0 - p.x));
	sun_patch = p.x;
	return c;
}

vec3 paint_meadow(vec2 xz, float t) {
	float k;
	return paint_meadow_k(xz, t, k);
}

// Flower speckle for the ground where the flower cards are not drawn (beyond the flowers' reach): tiny dabs of the drift colours.
vec3 paint_meadow_flowers(vec3 c, vec2 xz, float reach_fade) {
	float d = pm_flower_mask(xz) * reach_fade;
	if (d <= 0.0) {
		return c;
	}
	vec2 g = xz * 1.7;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = landHash(cell);
	float dab = step(0.82, h) * (1.0 - smoothstep(0.1, 0.22, length(f)));
	return mix(c, mix(PM_FLOWER_WHITE, PM_FLOWER_YELLOW, step(0.5, landHash(cell + 3.7))), dab * d);
}
