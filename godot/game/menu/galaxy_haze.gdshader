shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled;
uniform sampler2D haze_t : filter_linear_mipmap, repeat_disable;
uniform float fade = 1.0;
void fragment() {
	ALBEDO = texture(haze_t, UV).rgb * fade;
	ALPHA = 1.0;
}
