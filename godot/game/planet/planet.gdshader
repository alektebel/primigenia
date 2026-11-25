shader_type spatial;
// The planet of the start screen (docs/briefs/start-page-spec.md). One material, one uniform `epoch` (0-5) drives every state.
// Eight texture samples per pixel (geo, slope, lights, cover, detail tile, cloud, cloud again offset for its shadow and self-shadow, atmosphere LUT),
// no loops, no fbm. Linear light end to end: sun irradiance pi, single-scattering atmosphere from the baked LUT, ACES, sRGB.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;

uniform sampler2D geo_t : filter_linear_mipmap_anisotropic, repeat_enable;     // R height, G wetness, B signed coast distance, A river distance
uniform sampler2D slope_t : filter_linear_mipmap_anisotropic, repeat_enable;   // RG relief slope
uniform sampler2D lights_t : filter_linear_mipmap_anisotropic, repeat_enable;  // R fires, G towns, B net, A space fill and sea points
uniform sampler2D cover_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R clearings, G built ground, B lava core, A lava glow
uniform sampler2D detail_t : filter_linear_mipmap_anisotropic, repeat_enable;  // tileable 22.5 degrees: R fine height, GB slope, A patchy albedo
uniform sampler2D cloud_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R low deck, G low veils and cumulus, B high cirrus
uniform sampler2D atmo_t : filter_linear, repeat_disable;                      // single-scattering LUT, see bake_planet.gd _bake_atmo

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
const float GAIN[6] = float[6](1.1, 0.72, 0.43, 0.92, 0.76, 0.70);   // sun irradiance multiplier per epoch (exposure is fixed within an epoch)
float key6(float e, float k[6]) {
	float x = clamp(e, 0.0, 4.9999);
	int i = int(floor(x));
	return mix(k[i], k[i + 1], x - float(i));
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);   // one full-frame quad; the sphere is intersected analytically (orthographic view), so there is no mesh seam
}

const float RIMK = 3.2;   // round 4: the round 3 LUT stays, its strength was too low (thin bright blue limb on the lit side)
const float BMAX = 1.01512;   // top of the atmosphere over the ground radius (6714 / 6614 km)

