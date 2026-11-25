shader_type spatial;
// The planet of the start screen (docs/briefs/start-page-spec.md). One material, one uniform `epoch` (0-5) drives every state.
// Round 5 (A112): the look of round 2 (display-referred light, vivid sharp land, soft structured clouds, contrast, exp tone curve, simple limb)
// on the round 4 plumbing (analytic sphere, seam-safe explicit-LOD lookups, rotation, discrete night lights).
// Seven texture samples per pixel (geo, slope, lights, cover, detail tile, cloud, cloud again offset for its shadow), no loops, no fbm.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;

uniform sampler2D geo_t : filter_linear_mipmap_anisotropic, repeat_enable;     // R height above sea (0.5 = sea level), G wetness, B signed coast distance, A river distance
uniform sampler2D slope_t : filter_linear_mipmap_anisotropic, repeat_enable;   // RG relief slope
uniform sampler2D lights_t : filter_linear_mipmap_anisotropic, repeat_enable;  // R fires, G towns, B net, A space fill and sea points
uniform sampler2D cover_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R clearings, G built ground, B lava core, A lava glow
uniform sampler2D detail_t : filter_linear_mipmap_anisotropic, repeat_enable;  // tileable 22.5 degrees: R fine height, GB slope, A patchy albedo
uniform sampler2D cloud_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R dense cores, G thin veils and cumulus, B faint high cirrus

uniform float epoch = 1.0;
uniform vec3 sun_dir = vec3(0.7, 0.5, 0.5);   // view space, set from the epoch by planet.gd
uniform float clock = 20.0;                   // seconds; the grey test freezes it
uniform float motion = 1.0;                   // 0 under reduced motion: no drift, no flicker
uniform float rad_px = 533.0;
uniform vec2 view_px = vec2(1280.0, 720.0);
uniform vec2 center_px = vec2(1024.0, 432.0);
uniform mat3 obj_from_view = mat3(1.0);   // the planet's turn: view space to object space
uniform vec3 home_obj = vec3(0.0, 0.0, 1.0);
uniform float lava_k = 1.0;
uniform int debug = 0;                        // 1 = land mask only (the "same world" test)

float ss(float a, float b, float x) { return smoothstep(a, b, x); }
const float GAIN[6] = float[6](2.2, 1.55, 0.98, 1.30, 0.88, 0.62);   // day-side exposure per epoch (round 2: 2.2 1.12 1.12 1.1 0.88 0.35); the ladder keeps the grey gaps
float key6(float e, float k[6]) {
	float x = clamp(e, 0.0, 4.9999);
	int i = int(floor(x));
	return mix(k[i], k[i + 1], x - float(i));
}
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);   // one full-frame quad; the sphere is intersected analytically (orthographic view), so there is no mesh seam
}

