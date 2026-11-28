shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// PW-1 step 0: a custom light() with ATTENUATION (shadow term) and no engine ambient.
void fragment() { ALBEDO = vec3(1.0); }
void light() {
	float x = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	x *= smoothstep(0.35, 0.65, ATTENUATION);
	DIFFUSE_LIGHT += mix(vec3(0.1, 0.2, 0.3), vec3(1.0, 0.8, 0.4), smoothstep(0.45, 0.55, x)) * LIGHT_COLOR / 3.14159;
}
