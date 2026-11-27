shader_type spatial;
render_mode unshaded;
// PW-1 step 0: probes the spatial fog() function and its FOG output (RGBA).
void fragment() { ALBEDO = vec3(0.5); }
void fog() { FOG = vec4(1.0, 0.0, 0.0, 0.5); }
