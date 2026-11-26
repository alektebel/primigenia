shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
// Stream surface: shallow clear water, scrolling ripple normals, edge fade. No depth-texture dependence (works in Compatibility too).
uniform vec3 shallow : source_color = vec3(0.16, 0.30, 0.28);
uniform vec3 deep : source_color = vec3(0.05, 0.12, 0.14);
uniform float flow_speed = 0.9;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float ripple(vec2 uv, float t) {
	return vnoise(uv * vec2(6.0, 1.2) + vec2(0.0, -t)) * 0.6 + vnoise(uv * vec2(14.0, 3.0) + vec2(3.0, -t * 1.7)) * 0.4;
}
void fragment() {
	vec2 uv = vec2(UV.x * 3.0, UV.y * 0.35);
	float t = TIME * flow_speed;
	float e = 0.02;
	float c = ripple(uv, t);
	float dx = ripple(uv + vec2(e, 0.0), t) - c;
	float dz = ripple(uv + vec2(0.0, e), t) - c;
	NORMAL_MAP = normalize(vec3(-dx * 4.0, -dz * 4.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float centre = smoothstep(0.0, 0.7, edge);
	ALBEDO = mix(shallow, deep, centre * 0.8);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = clamp(smoothstep(0.0, 0.35, edge) * 0.82, 0.0, 1.0);
}
