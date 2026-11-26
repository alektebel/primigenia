shader_type spatial;
#ifdef RENDERER_COMPATIBILITY
render_mode ambient_light_disabled, specular_disabled, cull_disabled, world_vertex_coords;
#else
render_mode cull_disabled, world_vertex_coords;
#endif
#define WORLD_LIT
#include "fl_look.gdshaderinc"
// Grass tufts, flower spikes, daisies and ferns (one MultiMesh each). Per instance: COLOR = tint, CUSTOM.x = rank 0..1 (density thinning),
// CUSTOM.y = phase, CUSTOM.z = size jitter. Thinning and fades act on the instance scale, so nothing pops: a tuft shrinks to nothing.
uniform int kind = 0;                        // 0 grass, 1 flower spike, 2 daisy, 3 fern
uniform vec4 fade = vec4(30.0, 60.0, 0.0, 0.0);   // x,y: scale 1 -> 0 distance band (far end); z,w: scale 0 -> 1 band (far set fades IN)
uniform vec4 thin = vec4(12.0, 40.0, 0.35, 0.0);  // x,y: distance band where the kept share drops from 1 to z
uniform vec3 root_col : source_color = vec3(0.035, 0.07, 0.012);
uniform vec3 mid_col : source_color = vec3(0.20, 0.28, 0.035);
uniform vec3 tip_col : source_color = vec3(0.50, 0.50, 0.09);
uniform float wind = 1.0;
varying float v_h;
varying float v_a;
varying vec3 v_tint;
varying float v_wave;
varying float v_vis;
varying vec3 wp;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin, CAMERA_POSITION_WORLD);
	float rank = INSTANCE_CUSTOM.x;
	float share = mix(1.0, thin.z, smoothstep(thin.x, thin.y, d));
	float s = clamp((share - rank) * 5.0, 0.0, 1.0);
	s *= 1.0 - smoothstep(fade.x, fade.y, d);
	if (fade.w > fade.z) {
		s *= smoothstep(fade.z, fade.w, d);
	}
	vec3 p = origin + (VERTEX - origin) * s;
	float h = UV.y;
	float ph = INSTANCE_CUSTOM.y * 6.28;
	float gust = sin(origin.x * 0.11 + origin.z * 0.08 + fl_time * 1.4) * 0.5 + 0.5;
	float sway = sin(fl_time * 2.1 + origin.x * 0.7 + origin.z * 0.45 + ph) * 0.4 + 0.6 * gust;
	float bend = kind == 3 ? COLOR.a : h * h;
	float amp = (kind == 0 ? 0.16 : (kind == 3 ? 0.03 : 0.08)) * wind;
	// scale the sway by the instance height (the basis length)
	float sz = length(MODEL_MATRIX[1].xyz);
	p.x += sway * bend * amp * sz;
	p.z += sway * bend * amp * sz * 0.4;
	VERTEX = p;
	wp = p;
	v_h = h;
	v_a = COLOR.a;
	v_tint = vec3(1.0);
	v_wave = vnoise(origin.xz * 0.07 + vec2(fl_time * 0.55, fl_time * 0.3)) * 2.0 - 1.0;
	v_vis = s;
	if (s < 0.01) {
		VERTEX = vec3(0.0, -9999.0, 0.0);
	}
}

void fragment() {
	vec3 inst = COLOR.rgb;     // multimesh instance colour
	vec3 c;
	if (kind == 0) {
		c = mix(root_col, mid_col, smoothstep(0.0, 0.45, v_h));
		c = mix(c, tip_col, smoothstep(0.35, 1.0, v_h));
		c *= inst * (1.0 + v_wave * 0.16);
	} else if (kind == 3) {
		c = mix(vec3(0.03, 0.09, 0.02), vec3(0.14, 0.28, 0.05), v_h) * inst;
	} else {
		if (v_a < 0.5) {
			c = mix(vec3(0.03, 0.09, 0.015), vec3(0.14, 0.27, 0.04), v_h);   // stem and leaves
		} else if (v_a > 1.5) {
			c = vec3(0.85, 0.55, 0.03);                                       // daisy centre
		} else {
			c = kind == 1 ? inst * (0.85 + 0.35 * smoothstep(0.55, 1.0, v_h)) : inst;
		}
	}
	vec3 base_c = c;
	// sun: grass is lit from above with a translucent backlight
	vec3 vdir = normalize(wp - CAMERA_POSITION_WORLD);
	float back = pow(max(dot(vdir, fl_sun_dir), 0.0), 3.0);
	float up = 0.62 + 0.38 * clamp(fl_sun_dir.y * 1.4, 0.0, 1.0);
	c *= up;
	c += vec3(0.16, 0.19, 0.03) * back * v_h * v_h * (kind == 0 ? 1.0 : 0.3);
	ALBEDO = FL_OUT(c, base_c);
	ROUGHNESS = 0.8;
	BACKLIGHT = base_c * 0.35;
}