// sun colour at the ground: Kasten-Young air mass through the canon atmosphere's vertical optical depth (Rayleigh x1.6, Mie x1.5, ozone)
vec3 sun_ground(float L) {
	float c = clamp(L, 0.0, 1.0);
	float vis = ss(-0.10, 0.14, L);
	float m = 1.0 / (c + 0.50572 * pow(max(96.07995 - degrees(acos(c)), 0.5), -1.6364));
	vec3 tau = vec3(0.0705, 0.1650, 0.4020) + vec3(0.0151) + vec3(0.0165, 0.0480, 0.0022);
	return exp(-tau * 0.26 * m) * vis;   // 0.62: the sun's own path is thinner than the canon optical depth suggests once multiple scattering lights the twilight
}
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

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
	float day = ss(-0.04, 0.16, L);
	float night = 1.0 - ss(-0.16, 0.10, L);

	// equirectangular lookup, gradients corrected across the seam
	float u = atan(w.x, w.z) / TAU + 0.5;
	float v = 0.5 - asin(clamp(w.y, -1.0, 1.0)) / PI;
	vec2 gx = dFdx(vec2(u, v));
	vec2 gy = dFdy(vec2(u, v));
	gx.x -= round(gx.x);   // a pixel quad that straddles the wrap sees a jump of one: take the short way round
	gy.x -= round(gy.x);
	vec2 uv = vec2(u, v);
	// mip level from the seam-corrected gradients, applied with textureLod (textureGrad shows a dotted line along the wrap on llvmpipe);
	// the bias keeps some of the anisotropic detail towards the limb
	vec2 gtx = gx * vec2(2048.0, 1024.0);
	vec2 gty = gy * vec2(2048.0, 1024.0);
	float lod2k = max(0.5 * log2(max(max(dot(gtx, gtx), dot(gty, gty)), 1e-8)) - 0.8, 0.0);
	float coslat = sqrt(max(1.0 - w.y * w.y, 0.0));
	float dfade = ss(0.30, 0.62, coslat);
	vec4 geo = textureLod(geo_t, uv, lod2k);
	vec4 dt = textureLod(detail_t, uv * vec2(16.0, 8.0), lod2k + 0.9);   // round 4: was +2, which blurred the ground; 8192 texels round the equator against about 5000 pixels needs about +0.7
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
	vec2 sl = textureLod(slope_t, uv, max(lod2k - 1.0, 0.0)).rg;
	vec4 lt = textureLod(lights_t, uv, lod2k);
	lt *= lt;   // sqrt-coded
	vec4 cv = textureLod(cover_t, uv, max(lod2k - 1.0, 0.0));
	float alt = clamp((geo.r - 0.5) / 0.22 + (dt.r - 0.5) * 0.16 * dfade, 0.0, 1.0);   // the 8-bit height steps are dithered by the tile
	float lat_deg = degrees(asin(clamp(w.y, -1.0, 1.0)));
	float alat = abs(lat_deg);
	float rr = sqrt(max(1.0 - n.z * n.z, 0.0));

	vec3 east_u = cross(vec3(0.0, 1.0, 0.0), w);
	vec3 east = east_u / max(length(east_u), 1e-3);
	vec3 north = cross(w, east);
	float sx = dot(sun_obj, east);
	float sy = dot(sun_obj, north);

	// ---- clouds: low deck and veils (R, G), high cirrus (B); the same field offset towards the sun gives the shadow
	vec2 drift = vec2(-clock * motion * (3.0 / 3600.0), 0.0);   // eastward, 0.3 degrees/s faster than the ground; 3 turns per 3600 s, so no jump when the clock wraps
	vec3 c1 = textureLod(cloud_t, uv + drift, lod2k).rgb;
	vec3 c2 = textureLod(cloud_t, uv + drift + vec2(sx * 0.0070 / max(coslat, 0.3), -sy * 0.0140), lod2k).rgb;
	float kc = mix(1.0, 0.36, smog);            // Industry: flatter, the cores weaken and the veils spread
	float kv = mix(0.62, 1.00, smog);
	float hole = ss(0.961, 0.978, dot(w, home_obj));
	float vis = ss(0.1, 1.0, e) * (1.0 - hole);
	float lowc = clamp(c1.r * kc + c1.g * kv * 0.5 * (1.0 - 0.5 * c1.r), 0.0, 1.0);
	lowc = clamp(lowc + (dt.r - 0.5) * 0.9 * lowc * (1.0 - lowc) * 4.0 * dfade, 0.0, 1.0) * vis;
	float highc = c1.b * 0.27 * vis * (1.0 - 0.4 * smog);
	float cshade = clamp(c2.r * kc + c2.g * kv * 0.6, 0.0, 1.0) * vis;
	float selfsh = clamp(c2.r * kc - 0.7 * c1.r * kc + 0.45 * (c2.g - c1.g), 0.0, 1.0);

	// ---- relief: coarse slope plus the fine tile, soft
	vec2 sg = (sl - 0.5) * 10.5 + (dt.gb - 0.5) * dfade * 0.5;
	float gs = sg.x * sx + sg.y * sy;
	float bump = clamp(1.0 - gs * 0.55, 0.72, 1.25);
	float steep = ss(0.9, 2.8, length((sl - 0.5) * 10.5));

	// ---- ground: biomes by latitude, wetness and height, snow on the mountains, muted natural albedo (linear)
	float pat = ss(0.22, 0.78, dt.a);   // round 4: sharper patches, as in round 2
	float mlat = 0.5 + 0.35 * cos(radians(lat_deg * 6.0));   // wet at the equator and 60 degrees, dry at 30
	float moist = clamp(geo.g * 0.75 + mlat * 0.55 - 0.04 - alt * 0.12 + (dt.a - 0.5) * 0.34, 0.0, 1.0);   // round 4: patches of forest, grass and dry ground
	float cold = ss(50.0, 76.0, alat + 24.0 * alt);
	vec3 desert = mix(vec3(0.40, 0.28, 0.14), vec3(0.56, 0.41, 0.21), pat);
	vec3 steppe = mix(vec3(0.22, 0.20, 0.075), vec3(0.36, 0.31, 0.10), pat);
	vec3 grass = mix(vec3(0.060, 0.190, 0.028), vec3(0.290, 0.360, 0.060), pat);
	vec3 forest = mix(vec3(0.026, 0.105, 0.018), vec3(0.130, 0.220, 0.036), pat);
	vec3 boreal = mix(vec3(0.020, 0.040, 0.028), vec3(0.034, 0.056, 0.036), pat);
	vec3 tundra = mix(vec3(0.095, 0.090, 0.068), vec3(0.150, 0.140, 0.105), pat);
	vec3 rock = mix(vec3(0.105, 0.092, 0.082), vec3(0.205, 0.180, 0.160), pat * 0.7 + 0.3 * alt);
	vec3 bio = mix(desert, steppe, ss(0.14, 0.34, moist));
	bio = mix(bio, grass, ss(0.30, 0.48, moist));
	bio = mix(bio, forest, ss(0.50, 0.80, moist));
	bio = mix(bio, mix(boreal, tundra, ss(0.55, 0.95, cold)), ss(0.15, 0.60, cold));
	vec3 mount = mix(bio, rock, clamp(ss(0.42, 0.85, alt) + steep * 0.55, 0.0, 1.0));
	float snowline = mix(0.90, 0.30, clamp(alat / 75.0, 0.0, 1.0));
	float snow = ss(snowline, snowline + 0.14, alt + 0.10 * (dt.r - 0.5)) * (1.0 - 0.45 * steep);
	vec3 ld = mix(mount, vec3(0.66, 0.68, 0.72), snow * veg);
	vec3 rockp = mix(vec3(0.075, 0.062, 0.055), vec3(0.17, 0.145, 0.125), clamp(alt + 0.3 * geo.g + 0.25 * (dt.r - 0.5), 0.0, 1.0));   // primordial rock, no green
	ld = mix(rockp, ld, veg) * (0.52 + 0.96 * dt.r);   // round 4: mottled ground, as in round 2
	ld = mix(ld, vec3(0.47, 0.38, 0.165), town * cv.r);
	ld = mix(ld, vec3(0.16, 0.145, 0.125), net * (1.0 - 0.5 * spc) * cv.g * 0.7);
	float riv = 1.0 - ss(0.25, 1.2, geo.a * 8.0);
	ld = mix(ld, vec3(0.012, 0.04, 0.075), riv * veg * 0.8);

	// ---- sea: near black blue, shallow water only in a narrow band at the coast
	float depth = max(-cd, 0.0);
	float sh = 1.0 - ss(0.0, 10.0, depth);
	vec3 deepc = mix(vec3(0.0100, 0.0420, 0.1300), vec3(0.0150, 0.0600, 0.1700), dt.a);
	vec3 seac = mix(deepc, vec3(0.040, 0.170, 0.200), sh * sh * 0.45);
	vec3 oc = mix(vec3(0.004, 0.005, 0.007), seac, veg);
	vec3 alb = mix(oc, ld, lm);
	float relief = mix(1.0, bump, lm);
	// polar ice, exaggerated on purpose so its retreat can be read
	float thr = mix(62.0, 76.0, ss(3.2, 4.0, e));
	thr = mix(thr, 80.0, spc);
	float ice = veg * ss(thr, thr + 2.0, alat + 14.0 * (geo.g - 0.5) + 6.0 * alt);
	alb = mix(alb, mix(vec3(0.42, 0.52, 0.62), vec3(0.78, 0.82, 0.86), smoothstep(0.3, 0.7, geo.g) * lm + 0.3 * (1.0 - lm)) * (0.9 + 0.2 * dt.r), ice);
	relief = mix(relief, 0.8 + 0.2 * bump, ice);

	// ---- light: sun through the air (reddens towards the terminator), a little skylight, then the surface
	float SE = key6(e, GAIN);
	vec3 tsun = sun_ground(L);
	float Lp = clamp((L + 0.10) / 1.10, 0.0, 1.0);   // wrapped: the light reaches the terminator, so two thirds of the disc read as lit
	vec3 sunl = tsun * SE * (Lp * (1.0 - 0.45 * cshade) * relief);
	vec3 skyl = vec3(0.30, 0.46, 0.80) * 0.10 * SE * ss(-0.30, 0.30, L) * (0.6 + 0.4 * relief);
	float al = dot(alb, vec3(0.299, 0.587, 0.114));
	vec3 earthlit = (alb * 0.0035 + vec3(0.0006, 0.0009, 0.0016)) * (1.0 - 0.8 * day);   // the night side is near black, faintly readable
	vec3 surf = alb * (sunl + skyl) + earthlit;
	// ocean: Fresnel sheen of the sky and the sun glint (GGX, wind-varying roughness), only on open water and not under cloud
	float oce = (1.0 - lm) * (1.0 - ice) * veg;
	vec3 Vv = vec3(0.0, 0.0, 1.0);
	vec3 Hh = normalize(sun_dir + Vv);
	float NoH = max(dot(n, Hh), 0.0);
	float rough = mix(0.075, 0.24, ss(0.25, 0.75, dt.a)) * (1.0 + 0.5 * ss(0.5, 1.0, rr));
	float a2 = rough * rough;
	float dd = NoH * NoH * (a2 - 1.0) + 1.0;
	float Dg = a2 / (PI * dd * dd);
	float VoH = max(dot(Vv, Hh), 0.0);
	float Fh = 0.02 + 0.98 * pow(1.0 - VoH, 5.0);
	float NoV = max(n.z, 0.04);
	float glint = Dg * Fh * PI / (4.0 * NoV) * step(0.0, L) * SE;
	float Fv = 0.02 + 0.98 * pow(1.0 - NoV, 5.0);
	surf += oce * (glint * tsun * (1.0 - 0.6 * cshade) + Fv * vec3(0.10, 0.20, 0.45) * SE * ss(-0.2, 0.4, L) * 0.9);

	// ---- clouds, lit by the same sun with a self-shadow, a blue ambient and a grey underside
	vec3 ccol = mix(vec3(0.62, 0.65, 0.72), vec3(0.93, 0.93, 0.91), ss(0.05, 0.85, c1.r));
	float CE = max(SE, 0.78);   // cloud tops keep their brightness when an epoch's ground is exposed lower (Band)
	vec3 cl = ccol * 1.5 * (tsun * CE * (0.20 + 0.80 * Lp) * (1.0 - 0.60 * selfsh) + skyl * 1.6 + vec3(0.0016, 0.0022, 0.0040) * (1.0 - day) * 0.8);
	surf = mix(surf, cl, ss(0.12, 0.78, lowc) * 0.95 * (1.0 - 0.30 * smog));
	vec3 hc = vec3(0.90, 0.92, 0.95) * (tsun * SE * (0.25 + 0.75 * Lp) + skyl * 1.2 + vec3(0.0012, 0.0018, 0.0032) * (1.0 - day));
	surf = mix(surf, hc, highc * 0.7);
	float cld = max(lowc, highc * 0.7);

	// ---- epoch haze: primordial orange murk (Cell), brown smog (Industry)
	vec3 air = mix(vec3(0.28, 0.55, 1.0), vec3(1.0, 0.45, 0.16), prim);
	air = mix(air, vec3(0.72, 0.55, 0.36), smog * 0.75);
	float th = 1.0 + prim + smog * 0.5;
	float hn = clamp(c1.r * 1.2 + c1.g * 0.6, 0.0, 1.0);
	float hz = prim * (0.45 + 0.14 * hn);
	float lam = 0.15 * ss(-0.05, 0.25, L) + 0.85 * Lp;   // haze is lit like a thick cloud: it follows the sun, not a flat tint
	vec3 hazec = mix(vec3(0.55, 0.20, 0.07), vec3(0.62, 0.30, 0.12), Lp) * SE;
	surf = mix(surf, hazec * lam * 1.05 + earthlit * 2.0, hz);
	surf = mix(surf, vec3(0.30, 0.22, 0.14) * SE * lam * mix(vec3(1.0), tsun / max(tsun.r, 1e-3), 0.5), smog * 0.50);
	// round 4, Cell: the sea is not flat black, the murk lights it faintly (a haze-lit sheen that follows the sun and rises towards the limb)
	surf += (1.0 - lm) * prim * vec3(0.030, 0.015, 0.008) * (0.30 + 0.70 * Lp) * (1.0 + 1.2 * pow(1.0 - n.z, 2.0)) * SE;
	surf += prim * vec3(0.0035, 0.0016, 0.0008) * (1.0 + 0.8 * lm) * night;   // the glow of the cracks lights the murk over the whole night side, so no land or sea is a flat black shape
	// lava (Cell): thin cracks from the fine tile under a coarse mask, never on the limb
	float ridge = 1.0 - abs(2.0 * dt.r - 1.0);
	float lava = prim * (0.62 * pow(ridge, 22.0) * ss(0.25, 0.60, cv.b) + 0.26 * cv.a) * lm * (1.0 - ss(0.94, 1.0, rr));
	surf += vec3(1.9, 0.50, 0.07) * lava * (0.10 + 0.90 * night) * lava_k;

	// ---- lights of the night side
	float low = lm * (1.0 - 0.40 * ss(0.55, 0.95, alt)) * (1.0 - ice);
	float sea_w = (1.0 - lm) * (1.0 - ice);
	float flick = mix(1.0, 0.8 + 0.2 * sin(clock * 18.85 + (uv.x * 40.0 + uv.y * 60.0)), motion);
	vec3 glow = vec3(1.0, 0.50, 0.16) * fire * low * lt.r * 1.35 * flick;
	glow += vec3(1.0, 0.66, 0.30) * town * low * lt.g * 18.0 * (1.0 - 0.3 * net);
	glow += vec3(1.0, 0.78, 0.48) * net * low * lt.b * 2.4 * (1.0 - 0.45 * spc);
	glow += spc * lt.a * (vec3(1.0, 0.90, 0.72) * 3.6 * low + vec3(0.75, 0.90, 1.0) * 0.7 * sea_w);
	surf += glow * night * (1.0 - cld * 0.45);

	// ---- atmosphere: baked single scattering. In-scatter adds, the view transmittance dims the surface and reddens it a little.
	float bu = 1.0 - sqrt(max((BMAX - rr) / BMAX, 0.0));
	vec2 sxy = normalize(sun_dir.xy + vec2(1e-5));
	float tq = dot(rr > 1e-4 ? n.xy / rr : vec2(1.0, 0.0), sxy);
	float tqc = clamp(0.5 * tq + 0.5, 0.5 / 32.0, 1.0 - 0.5 / 32.0);
	float s0 = clamp(floor(e), 0.0, 5.0);
	vec4 at = texture(atmo_t, vec2(bu, (s0 + tqc) / 6.0));
	float ef = clamp(e - s0, 0.0, 1.0);
	if (ef > 0.001 && s0 < 4.5) {   // a ninth fetch only while the epoch is between two stops (the 0.8 s morph); at rest there are eight
		vec4 at2 = texture(atmo_t, vec2(bu, (s0 + 1.0 + tqc) / 6.0));
		at = mix(at, at2, ss(0.0, 1.0, ef));
	}
	vec3 ins = at.rgb * at.rgb * 6.0 * mix(1.0, RIMK, ss(0.82, 0.995, rr)) * SE;   // stronger only at the limb
	vec3 tv = pow(vec3(max(at.a, 1e-4)), vec3(0.43, 1.0, 2.44));
	vec3 col = surf * tv + ins * mix(vec3(1.0), vec3(1.15, 0.85, 0.55), prim * 0.8 + smog * 0.5);
	col += vec3(0.010, 0.026, 0.065) * pow(1.0 - n.z, 4.0) * night * veg;   // round 4: a faint blue limb that fades round to the night side
	col += vec3(1.0, 0.62, 0.34) * prim * 0.30 * pow(Lp, 5.0) * day * hz * SE * 0.2;

	col = pow(aces(col * 1.0), vec3(1.0 / 2.2));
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
