// Body of the self-lit terrain shaders (included by terrain_low/medium/high.gdshader, which set shader_type, render_mode and ROCK_TIER).
#include "res://game/shaders/terrain_common.gdshaderinc"

void fragment() {
	vec2 xz = wp.xz;
	float dist0 = distance(wp, CAMERA_POSITION_WORLD);
	vec3 gn = terrain_normal(xz, dist0);
	if (rock_debug > 0) {
		vec3 dbg = terrain_debug_color(xz, gn, CAMERA_POSITION_WORLD);
		ALBEDO = min(dbg * 0.97, vec3(0.97));   // raw: read it under a linear tone map (the stretch test does)
	} else {
		vec4 rl = texture(relief_tex, (xz + MAP_HALF) / (MAP_CELL * float(MAP_N)));
		float vis = mix(1.0, rl.a, rock_shadows) * cloud_shadow(wp, sun_dir);   // baked terrain shadow (step 9) and the cloud layer's shadow
		float light = max(dot(gn, sun_dir), 0.0) * vis;
		float wave = meadowWave(xz, TIME);
		float msh = min(occluder_shadow(wp), vis);
		vec4 sb = surface_bilinear(xz);   // G grass, B cavity, A wetness
		float cavity = sb.b;
		float wet = sb.a;
		float dist = dist0;
		vec4 em = erosion_maps(xz, dist);
		float exposed = smoothstep(0.56, 0.78, em.a) * (1.0 - smoothstep(0.8, 0.95, gn.y));   // convex, not flat: clean rock on ridges
		sb.g *= 1.0 - exposed * 0.7;
		rl.r = clamp(rl.r - (em.a - 0.5) * 0.8, 0.0, 1.0);   // the erosion pass's curvature sharpens the relief cue at 1.8 m
		float wet_rock = max(wet, em.r * 0.85 * smoothstep(0.35, 0.75, 1.0 - gn.y) * (1.0 - exposed));   // gully water on steep ground
		MapCtx mc = map_ctx(wp, gn);
		float steep = 1.0 - smoothstep(0.48, 0.76, gn.y);
		float w[6];
		RockTex rt;
		ScreeTex st;
		float fan = max(smoothstep(0.25, 0.75, rl.b), smoothstep(0.35, 0.85, em.g) * smoothstep(0.7, 0.9, gn.y));
		bool have_rock = terrain_weights(gn, steep, wet_rock, sb.g, dist, mc, xz, true, em, fan, w, rt, st);
		// Meadow colour only where something reads it (the meadow weight, the grass mask or a fan toe): far mountains skip it.
		vec3 meadow = vec3(0.0);
		if (w[0] + sb.g > 0.001) {
			meadow = meadowColor(tone(xz), 1.0, light, wave, xz) * vec3(0.6, 0.68, 0.54) * mix(SH_K, 1.0, msh);
			meadow *= mix(S_TINT, vec3(1.0), msh);
		}
		float turf_slope = smoothstep(0.74, 0.94, gn.y);
		float w_meadow = w[0] * turf_slope;
		// Where the turf gives out on a slope, bare volcanic soil shows before the rock does.
		float soil_vary = 0.55 + 0.9 * smoothstep(0.25, 0.75, landNoise(xz * 0.23 + 7.3));   // the soil band breaks into patches of soil and rock
		float w_soil = w[0] * (1.0 - turf_slope) * min(PH_SOIL_SHARE * soil_vary, 1.0) * (1.0 - steep);
		float w_rock = w[1] + w[0] * (1.0 - turf_slope) - w_soil;
		vec3 rock_c = vec3(0.0);
		vec3 scree_c = vec3(0.0);
		vec3 volc_c = vec3(0.0);
		vec3 soil_c = vec3(0.0);
		float snow_light = light;
		if (have_rock) {
			float fw;
			float rlight = rock_light(gn, rt.tilt, fw) * vis;
			snow_light = rlight;
			rock_c = rock_shade(rt.col, rt, rlight, fw, steep, cavity, wp, 1.0, rl, wet_rock) * GRASS;
			if (w[2] > 0.001) {
				float sfw;
				float sl = rock_light(gn, st.tilt, sfw) * vis;
				scree_c = scree_shade(rock_c, st, sl, sfw, fan);
			}
			if (w[3] > 0.001) {
				volc_c = rock_shade(rt.col_v, rt, rlight, fw, steep, cavity, wp, 2.0, rl, wet_rock) * GRASS;
			}
			if (w_soil > 0.001) {
				PhMat sm = ph_material(PH_SOIL, PH_MEAN_SOIL, mc, PH_TILE_SOIL, dist, vec2(0.29, 0.83), false);
				float sfw2;
				float sl2 = rock_light(gn, sm.tilt, sfw2) * vis;
				soil_c = ph_tint(PH_SOIL_PAL, sm.ratio) * ph_ao(sm.h) * mix(ROCK_SHADE, ROCK_LIT, rock_lit_mask(sl2, sfw2)) * ph_ramp(sl2, rock_light_step(sl2, sfw2)) * GRASS * mix(1.0, WET_TINT.g * 0.8, smoothstep(0.1, 0.5, wet)) * mix(SH_K, 1.0, msh) * mix(S_TINT, vec3(1.0), msh);
			}
		}
		// Sand: the sediment sheet under the palette's sand.
		vec3 sand_c = vec3(0.0);
		if (w[4] > 0.001) {
			PhMat sd = ph_material(PH_SEDIMENT, PH_MEAN_SEDIMENT, mc, PH_TILE_SEDIMENT, dist, vec2(0.91, 0.13), false);
			float dfw;
			float dl = rock_light(gn, sd.tilt, dfw) * vis;
			sand_c = ph_tint(SAND, sd.ratio) * ph_ao(sd.h) * ph_ramp(dl, 0.6 + 0.25 * smoothstep(0.18, 0.25, dl) + 0.23 * smoothstep(0.53, 0.61, dl)) * GRASS * mix(SH_K, 1.0, msh) * mix(S_TINT, vec3(1.0), msh);
		}
		vec3 snow_c = SNOW * landRamp(snow_light) * GRASS;

		vec3 land = w_meadow * meadow + w_rock * rock_c + w_soil * soil_c + w[2] * scree_c + w[3] * volc_c + w[4] * sand_c + w[5] * snow_c;
		// Sparse turf creeping onto the toe of a scree fan, only where meadow borders it.
		float toe = fan * smoothstep(SCREE_TOE_SLOPE - 0.05, SCREE_TOE_SLOPE + 0.04, gn.y) * smoothstep(0.55, 0.7, landNoise(xz * 0.21)) * smoothstep(0.0, 0.25, w[0]) * w[2];
		land = mix(land, meadow, max(sb.g, toe * 0.7));
		// River and lake banks: wet gravel and sediment instead of a meadow colour fading into the channel (the textures also carry the shore up close).
		float bank = smoothstep(0.22, 0.5, wet) * (1.0 - w[5]) * (1.0 - steep);
		if (bank > 0.01) {
			PhMat bg = ph_material(PH_SCREE, PH_MEAN_SCREE, mc, PH_TILE_SCREE * 1.3, dist, vec2(0.47, 0.77), false);
			PhMat bs = ph_material(PH_SEDIMENT, PH_MEAN_SEDIMENT, mc, PH_TILE_SEDIMENT, dist, vec2(0.23, 0.59), false);
			float silt = smoothstep(0.35, 0.65, landNoise(xz * 0.35));   // patches of fine sediment between the gravel bars
			vec3 bt = mix(bg.tilt, bs.tilt, silt);
			float bfw;
			float bl = rock_light(gn, bt, bfw) * vis;
			vec3 bank_c = mix(ph_tint(PH_BANK_GRAVEL, bg.ratio) * ph_ao(bg.h), ph_tint(PH_BANK_SILT, bs.ratio) * ph_ao(bs.h), silt);
			bank_c *= mix(ROCK_SHADE, ROCK_LIT, rock_lit_mask(bl, bfw)) * ph_ramp(bl, rock_light_step(bl, bfw)) * GRASS * 0.8;
			bank_c *= mix(SH_K, 1.0, msh) * mix(S_TINT, vec3(1.0), msh);   // a creature's contact shadow falls on the bank as on the meadow
			land = mix(land, bank_c, bank * 0.9);
		}
		land *= mix(vec3(1.0), WET_TINT, smoothstep(0.0, 0.4, wet) * 0.6);
		// River channels: only a faint dark-green trace through the meadow (the hero shows none), not a blue strip.
		land = mix(land, CHANNEL * landRamp(light), smoothstep(0.4, 0.6, wet) * 0.1);
		// Ground seen from near: calmer chroma with distance from the camera (forest floor read as oversaturated and busy).
		land = mix(vec3(dot(land, vec3(0.2126, 0.7152, 0.0722))), land, mix(1.0, 0.7, smoothstep(1.0, 14.0, dist0)));
		ALBEDO = scene_out(land, wp, CAMERA_POSITION_WORLD);
		if (lod_debug > 0.5) {
			ALBEDO = godot_albedo(mix(land, lod_color, 0.7));   // no haze: LOD colours stay readable
		}
	}
	if (greybox) {
		ALBEDO = vec3(0.48);
	}
}
