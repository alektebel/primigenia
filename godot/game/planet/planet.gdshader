shader_type spatial;
// The planet of the start screen (docs/briefs/start-page-spec.md). One material, one uniform `epoch` (0-5) drives every state.
// Five texture samples per pixel (geo, slope, lights, cover, cover shifted for the cloud drift), no loops, no fbm.
render_mode unshaded, cull_back, depth_draw_never, blend_mix;

uniform sampler2D geo_t : filter_linear_mipmap_anisotropic, repeat_enable;     // R height, G wetness, B signed coast distance, A river distance
uniform sampler2D slope_t : filter_linear_mipmap_anisotropic, repeat_enable;   // RG relief slope
uniform sampler2D lights_t : filter_linear_mipmap_anisotropic, repeat_enable;  // R fires, G towns, B net, A space fill and sea points
uniform sampler2D cover_t : filter_linear_mipmap_anisotropic, repeat_enable;   // R cloud, G clearings, B built ground, A lava

uniform float epoch = 1.0;
uniform vec3 sun_dir = vec3(0.7, 0.5, 0.5);   // view space, set from the epoch by planet.gd
uniform float clock = 20.0;                   // seconds; the grey test freezes it
uniform float motion = 1.0;                   // 0 under reduced motion: no drift, no flicker
uniform float rad_px = 533.0;
uniform vec3 home_obj = vec3(0.0, 0.0, 1.0);
uniform int debug = 0;                        // 1 = land mask only (the "same world" test)

varying vec3 w_obj;
varying vec3 sun_obj;

