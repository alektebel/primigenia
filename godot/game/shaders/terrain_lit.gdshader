shader_type spatial;
render_mode specular_schlick_ggx, cull_back, ambient_light_disabled;   // ambient_light_disabled: painted look only (WorldLight.painted_variant drops it)
// Terrain, engine-lit tier (I1-1, docs/plans/i1-forward-plus.md 2.2). The sun, the sky ambient, SSAO and the shadow map light this ground: the shader
// only writes linear ALBEDO, the detail NORMAL, ROUGHNESS and AO. No scene_out(), no aerial() (the environment's depth fog does the haze),
// no baked light ramps (rock_light, ph_ramp, landRamp, SH_K). Same vertex stage as the self-lit tiers (terrain_vertex via terrain_common):
// geometry, heights and feet agree. The materials (weights, rock/scree/soil/sand/snow palettes, banks) are the existing ones.
// Compile-time tier: rock tier 3 (high). The Compatibility renderer can also run it (CPORE_LIT=1) so agents can check layout; never the look.
#define LIT_TIER
#define PAINTED   // the painted look (painted-2): paint_meadow() albedo and paint_light() in light(); RenderTier.painted() false (CPORE_PAINT=0) drops it
#define ROCK_TIER 3
#define MAP_TRIPLANAR
#include "res://game/shaders/terrain_common.gdshaderinc"
#ifdef PAINTED
#include "res://game/shaders/paint_ground.gdshaderinc"
#endif

const float LIT_ROUGH_MEADOW = 0.85;
const float LIT_ROUGH_ROCK = 0.75;
const float LIT_ROUGH_SAND = 0.9;
const float LIT_ROUGH_SNOW = 0.6;
const float LIT_WET_ROUGH = 0.35;   // wetness lowers the roughness by up to this much
const float LIT_GREY = 0.195;       // the grey box's 0.48 through the Compatibility sRGB conversion (linear), written as emission so it stays flat

// Meadow albedo without the toon light (landRamp, LIT/SHADE, wave): the palette, the tone patches and the fine noise stay.
vec3 meadow_albedo(vec2 xz) {
	vec3 c = mix(G0, G1, smoothstep(0.22, 0.8, tone(xz))) * GRASS;
	return c * (0.78 + 0.3 * landNoise(xz * 0.19) + 0.14 * landNoise(xz * 0.63)) * vec3(0.6, 0.68, 0.54);
}

#ifdef PAINTED
uniform float flower_reach = 45.0;   // grass.gd FLOWER_R (25 on the light tier)
// Softness of the paint_light bands for this fragment (ground 0.10, rock 0.03), written in fragment() and read in light().
varying float v_soft;
#endif

// rock_shade() without its light terms (lit mask, ROCK_SHADE/LIT, ph_ramp, top light, ridge light, rim): the colour variation (bedding,
// gullies, wet streaks) stays, the engine supplies the light.
vec3 rock_albedo(vec3 base, RockTex r, float steep, float cavity, vec3 wpos, float thick, vec4 rl, float wet) {
	vec3 c = base * r.ao;
	float ph = rock_bed_phase(wpos, r, thick);
	float pfw = fwidth(ph);
	float vis = steep * rock_bed_faces(wpos) * (1.0 - smoothstep(0.12, 0.25, pfw)) * 0.5;
	float band = floor(ph);
	float lvl = floor(rockHash(vec2(band, 3.0)) * 2.999);
	vec3 tint = lvl < 0.5 ? R0 : (lvl < 1.5 ? R2 : R1);
	vec3 rel = tint / ((R0 + R1 + R2) / 3.0);
	c *= mix(vec3(1.0), (1.0 + ROCK_BED_VALUE * (lvl - 1.0)) * mix(vec3(1.0), rel, 0.3), vis);
	float b = fract(ph);
	c *= 1.0 - 0.28 * vis * (1.0 - smoothstep(0.0, ROCK_BED_LEDGE, b));
	float conc_f = max(0.0, 2.0 * rl.r - 1.0);
	float conc_b = max(0.0, 2.0 * rl.g - 1.0);
	float gully = max(cavity, smoothstep(0.15, 0.55, max(conc_f, conc_b)));
	c *= mix(1.0, ROCK_GULLY_DARK, gully);
	c = mix(c, c * WET_TINT, r.streak);
	c *= mix(1.0, ROCK_WET_DARK, r.streak);
	c *= 1.0 - ROCK_FLOOR_DARK * smoothstep(0.4, 0.7, conc_b) * smoothstep(0.3, 0.6, wet);
	return min(c, vec3(ROCK_MAX));
}

