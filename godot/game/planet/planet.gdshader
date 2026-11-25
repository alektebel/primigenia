shader_type spatial;
// The planet of the start screen (docs/briefs/start-page-spec.md). One material, one uniform `epoch` (0-5) drives every state.
// Seven texture samples per pixel (geo, slope, lights, cover, detail tile, cloud, cloud again offset for its shadow), no loops, no fbm.
render_mode unshaded, cull_back, depth_draw_never, blend_mix;

uniform sampler2D geo_t : filter_linear_mipmap_anisotropic, repeat_enable;     // R height, G wetness, B signed coast distance, A river distance
uniform sampler2D slope_t : filter_linear_mipmap_anisotropic, repeat_enable;   // RG relief slope
uniform sampler2D lights_t : filter_linear_mipmap_anisotropic, repeat_enable;  // R fires, G towns, B net, A space fill and sea points
uniform sampler2D cover_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R clearings, G built ground, B lava core, A lava glow
uniform sampler2D detail_t : filter_linear_mipmap_anisotropic, repeat_enable;  // tileable 22.5 degrees: R fine height, GB slope, A patchy albedo
uniform sampler2D cloud_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R dense cores, G thin veils

uniform float epoch = 1.0;
uniform vec3 sun_dir = vec3(0.7, 0.5, 0.5);   // view space, set from the epoch by planet.gd
uniform float clock = 20.0;                   // seconds; the grey test freezes it
uniform float motion = 1.0;                   // 0 under reduced motion: no drift, no flicker
uniform float rad_px = 533.0;
uniform vec3 home_obj = vec3(0.0, 0.0, 1.0);
uniform float lava_k = 1.0;
uniform int debug = 0;                        // 1 = land mask only (the "same world" test)

varying vec3 w_obj;
varying vec3 sun_obj;

float ss(float a, float b, float x) { return smoothstep(a, b, x); }
const float GAIN[6] = float[6](2.2, 1.12, 1.12, 1.1, 0.88, 0.35);
float key6(float e, float k[6]) {
	float x = clamp(e, 0.0, 4.9999);
	int i = int(floor(x));
	return mix(k[i], k[i + 1], x - float(i));
}