float ss(float a, float b, float x) { return smoothstep(a, b, x); }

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
	vec4 geo = textureGrad(geo_t, uv, gx, gy);
	vec2 sl = textureGrad(slope_t, uv, gx, gy).rg;
	vec4 lt = textureGrad(lights_t, uv, gx, gy);
	lt *= lt;   // sqrt-coded
	vec4 cv = textureGrad(cover_t, uv, gx, gy);
	float cloud_raw = textureGrad(cover_t, uv + vec2(clock * motion * 0.00095, 0.0), gx, gy).r;

	float alt = clamp((geo.r - 0.5) / 0.22, 0.0, 1.0);
	float cd = (geo.b - 0.5) * 64.0;
	float lm = ss(-0.8, 0.8, cd);
	float wet = geo.g;
	if (debug == 1) {
		ALBEDO = vec3(lm);
		ALPHA = 1.0;
	} else {
	float lat_deg = degrees(asin(clamp(w.y, -1.0, 1.0)));
	float rr = sqrt(max(1.0 - n.z * n.z, 0.0));

	// relief
	vec3 east_u = cross(vec3(0.0, 1.0, 0.0), w);
	vec3 east = east_u / max(length(east_u), 1e-3);
	vec3 north = cross(w, east);
	vec2 sg = (sl - 0.5) * 12.0;
	float bump = clamp(1.0 - (sg.x * dot(sun_obj, east) + sg.y * dot(sun_obj, north)) * 1.1, 0.35, 1.7);

	// ground
	vec3 rock = mix(vec3(0.10, 0.085, 0.08), vec3(0.22, 0.19, 0.17), alt + 0.3 * wet);
	vec3 green = mix(vec3(0.07, 0.20, 0.06), vec3(0.24, 0.31, 0.10), wet);
	green = mix(green, vec3(0.55, 0.43, 0.25), ss(0.55, 0.75, wet) * (1.0 - ss(0.35, 0.5, abs(w.y))));
	vec3 ld = mix(rock, mix(green, vec3(0.36, 0.31, 0.27), ss(0.45, 0.9, alt)), veg);
	ld = mix(ld, vec3(0.62, 0.54, 0.27), town * cv.g * 0.9);
	ld = mix(ld, vec3(0.33, 0.30, 0.26), net * (1.0 - 0.5 * spc) * cv.b * 0.7);
	float riv = 1.0 - ss(0.25, 1.2, geo.a * 8.0);
	ld = mix(ld, vec3(0.03, 0.10, 0.20), riv * veg * 0.75);
	vec3 oc = mix(vec3(0.02, 0.028, 0.034), mix(vec3(0.012, 0.07, 0.17), vec3(0.05, 0.30, 0.36), exp(-max(-cd, 0.0) * 0.13)), veg);
	vec3 c = mix(oc, ld * bump, lm);
	// polar ice, exaggerated on purpose so its retreat can be read
	float thr = mix(62.0, 76.0, ss(3.2, 4.0, e));
	thr = mix(thr, 80.0, spc);
	float ice = veg * ss(thr, thr + 2.0, abs(lat_deg) + 14.0 * (wet - 0.5) + 6.0 * alt);
	c = mix(c, mix(vec3(0.52, 0.68, 0.84), vec3(0.78, 0.88, 0.95), smoothstep(0.3, 0.7, wet) * lm + 0.3 * (1.0 - lm)) * (0.80 + 0.20 * bump), ice);
	float spec = pow(max(dot(reflect(-sun_dir, n), vec3(0.0, 0.0, 1.0)), 0.0), 28.0) * (1.0 - lm) * veg * 0.5;

	// air colour, haze, cloud (with a cloud-free hole over home)
	vec3 air = mix(vec3(0.28, 0.55, 1.0), vec3(1.0, 0.45, 0.16), prim);
	air = mix(air, vec3(0.72, 0.55, 0.36), smog * 0.75);
	float th = 1.0 + prim + smog * 0.5;
	float hole = ss(0.961, 0.978, dot(w, home_obj));
	float cl = ss(0.10, 0.70, cloud_raw) * ss(0.1, 1.0, e) * (1.0 - hole);
	float hz = prim * 0.62 * (0.7 + 0.3 * cloud_raw);
	float gain = 1.85 + 0.2 * ss(1.2, 2.6, e) + 0.45 * town * (1.0 - ss(3.1, 4.0, e)) + 1.3 * spc - 0.35 * smog;   // slightly stronger sun as the haze lifts, so every epoch keeps its day-side value
	vec3 lit = c * (day * vec3(1.08, 1.0, 0.92) * gain + 0.012) + spec * day;
	lit = mix(lit, vec3(0.97, 0.96, 0.94) * (0.78 + 0.22 * cloud_raw) * (day * gain + 0.012), cl * 0.92 * (1.0 - 0.35 * smog));
	lit = mix(lit, vec3(1.0, 0.52, 0.22) * (day * 0.95 + 0.02), hz);
	lit = mix(lit, vec3(0.52, 0.42, 0.29) * (day + 0.01), smog * 0.38);
	// lava, never on the limb
	float lava = prim * cv.a * lm * (1.0 - ss(0.94, 1.0, rr));
	lit += vec3(2.4, 0.60, 0.08) * lava * (0.10 + 0.90 * night);

	// lights of the night side
	float low = lm * (1.0 - ss(0.45, 0.8, alt)) * (1.0 - ice);
	float sea_w = (1.0 - lm) * (1.0 - ice);
	float flick = mix(1.0, 0.8 + 0.2 * sin(clock * 18.85 + (uv.x * 40.0 + uv.y * 60.0)), motion);
	vec3 glow = vec3(1.0, 0.50, 0.16) * fire * low * lt.r * 3.4 * flick;
	glow += vec3(1.0, 0.66, 0.30) * town * low * lt.g * 6.5 * (1.0 - 0.3 * net);
	glow += vec3(1.0, 0.78, 0.48) * net * low * lt.b * 2.6 * (1.0 - 0.45 * spc);
	glow += spc * lt.a * (vec3(1.0, 0.90, 0.72) * 4.2 * low + vec3(0.75, 0.90, 1.0) * 1.4 * sea_w);
	lit += glow * night * (1.0 - cl * 0.45);

	// atmosphere
	float fr = pow(1.0 - n.z, 2.6);
	lit = mix(lit, air * (day * 1.15 + 0.03), clamp(fr * 0.85 * th * 0.62, 0.0, 0.92));
	lit += vec3(1.0, 0.42, 0.16) * exp(-pow((L - 0.03) / 0.10, 2.0)) * 0.04 * th;
	vec3 col = pow(1.0 - exp(-lit * 1.25), vec3(0.86));
	ALBEDO = col;
	ALPHA = ss(0.0, sqrt(3.0 / rad_px), n.z);
	}
}
