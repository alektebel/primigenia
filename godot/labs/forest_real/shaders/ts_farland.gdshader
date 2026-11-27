shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform bool natural = false;
uniform vec3 sky_haze = vec3(0.30,0.53,0.62);
// Terrain beyond the 1 km square, seen from the air: vertex colour (forest / rock by slope and altitude) times a procedural canopy:
// crown-sized blobs at two scales with hue jitter and the odd red/brown crown, stand-height variation (tall and young stands), clearings,
// and a relief of crowns (vertex displacement + normal) that fades out with distance so it never moires. Round 2 (A171: the far land read as a flat mat).
varying vec3 v_wpos;
varying vec3 v_col;
varying float v_forest;
float h12(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}
float crowns(vec2 p) {
	float stand = vn(p * 0.012 + 3.0);                       // stand height class: young (low) to old (tall), ~80 m patches
	float big = vn(p * 0.07) * 0.6 + vn(p * 0.19) * 0.4;     // 14 m and 5 m crowns
	return mix(0.35, 1.0, stand) * big;
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wpos = w;
	v_col = COLOR.rgb;
	v_forest = step(COLOR.r * 1.3, COLOR.g);
	float d = length(w - CAMERA_POSITION_WORLD);
	float k = (1.0 - smoothstep(600.0, 2600.0, d)) * v_forest;
	float clearing = smoothstep(0.64, 0.72, vn(w.xz * 0.018 + 7.0));
	VERTEX.y += (crowns(w.xz) - 0.3) * 5.0 * k * (1.0 - clearing);
}
void fragment() {
	float d = length(v_wpos - CAMERA_POSITION_WORLD);
	float k = 1.0 - smoothstep(500.0, 3500.0, d);
	vec2 p = v_wpos.xz;
	float cr = crowns(p);
	vec2 cell = floor(p * 0.09);
	float r = h12(cell);
	vec3 hue = vec3(1.0);
	if (r < 0.06) { hue = vec3(2.2, 0.9, 0.5); }
	else if (r < 0.2) { hue = vec3(1.35, 1.2, 0.6); }
	else { hue = vec3(0.85 + r * 0.3, 1.0, 0.8 + r * 0.2); }
	// clearings: lighter meadow green, no crown shading
	float clearing = smoothstep(0.64, 0.72, vn(p * 0.018 + 7.0)) * v_forest;
	float shade = mix(1.0, 0.2 + 1.6 * cr, k);
	vec3 forest = v_col * mix(vec3(1.0), hue, k * v_forest) * shade;
	vec3 meadow = vec3(0.24, 0.34, 0.11) * (0.8 + 0.4 * vn(p * 0.05));
	vec3 col = mix(forest, meadow, clearing);
	vec3 painted = mix(vec3(0.12,0.35,0.26), vec3(0.38,0.57,0.23),cr);
	col = mix(col,painted, v_forest * (natural ? 0.25 : 0.85));
	float haze = 1.0-exp(-d*0.00065);
	ALBEDO = mix(col,sky_haze,haze*0.85);
	EMISSION = ALBEDO * vec3(0.08,0.16,0.20);
	ROUGHNESS = 0.95;
	// crown relief in the normal, fading with distance
	float e = 1.5;
	vec2 g = vec2(crowns(p + vec2(e, 0.0)) - cr, crowns(p + vec2(0.0, e)) - cr);
	vec3 nw = normalize(vec3(-g.x * 3.0, 1.0, -g.y * 3.0));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(nw, 0.0)).xyz, k * v_forest * (1.0 - clearing) * 0.8));
}

// Soft three-band wrap light (far land keeps the albedo-based version).
void light() {
 float wrap = dot(NORMAL,LIGHT) * 0.5 + 0.5;
 float band = 0.30 + smoothstep(0.40,0.48,wrap)*0.30 + smoothstep(0.70,0.78,wrap)*0.40;
 vec3 tint = mix(vec3(0.25,0.65,0.72),vec3(1.10,1.08,0.62),band);
 float rim = pow(1.0-max(dot(NORMAL,VIEW),0.0),4.0)*max(dot(-LIGHT,VIEW),0.0)*0.22;
 DIFFUSE_LIGHT += ALBEDO * (tint * band + vec3(1.0,0.73,0.25)*rim) * LIGHT_COLOR * ATTENUATION / PI;
}