void fragment() {
	vec2 pxy = vec2(SCREEN_UV.x * view_px.x - center_px.x, center_px.y - SCREEN_UV.y * view_px.y) / rad_px;
	float r2 = dot(pxy, pxy);
	vec3 n = vec3(pxy, sqrt(max(1.0 - min(r2, 1.0), 0.0)));
	vec3 w = normalize(obj_from_view * n);
	vec3 sun_obj = obj_from_view * sun_dir;
	float e = epoch;
	float prim = 1.0 - ss(0.0, 0.85, e);
	float veg = ss(0.15, 1.0, e);
	float fire = ss(1.2, 2.0, e) * (1.0 - ss(2.3, 3.0, e));
	float town = ss(2.15, 3.0, e);
	float net = ss(3.15, 4.0, e);
	float spc = ss(4.15, 5.0, e);
	float smog = ss(3.1, 4.0, e) * (1.0 - 0.65 * spc);
	float L = dot(n, sun_dir);
	float day = ss(-0.10, 0.28, L);
	float night = 1.0 - ss(-0.16, 0.10, L);

	// equirectangular lookup, gradients corrected across the seam
	float u = atan(w.x, w.z) / TAU + 0.5;
	float v = 0.5 - asin(clamp(w.y, -1.0, 1.0)) / PI;
	vec2 gx = dFdx(vec2(u, v));
	vec2 gy = dFdy(vec2(u, v));
	gx.x -= round(gx.x);   // a pixel quad that straddles the wrap sees a jump of one: take the short way round
	gy.x -= round(gy.x);
	vec2 uv = vec2(u, v);
	// mip level from the seam-corrected gradients, applied with textureLod (textureGrad shows a dotted line along the wrap on llvmpipe)
	vec2 gtx = gx * vec2(2048.0, 1024.0);
	vec2 gty = gy * vec2(2048.0, 1024.0);
	float lod2k = max(0.5 * log2(max(max(dot(gtx, gtx), dot(gty, gty)), 1e-8)) - 0.8, 0.0);
	float coslat = sqrt(max(1.0 - w.y * w.y, 0.0));
	float dfade = ss(0.30, 0.62, coslat);
	vec4 geo = textureLod(geo_t, uv, lod2k);
	vec4 dt = textureLod(detail_t, uv * vec2(16.0, 8.0), lod2k + 0.9);
	// the coast is ragged at the scale of the tile, the same in every epoch
	float cd = (geo.b - 0.5) * 64.0 + (dt.r - 0.5) * dfade * 9.0;
	float lm = ss(-0.8, 0.8, cd);
	if (debug == 2) {
		ALBEDO = vec3(n.x * 0.5 + 0.5);
		ALPHA = 1.0;
	} else if (debug == 1) {
		ALBEDO = vec3(lm);
		ALPHA = 1.0;
	} else {
	vec4 lt = textureLod(lights_t, uv, lod2k);
	lt *= lt;   // sqrt-coded
	vec4 cv = textureLod(cover_t, uv, max(lod2k - 1.0, 0.0));
	float eh = geo.r - 0.5;   // height above sea level (baked units; 0.22 is the highest peak)
	float alt = clamp(eh / 0.22 + (dt.r - 0.5) * 0.16 * dfade, 0.0, 1.0);   // the 8-bit height steps are dithered by the tile
	float lat_deg = degrees(asin(clamp(w.y, -1.0, 1.0)));
	float alat = abs(lat_deg);
	float rr = sqrt(max(1.0 - n.z * n.z, 0.0));

	vec3 east_u = cross(vec3(0.0, 1.0, 0.0), w);
	vec3 east = east_u / max(length(east_u), 1e-3);
	vec3 north = cross(w, east);
	float sx = dot(sun_obj, east);
	float sy = dot(sun_obj, north);

	// ---- clouds: dense cores plus thin veils, drifting; the same field offset towards the sun gives a soft shadow
	vec2 drift = vec2(-clock * motion * (3.0 / 3600.0), 0.0);   // eastward, 0.3 degrees/s faster than the ground; 3 turns per 3600 s, so no jump when the clock wraps
	float lodc = lod2k + 0.7;   // clouds are soft: no bias towards sharpness, so nothing is combed towards the limb
	vec3 c1 = textureLod(cloud_t, uv + drift, lodc).rgb;
	vec2 c2 = textureLod(cloud_t, uv + drift + vec2(sx * 0.0042 / max(coslat, 0.3), -sy * 0.0083), lodc).rg;
	float kc = mix(1.0, 0.70, smog);            // Industry: flatter, the cores weaken and the veils spread
	float kv = mix(0.62, 1.00, smog);
	float hole = ss(0.961, 0.978, dot(w, home_obj));
	float cld = clamp(c1.r * kc + c1.g * kv * 0.5 * (1.0 - 0.5 * c1.r) + c1.b * 0.22, 0.0, 1.0);
	cld = clamp(cld + (dt.r - 0.5) * 0.9 * cld * (1.0 - cld) * 4.0 * dfade, 0.0, 1.0);
	float cshade = clamp(c2.r * kc + c2.g * kv * 0.6, 0.0, 1.0);
	float vis = ss(0.1, 1.0, e) * (1.0 - hole);
	cld *= vis;
	cshade *= vis;

	// ---- relief: coarse slope plus the fine tile, soft
	// round 6: on high ground the shading comes from the baked ridges, not from the fine tile (it crumpled the mountains like paper)
	float hills = ss(0.10, 0.40, alt);
	vec2 sl = textureLod(slope_t, uv, max(lod2k - 1.0, 0.0) + 1.1 * hills).rg;   // softer slope on high ground
	vec2 sg = (sl - 0.5) * 10.5 + (dt.gb - 0.5) * dfade * 0.66 * (1.0 - 0.92 * hills);
	float gs = sg.x * sx + sg.y * sy;
	float bump = mix(clamp(1.0 - gs * 0.70, 0.58, 1.42), 1.0, 0.5 * prim);
	float steep = ss(0.9, 2.8, length((sl - 0.5) * 10.5));

	// ---- ground by moisture (baked: wind-carried from the sea, rained out by mountains), latitude and height
	float pat = mix(dt.a, 0.5 + (dt.a - 0.5) * 0.35, hills);   // and the patchy albedo evens out into ridge and valley tones
	float mlat = 0.5 + 0.35 * cos(radians(lat_deg * 6.0));
	float moist = clamp(geo.g * 1.05 + 0.12 * mlat + 0.03 - alt * 0.07 + (pat - 0.5) * 0.26, 0.0, 1.0);
	float cold = ss(50.0, 76.0, alat + 24.0 * alt);
	vec3 rockp = mix(vec3(0.15, 0.125, 0.11), vec3(0.28, 0.24, 0.21), clamp(alt + 0.3 * geo.g + 0.25 * (dt.r - 0.5), 0.0, 1.0));
	vec3 desert = mix(vec3(0.46, 0.34, 0.18), vec3(0.58, 0.44, 0.24), ss(0.40, 0.80, pat));
	vec3 steppe = mix(vec3(0.27, 0.30, 0.11), vec3(0.34, 0.37, 0.12), ss(0.40, 0.80, pat));
	vec3 lush = mix(vec3(0.05, 0.21, 0.045), vec3(0.19, 0.38, 0.075), ss(0.35, 0.75, pat));
	vec3 forest = mix(vec3(0.030, 0.135, 0.035), vec3(0.075, 0.235, 0.05), ss(0.35, 0.75, pat));
	vec3 gnd = mix(desert, steppe, ss(0.08, 0.24, moist));
	gnd = mix(gnd, lush, ss(0.22, 0.40, moist));
	gnd = mix(gnd, forest, ss(0.52, 0.80, moist));
	vec3 tundra = mix(vec3(0.16, 0.17, 0.12), vec3(0.26, 0.26, 0.19), pat);
	vec3 boreal = mix(vec3(0.035, 0.085, 0.045), vec3(0.075, 0.150, 0.075), pat);
	gnd = mix(gnd, mix(boreal, tundra, ss(0.55, 0.95, cold)), ss(0.15, 0.60, cold) * ss(0.25, 0.55, moist + 0.25 * cold));
	gnd = mix(gnd, tundra, ss(0.55, 0.95, cold) * (1.0 - ss(0.25, 0.55, moist + 0.25 * cold)));
	vec3 rockv = mix(vec3(0.21, 0.18, 0.155), vec3(0.36, 0.31, 0.27), pat * 0.6 + 0.4 * alt);
	vec3 mount = mix(gnd, rockv, ss(0.40, 0.85, alt));
	mount = mix(mount, rockv * 1.08, steep * 0.5);
	float snowline = mix(0.88, 0.34, clamp(alat / 75.0, 0.0, 1.0));
	mount = mix(mount, vec3(0.80, 0.82, 0.86), ss(snowline, snowline + 0.12, alt + 0.10 * (dt.r - 0.5)) * (1.0 - 0.45 * steep));
	vec3 ld = mix(rockp, mount, veg) * (0.94 + 0.12 * dt.r);
	ld = mix(ld, vec3(0.72, 0.62, 0.31), town * cv.r);
	ld = mix(ld, vec3(0.33, 0.30, 0.26), net * (1.0 - 0.5 * spc) * cv.g * 0.7);
	float riv = 1.0 - ss(0.25, 1.2, geo.a * 8.0);
	ld = mix(ld, vec3(0.03, 0.10, 0.20), riv * veg * 0.75);

	// ---- sea: navy where deep, teal over the shelf (the baked height says how deep), never a black oval
	float depth_h = max(-eh + (dt.r - 0.5) * 0.012, 0.0);
	float sh = 1.0 - ss(0.0, 0.058, depth_h);
	float shn = 1.0 - ss(0.0, 8.0, max(-cd, 0.0));   // plus a narrow, brighter band at the very shore
	vec3 deepc = mix(vec3(0.014, 0.074, 0.175), vec3(0.022, 0.106, 0.222), dt.a);
	vec3 seac = mix(deepc, vec3(0.050, 0.215, 0.255), sh * sh * 0.80);
	seac = mix(seac, vec3(0.070, 0.275, 0.285), shn * shn * 0.45);
	vec3 oc = mix(vec3(0.012, 0.018, 0.024), seac, veg);
	vec3 c = mix(oc, ld, lm);
	float relief = mix(1.0, bump, lm);
	// polar ice, exaggerated on purpose so its retreat can be read
	float thr = mix(62.0, 76.0, ss(3.2, 4.0, e));
	thr = mix(thr, 80.0, spc);
	// round 6 (A116): the ice edge is not a latitude line. The fine tile, read at one quarter of its frequency and a different offset in each hemisphere, wanders the edge by several
	// degrees (its noise is stretched along the parallels by the map, so at the poles the edge breaks into streaks that run along the meridians, like outlet glaciers),
	// plus two gentle longitude waves; the tile at its own scale roughens the border. Zero mean: the cap keeps its size, so the retreat in Industry stays readable.
	float lonr = atan(w.x, w.z);
	float hem = w.y >= 0.0 ? 0.0 : 0.43;
	float dts = textureLod(detail_t, uv * vec2(4.0, 2.0) + vec2(0.31 + hem, 0.57 + hem), lod2k + 1.2).r;
	float edge_off = 10.5 * (dts - 0.5) + 2.4 * sin(3.0 * lonr + 1.3 + 4.0 * hem) + 1.4 * sin(7.0 * lonr + 4.1 + 2.0 * hem) + 4.0 * (dt.r - 0.5);
	float ice = veg * ss(thr, thr + 2.4, alat + 14.0 * (geo.g - 0.5) + 6.0 * alt + edge_off);
	c = mix(c, mix(vec3(0.52, 0.68, 0.84), vec3(0.78, 0.88, 0.95), smoothstep(0.3, 0.7, geo.g) * lm + 0.3 * (1.0 - lm)) * (0.9 + 0.2 * dt.r), ice);
	relief = mix(relief, 0.72 + 0.28 * bump, ice);
	float spec = pow(max(dot(reflect(-sun_dir, n), vec3(0.0, 0.0, 1.0)), 0.0), 28.0) * (1.0 - lm) * veg * 0.5;

	// ---- air colour, haze
	vec3 air = mix(vec3(0.28, 0.55, 1.0), vec3(1.0, 0.45, 0.16), prim);
	air = mix(air, vec3(0.72, 0.55, 0.36), smog * 0.75);
	float th = 1.0 + prim + smog * 0.5;
	float hn = clamp(c1.r * 1.2 + c1.g * 0.6, 0.0, 1.0);
	float hz = prim * (0.45 + 0.14 * hn);
	float gain = key6(e, GAIN);   // day-side exposure per epoch, tuned so every epoch keeps the day-zone grey of spec 2.1
	// the sun reddens towards the terminator; the night side keeps a faint blue ambient, stronger on the paler ground
	vec3 sunc = mix(vec3(1.06, 0.95, 0.82), vec3(1.08, 1.0, 0.92), ss(0.0, 0.14, L));   // round 5: a smaller warm cast at the terminator than round 2
	float al = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 amb = (al * vec3(0.02, 0.05, 0.20) + vec3(0.0010, 0.0022, 0.0055)) * (1.0 - 0.7 * day);   // round 5: a little less navy than round 2
	vec3 lit = c * day * sunc * gain * relief * (1.0 - 0.40 * cshade * day) + amb + spec * day;
	vec3 ccol = mix(vec3(0.84, 0.86, 0.91), vec3(0.99, 0.98, 0.96), ss(0.10, 0.80, c1.r));
	float cgain = max(gain, 1.30 * (1.0 - ss(2.2, 3.0, e)));   // Band's ground is exposed lower (the grey gap to Creature) but its cloud tops keep their white
	vec3 clit = ccol * (0.80 + 0.20 * c1.r) * (day * sunc * (cgain * 0.55 + 1.10) + vec3(0.012, 0.028, 0.07));
	lit = mix(lit, clit, cld * 0.92 * (1.0 - 0.35 * smog));
	lit = mix(lit, vec3(1.0, 0.52, 0.22) * (day * 0.95 + 0.02) + amb * 2.0, hz);
	lit = mix(lit, vec3(0.52, 0.42, 0.29) * (day + 0.01), smog * 0.22);
	// round 4, Cell: the sea is not flat black, the murk lights it faintly; the glow of the cracks lights the murk over the night side
	lit += (1.0 - lm) * prim * vec3(0.030, 0.015, 0.008) * (0.30 + 0.70 * day) * (1.0 + 1.2 * pow(1.0 - n.z, 2.0)) * gain * 0.4;
	// round 6 (A116): from Band on, starlit sea at night, a little stronger over the shallow water, so a bay or a hole in the clouds never reads as a black disc
	lit += (1.0 - lm) * (1.0 - ice) * ss(1.3, 2.0, e) * night * vec3(0.0075, 0.0215, 0.0480) * (0.45 + 0.55 * sh) * (1.0 - 0.6 * ss(0.9, 1.0, rr));
	lit += prim * vec3(0.0035, 0.0016, 0.0008) * (1.0 + 0.8 * lm) * night + (1.0 - lm) * prim * vec3(0.010, 0.0045, 0.0022) * night;
	// lava (Cell): thin cracks from the fine tile under a coarse mask, never on the limb
	float ridge = 1.0 - abs(2.0 * dt.r - 1.0);
	float lava = prim * (0.62 * pow(ridge, 22.0) * ss(0.25, 0.60, cv.b) + 0.26 * cv.a) * lm * (1.0 - ss(0.94, 1.0, rr));
	lit += vec3(1.9, 0.50, 0.07) * lava * (0.10 + 0.90 * night) * lava_k * 1.8;
	lit += vec3(1.0, 0.62, 0.34) * prim * 0.30 * pow(max(L, 0.0), 5.0) * day * hz;   // haze sheen under the sun

	// ---- atmosphere: blue rim, also on the night side, and a warm band along the terminator
	float fr = pow(1.0 - n.z, 2.6);
	lit = mix(lit, air * (day * 1.15 + 0.05), clamp(fr * 0.85 * th * 0.62, 0.0, 0.92));
	lit += vec3(1.0, 0.42, 0.16) * exp(-pow((L - 0.03) / 0.12, 2.0)) * 0.025 * th;
	vec3 col = pow(1.0 - exp(-lit * 1.25), vec3(0.86));

	// ---- lights of the night side (round 4's discrete lights, added in display space so the dark side keeps them)
	float low = lm * (1.0 - 0.40 * ss(0.55, 0.95, alt)) * (1.0 - ice);
	float sea_w = (1.0 - lm) * (1.0 - ice);
	float flick = mix(1.0, 0.8 + 0.2 * sin(clock * 18.85 + (uv.x * 40.0 + uv.y * 60.0)), motion);
	vec3 glow = vec3(1.0, 0.50, 0.16) * fire * low * lt.r * 0.60 * flick;
	glow += vec3(1.0, 0.66, 0.30) * town * low * lt.g * 10.0 * (1.0 - 0.55 * net);
	glow += vec3(1.0, 0.78, 0.48) * net * low * lt.b * 3.6 * (1.0 - 0.45 * spc);
	glow += spc * lt.a * (vec3(1.0, 0.90, 0.72) * 3.6 * low + vec3(0.75, 0.90, 1.0) * 0.7 * sea_w);
	glow *= night * (1.0 - cld * 0.45) * (1.0 - 0.6 * ss(0.9, 1.0, rr));
	vec3 gd = pow(aces(glow), vec3(1.0 / 2.2));
	col = 1.0 - (1.0 - col) * (1.0 - gd);

	if (debug == 9) { col = vec3(lm, cld, 0.0); }
	if (debug == 4) { col = geo.rgb; }
	if (debug == 5) { col = c1; }
	if (debug == 6) { col = sqrt(lt.rgb); }
	if (debug == 7) { col = cv.rgb; }
	if (debug == 8) { col = dt.rgb; }
	if (debug == 3) { col = (u < 0.003 || u > 0.997) ? vec3(1.0, 0.0, 0.0) : col; }
	ALBEDO = col;
	ALPHA = ss(0.0, sqrt(3.0 / rad_px), n.z) * step(r2, 1.0);
	}
}
