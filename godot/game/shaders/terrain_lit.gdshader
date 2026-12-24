shader_type spatial;
render_mode specular_schlick_ggx, cull_back;
// Terrain, engine-lit tier (I1-1, docs/plans/i1-forward-plus.md 2.2). The sun, the sky ambient, SSAO and the shadow map light this ground: the shader
// only writes linear ALBEDO, the detail NORMAL, ROUGHNESS and AO. No scene_out(), no aerial() (the environment's depth fog does the haze),
// no baked light ramps (rock_light, ph_ramp, landRamp, SH_K). Same vertex stage as the self-lit tiers (terrain_vertex via terrain_common):
// geometry, heights and feet agree. The materials (weights, rock/scree/soil/sand/snow palettes, banks) are the existing ones.
// Compile-time tier: rock tier 3 (high). The Compatibility renderer can also run it (CPORE_LIT=1) so agents can check layout; never the look.
#define LIT_TIER
#define ROCK_TIER 3
#define MAP_TRIPLANAR
#include "res://game/shaders/terrain_common.gdshaderinc"

#include "res://game/shaders/ground_pbr.gdshaderinc"
#include "res://game/shaders/ground_detail.gdshaderinc"

// ---- Ground PBR look (I1-2): the turf (material 0) is the forest round 2 ground instead of the toon meadow palette ----
uniform bool ground_pbr = false;                       // off: the I1-1 albedos (bench key `off=ground_pbr`, seed islands without a look map)
uniform sampler2D look_tex : filter_linear, repeat_disable;   // R forest, G meadow, B bank, A clearing (look_map.gd), covers the island
uniform float look_warp = 5.0;                         // metres of noise warp on the lookup
uniform vec4 lf0 = vec4(0.0);                          // recipe layer weights (data/biome_looks.json): forest layers 0-3, 4-7
uniform vec4 lf1 = vec4(0.0);
uniform vec4 lm0 = vec4(0.0);                          // meadow
uniform vec4 lm1 = vec4(0.0);
uniform vec4 lb0 = vec4(0.0);                          // bank
uniform vec4 lb1 = vec4(0.0);
uniform vec4 look_rf = vec4(0.6, 0.7, 0.5, 0.5);       // forest rules: litter under canopy, moss with moisture, mud when wet, rock on slopes
uniform vec4 look_rm = vec4(0.45, 0.4, 0.35, 0.0);     // meadow rules: dry soil on convex ground, pebbles in flow, rock on slopes
uniform sampler2D veg_tex : filter_linear, repeat_disable;   // Star massif: R canopy, G undergrowth, B grass density, A litter / moss wetness
uniform float use_veg = 0.0;

// The 8 layer weights of the turf at this pixel, and the share of the turf that takes the PBR ground (0 where the look map has neither forest nor meadow).
// ---- Far canopy (I1-2 step 6): beyond ~600 m the forest weight of the look map shows crowns, not ground. From fr_farland.gdshader:15-54, albedo and normal only:
// crown-sized blobs at two scales (14 m and 5 m), stand height classes (~80 m), hue jitter with the odd red or brown crown, clearings in meadow green.
// No vertex change (the lab displaced vertices; the game never does: heights and feet stay exact). Simple on purpose: natural colours and clumped crown
// masses, which is what the natural-painted trees (A189, style C) read as from far; the painted crown shapes themselves are tree brief painted-1.
float fc_crowns(vec2 p) {
	float stand = gp_vnoise(p * 0.012 + 3.0);
	float big = gp_vnoise(p * 0.07) * 0.6 + gp_vnoise(p * 0.19) * 0.4;
	return mix(0.35, 1.0, stand) * big;
}

