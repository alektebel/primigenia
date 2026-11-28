// PW-1 step 6: the carpet beyond the far quads (800-900 m and up). The terrain draws scalloped crown tops where its forest weight is high:
// albedo and normal only, no vertex move (I1 plan 2.3), in the three natural bands of style C (paint_foliage.gdshader, broadleaf row).
// HOOK, not wired yet: the terrain shaders are not changed by PW-1 (the owner kept the realistic ground, A189). When terrain_lit (I1-1/I1-2)
// is merged, include this file there and call forest_tops(world_xz, forest_weight, dist) for the albedo (rgb) and mix by .a; take the
// crown normal with forest_top_normal(). `forest_weight` is the terrain's canopy weight (veg R channel), `dist` the camera distance.
vec3 forest_top_srgb(vec3 c) { return pow(c, vec3(2.2)); }
vec2 forest_top_hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
// x: 0 centre .. 1 rim of the nearest crown, y: crown tone 0..1; z: a hash for hue jitter. Crowns of about 8 m.
vec3 forest_top_cell(vec2 xz) {
	vec2 g = xz / 8.0;
	vec2 i = floor(g);
	vec2 f = fract(g);
	float best = 8.0;
	float tone = 0.5;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = forest_top_hash(i + o);
			float d = length(o + h - f);
			if (d < best) { best = d; tone = fract(h.x * 7.31 + h.y * 3.17); }
		}
	}
	return vec3(clamp(best / 0.75, 0.0, 1.0), tone, 0.0);
}
vec4 forest_tops(vec2 xz, float forest_weight, float dist) {
	vec3 c = forest_top_cell(xz);
	vec3 mid = mix(forest_top_srgb(vec3(0.16, 0.30, 0.12)), forest_top_srgb(vec3(0.26, 0.38, 0.12)), c.y);
	vec3 lit = mid * 1.6;
	vec3 shade = forest_top_srgb(vec3(0.05, 0.14, 0.08));
	// three flat bands from the crown's own shape: lit centre, mid, shaded rim
	vec3 col = mix(mix(lit, mid, smoothstep(0.15, 0.30, c.x)), shade, smoothstep(0.62, 0.80, c.x));
	float haze = (1.0 - exp(-dist * 0.0008)) * 0.7;
	col = mix(col, vec3(0.29, 0.54, 0.62), haze);   // the lab's distance haze colour
	float a = smoothstep(0.35, 0.75, forest_weight) * smoothstep(750.0, 850.0, dist);
	return vec4(col, a);
}
// Crown normal for the terrain's lighting: a dome over each crown.
vec3 forest_top_normal(vec2 xz, vec3 ground_normal) {
	vec3 c = forest_top_cell(xz);
	float k = c.x;
	return normalize(ground_normal + vec3((fract(xz.x / 8.0) - 0.5) * k, 0.0, (fract(xz.y / 8.0) - 0.5) * k) * 1.2);
}
