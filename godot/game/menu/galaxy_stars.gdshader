shader_type spatial;
// One MultiMesh of 9,000 billboarded quads, additive, constant pixel size (spec s4). No sprite is over 6 px.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, skip_vertex_transform;
uniform vec2 view_px = vec2(1280.0, 720.0);
uniform float fade = 1.0;
varying vec4 col;
varying vec2 q;
void vertex() {
	vec4 c = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec4 clip = PROJECTION_MATRIX * c;
	float px = max(INSTANCE_CUSTOM.x, 0.5);
	clip.xy += VERTEX.xy * px * 2.0 / view_px * clip.w;
	POSITION = clip;
	col = COLOR * min(INSTANCE_CUSTOM.x, 1.0);
	q = VERTEX.xy * 2.0;
}
void fragment() {
	float a = exp(-dot(q, q) * 2.6);
	ALBEDO = col.rgb * a * fade;
	ALPHA = 1.0;
}
