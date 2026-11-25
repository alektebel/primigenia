shader_type spatial;
// Everything outside the limb (atmosphere ring from the baked LUT, a few stars) plus the orbital ring and glints.
// One full-frame quad drawn additively after the planet. No per-pixel loops: stars are one hashed cell per pixel, the ring glints one sector per pixel.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_add;

uniform sampler2D atmo_t : filter_linear, repeat_disable;
uniform float epoch = 1.0;
uniform vec3 sun_dir = vec3(0.7, 0.5, 0.5);
uniform float clock = 20.0;
uniform float motion = 1.0;
uniform vec2 view_px = vec2(1280.0, 720.0);
uniform vec2 center_px = vec2(1024.0, 432.0);
uniform float rad_px = 533.0;

const float RIMK = 3.2;
const float BMAX = 1.01512;
const float GAIN[6] = float[6](1.1, 0.72, 0.43, 0.92, 0.76, 0.70);

float ss(float a, float b, float x) { return smoothstep(a, b, x); }
float key6(float e, float k[6]) {
	float x = clamp(e, 0.0, 4.9999);
	int i = int(floor(x));
	return mix(k[i], k[i + 1], x - float(i));
}
vec3 aces(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
vec3 h23(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yxx) * q.zyx);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec2 px = SCREEN_UV * view_px;
	vec2 p = vec2(px.x - center_px.x, center_px.y - px.y) / rad_px;
	float r = length(p);
	float ref = view_px.y / 720.0;   // one "reference pixel" of the 1280x720 design
	float e = epoch;
	float prim = 1.0 - ss(0.0, 0.85, e);
	float spc = ss(4.15, 5.0, e);
	float smog = ss(3.1, 4.0, e) * (1.0 - 0.65 * spc);
	float th = 1.7 + prim + smog * 0.5;   // round 4: a wider soft halo; the primordial and smog atmospheres are thicker
	vec3 col = vec3(0.0);
	float outside = ss(1.0 - 1.5 / rad_px, 1.0, r);
	if (r >= 1.0 - 1.5 / rad_px) {
		// stars: one jittered candidate per 88 reference-pixel cell, uneven brightness, none near the text column or the disc
		vec2 sp = px / ref;
		vec2 cell = floor(sp / 88.0);
		vec3 hh = h23(cell + 17.0);
		vec2 spos = (cell + 0.16 + 0.68 * hh.xy) * 88.0;
		bool keep = hh.z < 0.30
			&& !(spos.x < 452.0 && spos.y < 454.0) && !(spos.x < 546.0 && spos.y > 600.0)
			&& length((spos * ref - center_px) / rad_px) > 1.12;
		if (keep) {
			float b = pow(fract(hh.z * 91.7 + hh.x * 13.1), 3.5) * 0.7 + (hh.z < 0.012 ? 0.5 : 0.0);
			vec2 d = (sp - spos);
			col += vec3(0.95, 0.93, 0.88) * b * exp(-dot(d, d) * 1.1) * 0.9;
		}
		// the atmosphere: the baked single-scattering ring beyond the limb
		float bo = 1.0 + (r - 1.0) / th;
		if (bo < BMAX) {
			float bu = 1.0 - sqrt(max((BMAX - bo) / BMAX, 0.0));
			vec2 sxy = normalize(sun_dir.xy + vec2(1e-5));
			float tq = dot(p / max(r, 1e-4), sxy);
			float tqc = clamp(0.5 * tq + 0.5, 0.5 / 32.0, 1.0 - 0.5 / 32.0);
			float s0 = clamp(floor(e), 0.0, 5.0);
			vec4 at = texture(atmo_t, vec2(bu, (s0 + tqc) / 6.0));
			float ef = clamp(e - s0, 0.0, 1.0);
			if (ef > 0.001 && s0 < 4.5) {
				vec4 at2 = texture(atmo_t, vec2(bu, (s0 + 1.0 + tqc) / 6.0));
				at = mix(at, at2, ss(0.0, 1.0, ef));
			}
			vec3 ins = at.rgb * at.rgb * 6.0 * RIMK * key6(e, GAIN);
			ins *= mix(vec3(1.0), vec3(1.15, 0.85, 0.55), prim * 0.8 + smog * 0.5);
			col += ins * (1.0 + 0.6 * (th - 1.0)) * outside * ss(1.0, 1.0 + 0.4 / rad_px, r);
		}
	}
	if (r >= 1.0) {
		// round 4: a soft blue halo outside the disc, strongest towards the sun and fading round to the night side (a floor of 15 %)
		float dpx = (r - 1.0) * rad_px / ref;
		float side = 0.15 + 0.85 * ss(-0.7, 0.7, dot(p / max(r, 1e-4), normalize(sun_dir.xy + vec2(1e-5))));
		col += vec3(0.10, 0.24, 0.62) * 0.16 * exp(-dpx / (7.0 * th)) * side * (1.0 - 0.7 * prim) * key6(e, GAIN) / 0.9;
	}
	col = pow(aces(col), vec3(1.0 / 2.2));
	if (spc > 0.01) {
		// ring: 1.08 R, tilted, two lines (1.5 and 1 reference px), broken into segments, hidden behind the disc
		float cr = cos(0.20), sr = sin(0.20);
		vec2 d = vec2(cr * p.x - sr * p.y, sr * p.x + cr * p.y);
		vec2 q = vec2(d.x, d.y / 0.20);
		float k = length(q);
		vec2 gk = vec2(q.x / max(k, 1e-4), q.y / max(k, 1e-4) / 0.20);   // gradient of k (per disc radius)
		float dk = (k - 1.08) / max(length(gk), 1e-3) * rad_px / ref;   // distance to the ring in reference px
		float dk2 = (k - 1.0725) / max(length(gk), 1e-3) * rad_px / ref;
		float li = exp(-dk * dk / (2.0 * 0.75 * 0.75)) * 0.9 + exp(-dk2 * dk2 / (2.0 * 0.5 * 0.5)) * 0.55;
		float an = atan(q.y, q.x);
		li *= step(0.16, fract((an + clock * 0.02 * motion) * 9.55));
		float hid = (r < 1.0 && d.y > 0.0) ? 0.0 : 1.0;
		float lt = 0.25 + 0.75 * ss(-0.5, 0.5, dot(normalize(q), vec2(0.9, 0.4)));
		vec3 ringc = vec3(0.93, 0.90, 0.84) * li * lt * hid * spc * 0.8;
		// seven glints, one per 1/7 of the ring, periods 5 to 9 s, steady under reduced motion; only this pixel's sector is evaluated
		float sec = fract(an / TAU + 1.0) * 7.0;
		float id = floor(sec);
		float fi = id;
		float ga = (id + 0.5 + 0.26 * sin(clock * motion * (0.05 + 0.013 * fi) + fi * 2.1)) / 7.0 * TAU;
		vec2 z = vec2(cos(ga), sin(ga) * 0.20) * (1.08 + 0.002 * fi);
		z = vec2(cr * z.x + sr * z.y, -sr * z.x + cr * z.y);
		float behind = (dot(z, z) < 1.0 && sin(ga) > 0.0) ? 0.0 : 1.0;
		vec2 dd = (p - z) * rad_px / ref;
		float period = 5.0 + fi * 0.667;
		float pulse = mix(0.6, pow(0.5 + 0.5 * sin(clock * 6.2832 / period + fi * 1.9), 6.0), motion);
		ringc += vec3(1.0) * behind * spc * exp(-dot(dd, dd) * 0.5) * (0.25 + 0.75 * pulse);
		col += ringc;
	}
	ALBEDO = col;
}
