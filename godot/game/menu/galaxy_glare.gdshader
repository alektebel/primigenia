shader_type canvas_item;
render_mode blend_add;
// The one warm star of the opening: a hard core, a soft halo and a faint cross. Additive, no outline, no box.
uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.82, 1.0);
uniform float amount = 1.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float core = exp(-r * r * 60.0);
	float halo = 0.75 * exp(-r * 4.5);
	float cross = 0.55 * (exp(-abs(q.y) * 70.0) * exp(-abs(q.x) * 2.2) + exp(-abs(q.x) * 70.0) * exp(-abs(q.y) * 2.2));
	float edge = 1.0 - smoothstep(0.85, 1.0, r);
	COLOR = vec4(tint.rgb * (core + halo + cross) * edge * amount, 1.0);
}
