shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
// Painted props for style B: rock grey / wood brown, three flat values, soft crown-free normals from the mesh.
uniform bool wood = false;
uniform float ts_exposure = 1.0;
uniform float shadow_amount = 0.6;
uniform float band1 = 0.44;
uniform float band2 = 0.80;
uniform float band_soft = 0.05;
varying vec3 c_lit;
varying vec3 c_mid;
varying vec3 c_shade;
vec3 srgb(vec3 c) { return pow(c, vec3(2.2)); }
void fragment() {
 if (!FRONT_FACING) { NORMAL = -NORMAL; }
 vec3 mid = wood ? srgb(vec3(0.36,0.25,0.20)) : srgb(vec3(0.72,0.69,0.65));
 c_lit = mid * vec3(1.18,1.12,1.0);
 c_mid = mid;
 c_shade = mid * vec3(0.52,0.58,0.72);
 ALBEDO = vec3(1.0);
 ROUGHNESS = 1.0;
}
#include "ts_lighting.gdshaderinc"