void vertex() {
	w_obj = normalize(VERTEX);
	mat3 r = mat3(normalize(MODEL_MATRIX[0].xyz), normalize(MODEL_MATRIX[1].xyz), normalize(MODEL_MATRIX[2].xyz));
	sun_obj = transpose(r) * sun_dir;   // camera looks down -Z with no rotation, so view space = world space
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 w = normalize(w_obj);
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

	// equirectangular lookup, with the gradients taken from whichever side of the seam is continuous
	float u = atan(w.x, w.z) / TAU + 0.5;
	float v = 0.5 - asin(clamp(w.y, -1.0, 1.0)) / PI;
	float ub = fract(u + 0.5);
	vec2 ga1 = dFdx(vec2(u, v)); vec2 ga2 = dFdy(vec2(u, v));
	vec2 gb1 = dFdx(vec2(ub, v)); vec2 gb2 = dFdy(vec2(ub, v));
	bool useb = dot(ga1, ga1) + dot(ga2, ga2) > dot(gb1, gb1) + dot(gb2, gb2);
	vec2 gx = useb ? gb1 : ga1;
	vec2 gy = useb ? gb2 : ga2;
	vec2 uv = vec2(u, v);
	float coslat = sqrt(max(1.0 - w.y * w.y, 0.0));
	float dfade = ss(0.30, 0.62, coslat);
	vec4 geo = textureGrad(geo_t, uv, gx, gy);
	vec4 dt = textureGrad(detail_t, uv * vec2(16.0, 8.0), gx * vec2(16.0, 8.0), gy * vec2(16.0, 8.0));
	// the coast is ragged at the scale of the tile, the same in every epoch
	float cd = (geo.b - 0.5) * 64.0 + (dt.r - 0.5) * dfade * 9.0;
	float lm = ss(-0.8, 0.8, cd);
	if (debug == 1) {
		ALBEDO = vec3(lm);
		ALPHA = 1.0;
	} else {
	vec2 sl = textureGrad(slope_t, uv, gx, gy).rg;
	vec4 lt = textureGrad(lights_t, uv, gx, gy);
	lt *= lt;   // sqrt-coded
	vec4 cv = textureGrad(cover_t, uv, gx, gy);
	float alt = clamp((geo.r - 0.5) / 0.22 + (dt.r - 0.5) * 0.16 * dfade, 0.0, 1.0);   // the 8-bit height steps are dithered by the tile
	float wet = geo.g;
	float lat_deg = degrees(asin(clamp(w.y, -1.0, 1.0)));
	float rr = sqrt(max(1.0 - n.z * n.z, 0.0));

	vec3 east_u = cross(vec3(0.0, 1.0, 0.0), w);
	vec3 east = east_u / max(length(east_u), 1e-3);
	vec3 north = cross(w, east);
	float sx = dot(sun_obj, east);
	float sy = dot(sun_obj, north);

	// clouds: dense cores plus thin veils, drifting; the same field offset towards the sun gives a soft shadow
	vec2 drift = vec2(-clock * motion * (3.0 / 3600.0), 0.0);   // eastward, 0.3 degrees/s faster than the ground; 3 turns per 3600 s clock wrap, so no jump
	vec2 c1 = textureGrad(cloud_t, uv + drift, gx, gy).rg;
	vec2 c2 = textureGrad(cloud_t, uv + drift + vec2(sx * 0.0042 / max(coslat, 0.3), -sy * 0.0083), gx, gy).rg;
	float kc = mix(1.0, 0.50, smog);            // Industry: flatter, the cores weaken and the veils spread
	float kv = mix(0.62, 1.00, smog);
	float hole = ss(0.961, 0.978, dot(w, home_obj));
	float cld = clamp(c1.r * kc + c1.g * kv * 0.5 * (1.0 - 0.5 * c1.r), 0.0, 1.0);
	cld = clamp(cld + (dt.r - 0.5) * 0.9 * cld * (1.0 - cld) * 4.0 * dfade, 0.0, 1.0);
	float cshade = clamp(c2.r * kc + c2.g * kv * 0.6, 0.0, 1.0);
	float vis = ss(0.1, 1.0, e) * (1.0 - hole);
	cld *= vis;
	cshade *= vis;

	// relief: coarse slope plus the fine tile, soft
	vec2 sg = (sl - 0.5) * 10.5 + (dt.gb - 0.5) * dfade * 0.66;
	float gs = sg.x * sx + sg.y * sy;
	float bump = clamp(1.0 - gs * 0.85, 0.5, 1.5);
	float steep = ss(0.9, 2.8, length((sl - 0.5) * 10.5));

	// ground: dark forest, meadow, steppe, ochre, bare rock
	float pat = dt.a;
	vec3 rockp = mix(vec3(0.15, 0.125, 0.11), vec3(0.28, 0.24, 0.21), clamp(alt + 0.3 * wet + 0.25 * (dt.r - 0.5), 0.0, 1.0));
	vec3 lush = mix(vec3(0.05, 0.20, 0.04), vec3(0.23, 0.37, 0.07), wet);
	vec3 gnd = mix(lush, vec3(0.30, 0.34, 0.12), ss(0.48, 0.74, pat) * (0.35 + 0.65 * (1.0 - wet)));
	gnd = mix(gnd, vec3(0.52, 0.40, 0.22), ss(0.55, 0.75, wet) * (1.0 - ss(0.35, 0.5, abs(w.y))));
	vec3 rockv = mix(vec3(0.21, 0.18, 0.155), vec3(0.36, 0.31, 0.27), pat * 0.6 + 0.4 * alt);
	vec3 mount = mix(gnd, rockv, ss(0.45, 0.9, alt));
	mount = mix(mount, rockv * 1.08, steep * 0.5);
	vec3 ld = mix(rockp, mount, veg) * (0.94 + 0.12 * dt.r);
	ld = mix(ld, vec3(0.72, 0.62, 0.31), town * cv.r);
	ld = mix(ld, vec3(0.33, 0.30, 0.26), net * (1.0 - 0.5 * spc) * cv.g * 0.7);
	float riv = 1.0 - ss(0.25, 1.2, geo.a * 8.0);
	ld = mix(ld, vec3(0.03, 0.10, 0.20), riv * veg * 0.75);

	// sea: dark teal at the shore, darkening smoothly with depth over a narrow band, no bright rim
	float depth = max(-cd, 0.0);
	float sh = 1.0 - ss(0.0, 11.0, depth);
	vec3 deepc = mix(vec3(0.012, 0.070, 0.170), vec3(0.020, 0.100, 0.215), dt.a);
	vec3 seac = mix(deepc, vec3(0.050, 0.215, 0.255), sh * sh * 0.85);
	vec3 oc = mix(vec3(0.012, 0.018, 0.024), seac, veg);
	vec3 c = mix(oc, ld, lm);
	float relief = mix(1.0, bump, lm);
	// polar ice, exaggerated on purpose so its retreat can be read
	float thr = mix(62.0, 76.0, ss(3.2, 4.0, e));
	thr = mix(thr, 80.0, spc);
	float ice = veg * ss(thr, thr + 2.0, abs(lat_deg) + 14.0 * (wet - 0.5) + 6.0 * alt);
	c = mix(c, mix(vec3(0.52, 0.68, 0.84), vec3(0.78, 0.88, 0.95), smoothstep(0.3, 0.7, wet) * lm + 0.3 * (1.0 - lm)) * (0.9 + 0.2 * dt.r), ice);
	relief = mix(relief, 0.72 + 0.28 * bump, ice);
	float spec = pow(max(dot(reflect(-sun_dir, n), vec3(0.0, 0.0, 1.0)), 0.0), 28.0) * (1.0 - lm) * veg * 0.5;

	// air colour, haze
	vec3 air = mix(vec3(0.28, 0.55, 1.0), vec3(1.0, 0.45, 0.16), prim);
	air = mix(air, vec3(0.72, 0.55, 0.36), smog * 0.75);
	float th = 1.0 + prim + smog * 0.5;
	float hn = clamp(c1.r * 1.2 + c1.g * 0.6, 0.0, 1.0);
	float hz = prim * (0.45 + 0.14 * hn);
	float gain = key6(e, GAIN);   // day-side exposure per epoch, tuned so every epoch keeps the day-zone grey of spec 2.1
	// the sun reddens towards the terminator; the night side keeps a faint blue ambient, stronger on the paler ground
	vec3 sunc = mix(vec3(1.20, 0.86, 0.62), vec3(1.08, 1.0, 0.92), ss(0.0, 0.14, L));
	float al = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 amb = (al * vec3(0.02, 0.05, 0.28) + vec3(0.0010, 0.0025, 0.0075)) * (1.0 - 0.7 * day);
	vec3 lit = c * day * sunc * gain * relief * (1.0 - 0.40 * cshade * day) + amb + spec * day;
	vec3 ccol = mix(vec3(0.84, 0.86, 0.91), vec3(0.99, 0.98, 0.96), ss(0.10, 0.80, c1.r));
	vec3 clit = ccol * (0.80 + 0.20 * c1.r) * (day * sunc * (gain * 0.55 + 1.10) + vec3(0.012, 0.028, 0.07));
	lit = mix(lit, clit, cld * 0.92 * (1.0 - 0.35 * smog));
	lit = mix(lit, vec3(1.0, 0.52, 0.22) * (day * 0.95 + 0.02) + amb * 2.0, hz);
	lit = mix(lit, vec3(0.52, 0.42, 0.29) * (day + 0.01), smog * 0.38);
	// lava (Cell): thin cracks with a faint wide glow, never on the limb
	float lava = prim * (0.8 * cv.b + 0.34 * cv.a) * lm * (1.0 - ss(0.94, 1.0, rr));
	lit += vec3(1.9, 0.50, 0.07) * lava * (0.10 + 0.90 * night) * lava_k;
	lit += vec3(1.0, 0.62, 0.34) * prim * 0.30 * pow(max(L, 0.0), 5.0) * day * hz;   // haze sheen under the sun

	// lights of the night side
	float low = lm * (1.0 - 0.40 * ss(0.55, 0.95, alt)) * (1.0 - ice);
	float sea_w = (1.0 - lm) * (1.0 - ice);
	float flick = mix(1.0, 0.8 + 0.2 * sin(clock * 18.85 + (uv.x * 40.0 + uv.y * 60.0)), motion);
	vec3 glow = vec3(1.0, 0.50, 0.16) * fire * low * lt.r * 3.4 * flick;
	glow += vec3(1.0, 0.66, 0.30) * town * low * lt.g * 5.8 * (1.0 - 0.3 * net);
	glow += vec3(1.0, 0.78, 0.48) * net * low * lt.b * 3.0 * (1.0 - 0.45 * spc);
	glow += spc * lt.a * (vec3(1.0, 0.90, 0.72) * 3.9 * low + vec3(0.75, 0.90, 1.0) * 1.4 * sea_w);
	lit += glow * night * (1.0 - cld * 0.45);

	// atmosphere: blue rim also on the night side, and a warm band along the terminator
	float fr = pow(1.0 - n.z, 2.6);
	lit = mix(lit, air * (day * 1.15 + 0.05), clamp(fr * 0.85 * th * 0.62, 0.0, 0.92));
	lit += vec3(1.0, 0.42, 0.16) * exp(-pow((L - 0.03) / 0.12, 2.0)) * 0.04 * th;
	vec3 col = pow(1.0 - exp(-lit * 1.25), vec3(0.86));
	ALBEDO = col;
	ALPHA = ss(0.0, sqrt(3.0 / rad_px), n.z);
	}
}