// xyz = canopy albedo, w = clearing amount; tilt = crown relief for the normal (xz).
vec4 far_canopy(vec2 p, float dist, out vec2 tilt) {
	float cr = fc_crowns(p);
	float r = gp_hash22(floor(p * 0.09)).x;
	vec3 hue = vec3(0.85 + r * 0.3, 1.0, 0.8 + r * 0.2);
	if (r < 0.06) {
		hue = vec3(2.2, 0.9, 0.5);
	} else if (r < 0.2) {
		hue = vec3(1.35, 1.2, 0.6);
	}
	float clearing = smoothstep(0.64, 0.72, gp_vnoise(p * 0.018 + 7.0));
	float k = 1.0 - smoothstep(1500.0, 3500.0, dist) * 0.8;   // the crown shading calms down with distance so it never moires
	float shade = mix(1.0, 0.2 + 1.6 * cr, k);
	vec3 forest = mix(vec3(0.09, 0.17, 0.05), vec3(0.16, 0.26, 0.07), gp_vnoise(p * 0.004)) * hue * shade;
	vec3 meadow_c = vec3(0.24, 0.34, 0.11) * (0.8 + 0.4 * gp_vnoise(p * 0.05));
	float e = 1.5;
	vec2 g = vec2(fc_crowns(p + vec2(e, 0.0)) - cr, fc_crowns(p + vec2(0.0, e)) - cr);
	tilt = -g * 3.0 * 0.8 * k;
	return vec4(mix(forest, meadow_c, clearing), clearing);
}

vec4 look_at(vec2 xz) {
	vec2 warp = (vec2(gp_vnoise(xz * 0.21), gp_vnoise(xz * 0.21 + 31.7)) - 0.5) * 2.0 * look_warp;
	return texture(look_tex, (xz + warp + MAP_HALF) / (2.0 * MAP_HALF));
}

// Level of the standing water in the 3 x 3 cells around xz (-1e5 when there is none): the lake quads' own levels (water.gd lake_level_tex), as the grass reads
// them. It read level_tex before: that is a routing level, 15 cm and more over the floor of every dry hollow, so the nest hollow was drawn as shining mud.
uniform sampler2D pond_tex : filter_nearest, repeat_disable;
uniform bool has_ponds = false;
float water_level_near(vec2 xz) {
	float best = -1.0e5;
	if (!has_ponds) {
		return best;
	}
	ivec2 c = ivec2(floor((xz + MAP_HALF) / MAP_CELL));
	for (int dj = -1; dj <= 1; dj++) {
		for (int di = -1; di <= 1; di++) {
			best = max(best, texelFetch(pond_tex, clamp(c + ivec2(di, dj), ivec2(0), ivec2(MAP_N - 1)), 0).r);
		}
	}
	return best;
}

