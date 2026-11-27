// The painted light (docs/plans/painted-world.md section 2). Written to the plan's spec in painted-2 so the grass and the ground can use it
// before painted-1 lands; painted-1 owns this file, keep the function names and the constants when the two are reconciled.
// Use inside light() of a world shader that has `render_mode ambient_light_disabled`:
//   if (LIGHT_IS_DIRECTIONAL) { DIFFUSE_LIGHT += paint_light(NORMAL, LIGHT, VIEW, ATTENUATION, wrap, soft, rim) * LIGHT_COLOR / PI + paint_fill(); }
//   else { DIFFUSE_LIGHT += paint_other(NORMAL, LIGHT, ATTENUATION) * LIGHT_COLOR / PI; }
// The sun's LIGHT_COLOR / PI is its colour times its energy (white and 1.0 at midday in the painted look, day_night.gd), so at midday a lit
// surface shows ALBEDO * PAINT_SUN and a shaded one ALBEDO * PAINT_SHADOW. Albedos are authored as display hex / PAINT_SUN, so they land as written.

// Starting values (plan section 2); the globals paint_sun / paint_shadow of the plan become these constants until day_night drives them.
const vec3 PAINT_SUN = vec3(1.12, 1.04, 0.82);
// Chosen so shaded meadow grass lands on #427C53 when the sunlit one is #73BE62 (plan section 2): sRGB-to-linear ratio per channel times PAINT_SUN.
const vec3 PAINT_SHADOW = vec3(0.356, 0.407, 0.581);
const vec3 PAINT_RIM = vec3(1.0, 0.851, 0.541);   // #FFD98A
// The plan's thresholds assume flat ground in full sun reaches x = 1. The game's noon sun is 38 degrees high (day_night.gd SUN_MAX_DEG), so N.L of
// flat ground is sin(38 deg) = 0.616 at best: x is rescaled by 1 / 0.616 so that sunlit flat ground sits in the top band at noon, and the slopes,
// the morning and the evening fall into the lower bands as the plan intends.
const float PAINT_KEY = 1.623;
const float PAINT_T1 = 0.42;
const float PAINT_T2 = 0.74;

// x: wrapped N.L with the firmer shadow edge; returns the colour multiplier of the two bands (before LIGHT_COLOR / PI), plus the rim term.
// wrap and softness per material: rock 0.0 / 0.03, trunks 0.2 / 0.04, foliage 0.5 / 0.05, ground 0.0 / 0.10, grass the ground's / 0.10, creatures 0.25 / 0.18.
vec3 paint_light_bias(vec3 N, vec3 L, vec3 V, float attenuation, float wrap, float softness, float rim, float bias) {
	float nl = dot(N, L) * PAINT_KEY;
	float x = mix(nl, nl * 0.5 + 0.5, wrap) + bias;   // bias: the grass's gust front brightens by half a band (painted-2)
	x *= smoothstep(0.35, 0.65, attenuation);
	float b = 0.55 * smoothstep(PAINT_T1 - softness, PAINT_T1 + softness, x) + 0.45 * smoothstep(PAINT_T2 - softness, PAINT_T2 + softness, x);
	vec3 c = mix(PAINT_SHADOW, PAINT_SUN, b);
	if (rim > 0.0) {
		// Translucency toward the sun (foliage, grass, petals): only where the surface is turned from the viewer and the sun is behind it.
		c += PAINT_RIM * rim * pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 4.0) * max(dot(-L, V), 0.0) * smoothstep(0.35, 0.65, attenuation);
	}
	return c;
}

vec3 paint_light(vec3 N, vec3 L, vec3 V, float attenuation, float wrap, float softness, float rim) {
	return paint_light_bias(N, L, V, attenuation, wrap, softness, rim, 0.0);
}

// Other lights (fire, lava, glow organs): plain Lambert, unbanded.
vec3 paint_other(vec3 N, vec3 L, float attenuation) {
	return vec3(max(dot(N, L), 0.0) * attenuation);
}
