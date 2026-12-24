shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// The worn ground round a nest: earth that comes through the turf in ragged tongues. COLOR.a is how worn it is, noise breaks the edge.
#include "res://game/shaders/screen_colour.gdshaderinc"
#include "res://game/shaders/nest_night.gdshaderinc"
global uniform vec3 ambient_color;
uniform sampler2DArray atlas : filter_linear_mipmap, repeat_enable;
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 a = texture(atlas, vec3(wp / 0.85, 5.0)).rgb;
	vec3 b = texture(atlas, vec3(wp / 4.3 + 0.37, 5.0)).rgb;
	float n = dot(a, vec3(0.33)) * 0.45 + dot(b, vec3(0.33)) * 0.55;
	a = a * a;
	float lum = dot(a, vec3(0.3, 0.6, 0.1));
	vec3 pigment = COLOR.rgb * clamp(0.45 + lum * 3.0, 0.45, 1.7);
	ALPHA = smoothstep(0.32, 0.62, COLOR.a * 1.15 + (n - 0.42) * 1.1 * (1.0 - COLOR.a)) * min(1.0, COLOR.a * 6.0);
	ALBEDO = pow(pigment, vec3(0.64));
	ROUGHNESS = 0.96;
	SPECULAR = 0.08;
	EMISSION = ALBEDO * mix(vec3(dot(ambient_color, vec3(0.2126, 0.7152, 0.0722))), ambient_color, 0.5) * 24.0 + night_lift(ALBEDO);
	ALBEDO = from_screen(ALBEDO);
	EMISSION = from_screen(EMISSION);
}