float ground_look_weights(vec2 xz, vec3 gn, float wet, vec4 em, vec4 lk, float wetband, out float lw[8]) {
	vec4 vg = mix(vec4(0.0, 0.0, 1.0, 0.0), texture(veg_tex, (xz + MAP_HALF) / (MAP_CELL * float(MAP_N))), use_veg);
	float forest = lk.r * (1.0 - lk.a * 0.85);
	float meadow = max(lk.g, lk.r - forest);   // a cleared forest is a meadow
	float tot = max(forest + meadow, 0.0001);
	float fw = forest / tot;
	float mw = 1.0 - fw;
	float canopy = max(vg.r, lk.r);
	float moist = max(wet, vg.a);
	float patch = gp_vnoise(xz * 0.11 + 5.0);
	float patch2 = gp_vnoise(xz * 0.37 + 11.0);
	float steep_rock = smoothstep(0.93, 0.8, gn.y);
	float convex = smoothstep(0.55, 0.8, em.a);
	float flow = smoothstep(0.12, 0.5, em.r);
	float dry = mix(0.0, 1.0 - vg.b, use_veg);
	float lf[8] = float[8](lf0.x, lf0.y, lf0.z, lf0.w, lf1.x, lf1.y, lf1.z, lf1.w);
	float lmm[8] = float[8](lm0.x, lm0.y, lm0.z, lm0.w, lm1.x, lm1.y, lm1.z, lm1.w);
	float lbk[8] = float[8](lb0.x, lb0.y, lb0.z, lb0.w, lb1.x, lb1.y, lb1.z, lb1.w);
	for (int i = 0; i < 8; i++) {
		lw[i] = fw * lf[i] + mw * lmm[i];
	}
	// forest rules: litter thickest under canopy in patches, moss on moisture, mud on wet ground, rock on slopes
	lw[6] *= (0.35 + 0.65 * smoothstep(0.25, 0.75, patch)) * mix(1.0, 0.4 + 0.6 * canopy, look_rf.x);
	lw[1] *= 0.75 + 0.5 * patch2;
	lw[3] += fw * look_rf.y * (smoothstep(0.2, 0.7, moist) * 0.5 + smoothstep(0.62, 0.8, patch2) * 0.25);
	lw[4] += fw * look_rf.z * smoothstep(0.3, 0.7, wet) * 0.5;
	lw[2] += fw * look_rf.w * steep_rock;
	// meadow rules: grass in patches, dry soil on convex ground and where the grass map is thin, pebbles in flow lines, rock on slopes
	lw[0] *= 0.8 + 0.4 * smoothstep(0.2, 0.8, patch);
	lw[7] += mw * (look_rm.x * convex * (0.4 + 0.6 * patch2) + 0.35 * dry);
	lw[5] += mw * look_rm.y * flow * 0.6;
	lw[2] += mw * look_rm.z * steep_rock;
	// bank: mud and pebbles take over, with the same height blend as everything else
	float bank = max(lk.b * smoothstep(0.0, 0.5, lk.b), wetband);
	for (int i = 0; i < 8; i++) {
		lw[i] = mix(lw[i], lbk[i], bank * 0.85);
	}
	return clamp(max(lk.r, lk.g) * 1.0 + step(0.01, bank), 0.0, 1.0);
}

const float LIT_ROUGH_MEADOW = 0.85;
const float LIT_ROUGH_ROCK = 0.75;
const float LIT_ROUGH_SAND = 0.9;
const float LIT_ROUGH_SNOW = 0.6;
const float LIT_WET_ROUGH = 0.35;   // wetness lowers the roughness by up to this much
const float LIT_GREY = 0.195;       // the grey box's 0.48 through the Compatibility sRGB conversion (linear), written as emission so it stays flat

