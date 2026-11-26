shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, blend_mix, depth_draw_always;
#include "fl_look.gdshaderinc"
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	float f = vnoise(vec2(wp.x * 2.0, wp.z * 0.7 - fl_time * 1.3));
	vec3 c = mix(vec3(0.02, 0.07, 0.07), vec3(0.08, 0.16, 0.18), f);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float fres = pow(1.0 - clamp(v.y, 0.0, 1.0), 3.0);
	c += vec3(0.15, 0.22, 0.30) * fres;
	ALBEDO = lab_out(c, wp, CAMERA_POSITION_WORLD);
	ALPHA = 0.88;
}