void fragment() {
	vec2 xz = wp.xz;
	float dist0 = distance(wp, CAMERA_POSITION_WORLD);
	vec3 gn = terrain_normal(xz, dist0);
	if (rock_debug > 0) {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = min(terrain_debug_color(xz, gn, CAMERA_POSITION_WORLD) * 0.97, vec3(0.97));   // raw
		NORMAL = normalize((VIEW_MATRIX * vec4(gn, 0.0)).xyz);
	} else {
	vec4 rl = texture(relief_tex, (xz + MAP_HALF) / (MAP_CELL * float(MAP_N)));
	vec4 sb = surface_bilinear(xz);   // G grass, B cavity, A wetness
	float cavity = sb.b;
	float wet = sb.a;
	float dist = dist0;
	vec4 em = erosion_maps(xz, dist);
	float exposed = smoothstep(0.56, 0.78, em.a) * (1.0 - smoothstep(0.8, 0.95, gn.y));
	sb.g *= 1.0 - exposed * 0.7;
	rl.r = clamp(rl.r - (em.a - 0.5) * 0.8, 0.0, 1.0);
	float wet_rock = max(wet, em.r * 0.85 * smoothstep(0.35, 0.75, 1.0 - gn.y) * (1.0 - exposed));
	MapCtx mc = map_ctx(wp, gn);
	float steep = 1.0 - smoothstep(0.48, 0.76, gn.y);
	float w[6];
	RockTex rt;
	ScreeTex st;
	float fan = max(smoothstep(0.25, 0.75, rl.b), smoothstep(0.35, 0.85, em.g) * smoothstep(0.7, 0.9, gn.y));
	bool have_rock = terrain_weights(gn, steep, wet_rock, sb.g, dist, mc, xz, true, em, fan, w, rt, st);
	vec3 meadow = vec3(0.0);
	if (w[0] + sb.g > 0.001) {
#ifdef PAINTED
		meadow = paint_meadow_flowers(paint_meadow(xz, TIME), xz, smoothstep(flower_reach * 0.9, flower_reach * 1.2, dist0));   // flower drifts: cards to flower_reach, speckle beyond
#else
		meadow = meadow_albedo(xz);
#endif
	}
	float turf_slope = smoothstep(0.74, 0.94, gn.y);
	float w_meadow = w[0] * turf_slope;
	float soil_vary = 0.55 + 0.9 * smoothstep(0.25, 0.75, landNoise(xz * 0.23 + 7.3));
	float w_soil = w[0] * (1.0 - turf_slope) * min(PH_SOIL_SHARE * soil_vary, 1.0) * (1.0 - steep);
	float w_rock = w[1] + w[0] * (1.0 - turf_slope) - w_soil;
	vec3 rock_c = vec3(0.0);
	vec3 scree_c = vec3(0.0);
	vec3 volc_c = vec3(0.0);
	vec3 soil_c = vec3(0.0);
	vec3 tilt = vec3(0.0);   // detail tilt of the blended materials, added to the macro normal as the self-lit path does per material
	if (have_rock) {
		rock_c = rock_albedo(rt.col, rt, steep, cavity, wp, 1.0, rl, wet_rock) * GRASS;
		tilt += (w_rock + w[3] + w[5]) * rt.tilt;
		if (w[2] > 0.001) {
			scree_c = min(mix(rock_c, st.col * st.open * GRASS * mix(1.0, SCREE_FAN_LIGHT, fan), SCREE_ROCK_MIX), vec3(ROCK_MAX));
			tilt += w[2] * st.tilt;
		}
		if (w[3] > 0.001) {
			volc_c = rock_albedo(rt.col_v, rt, steep, cavity, wp, 2.0, rl, wet_rock) * GRASS;
		}
		if (w_soil > 0.001) {
			PhMat sm = ph_material(PH_SOIL, PH_MEAN_SOIL, mc, PH_TILE_SOIL, dist, vec2(0.29, 0.83), false);
			soil_c = ph_tint(PH_SOIL_PAL, sm.ratio) * ph_ao(sm.h) * GRASS * mix(1.0, WET_TINT.g * 0.8, smoothstep(0.1, 0.5, wet));
			tilt += w_soil * sm.tilt;
		}
	}
	vec3 sand_c = vec3(0.0);
	if (w[4] > 0.001) {
		PhMat sd = ph_material(PH_SEDIMENT, PH_MEAN_SEDIMENT, mc, PH_TILE_SEDIMENT, dist, vec2(0.91, 0.13), false);
		sand_c = ph_tint(SAND, sd.ratio) * ph_ao(sd.h) * GRASS;
		tilt += w[4] * sd.tilt;
	}
	vec3 snow_c = SNOW * GRASS;
	vec3 land = w_meadow * meadow + w_rock * rock_c + w_soil * soil_c + w[2] * scree_c + w[3] * volc_c + w[4] * sand_c + w[5] * snow_c;
	float toe = fan * smoothstep(SCREE_TOE_SLOPE - 0.05, SCREE_TOE_SLOPE + 0.04, gn.y) * smoothstep(0.55, 0.7, landNoise(xz * 0.21)) * smoothstep(0.0, 0.25, w[0]) * w[2];
	land = mix(land, meadow, max(sb.g, toe * 0.7));
	float bank = smoothstep(0.22, 0.5, wet) * (1.0 - w[5]) * (1.0 - steep);
	if (bank > 0.01) {
		PhMat bg = ph_material(PH_SCREE, PH_MEAN_SCREE, mc, PH_TILE_SCREE * 1.3, dist, vec2(0.47, 0.77), false);
		PhMat bs = ph_material(PH_SEDIMENT, PH_MEAN_SEDIMENT, mc, PH_TILE_SEDIMENT, dist, vec2(0.23, 0.59), false);
		float silt = smoothstep(0.35, 0.65, landNoise(xz * 0.35));
		vec3 bank_c = mix(ph_tint(PH_BANK_GRAVEL, bg.ratio) * ph_ao(bg.h), ph_tint(PH_BANK_SILT, bs.ratio) * ph_ao(bs.h), silt) * GRASS * 0.8;
		land = mix(land, bank_c, bank * 0.9);
		tilt = mix(tilt, mix(bg.tilt, bs.tilt, silt), bank * 0.9);
	}
	land *= mix(vec3(1.0), WET_TINT, smoothstep(0.0, 0.4, wet) * 0.6);
	land = mix(land, CHANNEL, smoothstep(0.4, 0.6, wet) * 0.1);
#ifndef PAINTED
	land = mix(vec3(dot(land, vec3(0.2126, 0.7152, 0.0722))), land, mix(1.0, 0.7, smoothstep(1.0, 14.0, dist0)));
#else
	land *= 1.0 - 0.45 * cavity;   // contact darkening is painted in (no SSAO needed for it)
#endif

	float rock_share = clamp(w_rock + w[2] + w[3], 0.0, 1.0);
#ifdef PAINTED
	v_soft = mix(0.10, 0.03, rock_share);
#endif
	float rough = mix(LIT_ROUGH_MEADOW, LIT_ROUGH_ROCK, rock_share);
	rough = mix(rough, LIT_ROUGH_SAND, w[4]);
	rough = mix(rough, LIT_ROUGH_SNOW, w[5]);
	rough -= LIT_WET_ROUGH * smoothstep(0.0, 0.4, wet);
	vec3 n = normalize(gn + tilt);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = godot_albedo(land);   // identity outside Compatibility
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	AO = 1.0 - 0.6 * cavity;
	AO_LIGHT_AFFECT = 0.4;
	if (lod_debug > 0.5) {
		ALBEDO = godot_albedo(mix(land, lod_color, 0.7));
	}
	if (greybox) {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		AO = 1.0;
		EMISSION = vec3(LIT_GREY);   // flat: the grey box is a map, not a lit scene
	}
	}
}

#ifdef PAINTED
// The painted light (painted.gdshaderinc): bands and tints instead of the engine's Lambert. Ground row: wrap 0, softness 0.10 (rock 0.03 by rock share).
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float s = v_soft * mix(2.0, 1.0, sun_vis);   // bands soften at night
		DIFFUSE_LIGHT += paint_light(NORMAL, LIGHT, VIEW, ATTENUATION, 0.0, s, 0.0) * LIGHT_COLOR / PI + ambient_color;
	} else {
		DIFFUSE_LIGHT += paint_other(NORMAL, LIGHT, ATTENUATION) * LIGHT_COLOR / PI;
	}
}
#endif