// Meadow albedo without the toon light (landRamp, LIT/SHADE, wave): the palette, the tone patches and the fine noise stay.
const float SCAN_GAIN = 1.4;   // STARTING VALUE: mud and soil as bright as the self-lit banks (0.12 on the screen at 19:00 by the stream; it was 0.09)
vec3 meadow_albedo(vec2 xz, float dist) {
	vec3 c = mix(G0, G1, smoothstep(0.22, 0.8, tone(xz))) * GRASS * 0.85;   // landRamp() at the mid light the blades use
	return c * (0.78 + 0.3 * landNoise(xz * 0.19) + 0.14 * landNoise(xz * 0.63)) * turf_tone(dist);
}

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
	vec2 dxz = dFdx(xz);
	vec2 dyz = dFdy(xz);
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
	vec4 look_v = ground_pbr ? look_at(xz) : vec4(0.0);
	float wetband = 0.0;       // wet bank band (fr_wet) around standing water, 1 under it
	float bed_depth = 0.0;     // metres of water over this ground
	if (ground_pbr && dist0 < 150.0) {
		float lvl = water_level_near(xz);
		if (lvl > -1.0e4) {
			float tan_slope = sqrt(max(1.0 - gn.y * gn.y, 0.0)) / max(gn.y, 0.2);
			wetband = fr_wet(wp.y - lvl, tan_slope, gp_vnoise(xz * 0.9), 0.15, 0.6);
			bed_depth = max(lvl - wp.y, 0.0);
		}
	}
	vec3 meadow = vec3(0.0);
	vec2 pbr_tilt = vec2(0.0);
	float pbr_rough = LIT_ROUGH_MEADOW;
	float pbr_share = 0.0;
	if (w[0] + sb.g > 0.001) {
		meadow = meadow_albedo(xz, dist);
		if (ground_pbr) {
			float lw[8];
			pbr_share = ground_look_weights(xz, gn, wet, em, look_v, wetband, lw);
			if (pbr_share > 0.001) {
				vec3 g_alb;
				float g_h;
				gp_shade(xz, dxz, dyz, dist0, gn.y, lw, g_alb, pbr_tilt, pbr_rough, g_h);
				// Where grass grows the scan gives the relief and the grain, the meadow's palette the colour: the ground under the blades is their green, not khaki.
				float layers = lw[0] + lw[1] + lw[2] + lw[3] + lw[4] + lw[5] + lw[6] + lw[7];
				float green = 0.85 * lw[0] / max(layers, 0.001);
				vec3 turf = meadow * clamp(dot(g_alb, vec3(0.2126, 0.7152, 0.0722)) / GP_GRASS_LUM, 0.45, 1.9);
				g_alb = mix(g_alb * SCAN_GAIN, turf, green);
				meadow = mix(meadow, g_alb, pbr_share);
				pbr_tilt *= pbr_share;
				pbr_rough = mix(LIT_ROUGH_MEADOW, pbr_rough, pbr_share);
			}
		}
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
	float meadow_share = clamp(w_meadow + (1.0 - w_meadow) * max(sb.g, toe * 0.7), 0.0, 1.0);
	tilt += meadow_share * vec3(pbr_tilt.x, 0.0, pbr_tilt.y);
	float bank = smoothstep(0.22, 0.5, wet) * (1.0 - w[5]) * (1.0 - steep) * (1.0 - 0.85 * pbr_share);   // the PBR mud and pebbles dominate the banks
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
	land = mix(vec3(dot(land, vec3(0.2126, 0.7152, 0.0722))), land, mix(1.0, mix(0.7, 1.0, meadow_share), smoothstep(1.0, 14.0, dist0)));   // the turf keeps the blades' green

	float rock_share = clamp(w_rock + w[2] + w[3], 0.0, 1.0);
	float rough = mix(mix(LIT_ROUGH_MEADOW, pbr_rough, meadow_share), LIT_ROUGH_ROCK, rock_share);
	rough = mix(rough, LIT_ROUGH_SAND, w[4]);
	rough = mix(rough, LIT_ROUGH_SNOW, w[5]);
	rough -= LIT_WET_ROUGH * smoothstep(0.0, 0.4, wet);
	if (ground_pbr && dist0 > 500.0) {
		float fk = smoothstep(600.0, 900.0, dist0) * look_v.r * (1.0 - steep) * smoothstep(0.7, 0.9, gn.y);
		if (fk > 0.001) {
			vec2 c_tilt;
			vec4 cc = far_canopy(xz, dist0, c_tilt);
			land = mix(land, cc.rgb, fk * (1.0 - 0.7 * look_v.a));
			tilt += fk * vec3(c_tilt.x, 0.0, c_tilt.y);
			rough = mix(rough, 0.95, fk);
		}
	}
	if (ground_pbr) {
		land = fr_wet_albedo(land, wetband);
		rough = fr_wet_roughness(rough, wetband);
	}
	vec3 n = normalize(gn + tilt);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = lit_albedo(land);
	EMISSION = lit_fill(land);
	SPECULAR = 0.1 * clamp(max(wetband, smoothstep(0.2, 0.6, wet)), 0.0, 1.0);   // only wet ground mirrors the sky: on dry turf its very bright cube map washed every hill out
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	AO = 1.0 - 0.6 * cavity;
	AO_LIGHT_AFFECT = 0.4;
	if (ground_pbr && bed_depth > 0.02) {
		// Caustics on the bed under shallow water: sun light only (night and a low sun fade them out)
		EMISSION += land * fr_bed_caustics(xz, bed_depth, TIME, clamp(sun_dir.y * 2.0, 0.0, 1.0)) * 0.6;
	}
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
