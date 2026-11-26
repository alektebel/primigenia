shader_type spatial;
#ifdef RENDERER_COMPATIBILITY
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
#else
render_mode cull_disabled, world_vertex_coords;
#endif
#define WORLD_LIT
#include "fl_look.gdshaderinc"
// Far trees: one camera-facing card per tree (turns around Y only), the silhouette and the shading drawn from a formula. Instance COLOR = crown
// colour, scale = (crown width, height, 1). The card fades in with the same dither as the LOD1 mesh fades out.
uniform int kind = 0;                        // 0 conifer, 1 broadleaf
uniform vec4 lod = vec4(280.0, 330.0, 100000.0, 100001.0);
varying float v_in;
varying float v_out;
varying vec3 wp;
varying vec3 v_wp0;
varying float v_seed;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin, CAMERA_POSITION_WORLD);
	v_in = smoothstep(lod.x, lod.y, d);
	v_out = 1.0 - smoothstep(lod.z, lod.w, d);
	float w = length(MODEL_MATRIX[0].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_cam.x, 0.0, to_cam.z) + vec3(1e-4, 0.0, 0.0)));
	vec3 p = origin + right * (UV.x - 0.5) * w + vec3(0.0, (1.0 - UV.y) * h, 0.0);   // world_vertex_coords: VERTEX is already world space, so the card is built from UV
	VERTEX = p;
	wp = p;
	v_wp0 = origin;
	v_seed = fract(origin.x * 0.137 + origin.z * 0.291);
}

void fragment() {
	float dth = dither(FRAGCOORD.xy);
	if (dth < 1.0 - v_in || dth >= v_out) {
		discard;
	}
	vec2 uv = UV;                 // x 0..1 across, y 0 top .. 1 bottom
	float x = (uv.x - 0.5) * 2.0;
	float y = 1.0 - uv.y;         // 0 base .. 1 top
	float edge_n = vnoise(vec2(uv.x * 9.0 + v_seed * 40.0, uv.y * 9.0)) - 0.5;
	float inside;
	float dome;
	if (kind == 0) {
		float half_w = clamp(1.0 - (y - 0.16) / 0.84, 0.0, 1.0);
		half_w = half_w * 0.95 * (0.88 + 0.26 * step(0.5, fract(y * 7.0 + v_seed)));
		inside = step(abs(x), half_w + edge_n * 0.12 * half_w) * step(0.12, y);
		inside = max(inside, step(abs(x), 0.06) * step(y, 0.2));
		dome = 0.5 + 0.5 * x * 0.0 + 0.4 * (1.0 - abs(x) / max(half_w, 0.05));
	} else {
		float cy = 0.7;
		vec2 q = vec2(x * 1.0, (y - cy) * 2.1);
		float r = length(q) + edge_n * 0.28;
		inside = step(r, 0.95) * step(0.28, y);
		inside = max(inside, step(abs(x), 0.055) * step(y, 0.4));
		dome = clamp(0.4 + 0.65 * (1.0 - r) + 0.3 * (y - cy) , 0.0, 1.2);
	}
	if (inside < 0.5) {
		discard;
	}
	vec3 base = COLOR.rgb;
	// sun side from the card orientation (the sun seen from the camera)
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - v_wp0);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_cam.x, 0.0, to_cam.z) + vec3(1e-4, 0.0, 0.0)));
	float side = dot(right, normalize(fl_sun_dir)) * x;
	float light = clamp(0.5 + 0.35 * side + 0.35 * (fl_sun_dir.y * 1.3), 0.25, 1.1);
	float tex = 0.78 + 0.4 * vnoise(vec2(uv.x * 14.0 + v_seed * 30.0, uv.y * 18.0));
	vec3 col = base * tex * light * mix(0.45, 1.15, clamp(dome, 0.0, 1.0));
	if (kind == 1 && y < 0.3) {
		col = vec3(0.07, 0.05, 0.035);
	}
	ALBEDO = FL_OUT(col, base * tex * mix(0.5, 1.1, clamp(dome, 0.0, 1.0)));
	ROUGHNESS = 1.0;
}
