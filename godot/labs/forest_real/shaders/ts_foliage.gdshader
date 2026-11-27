shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "fr_common.gdshaderinc"
#include "ts_bark.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_normal : filter_linear_mipmap, repeat_enable;
uniform bool natural = false;
uniform bool pine = false;
varying float dist;
varying float kind;
varying float jitter;
void vertex() {
 dist = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
 kind = UV2.y;
 jitter = INSTANCE_CUSTOM.a;
 VERTEX.xz += wind_dir * fr_wind(MODEL_MATRIX[3].xyz, TIME) * 0.003 * VERTEX.y * VERTEX.y;
}
void fragment() {
 if (fr_ign(FRAGCOORD.xy) >= fr_lod_vis(dist)) { discard; }
 if ((kind < -1.5 || (kind > -0.5 && kind < 0.5)) && texture(leaf_tex,UV).a < 0.5) { discard; }
 vec3 green = mix(vec3(0.21,0.53,0.25),vec3(0.42,0.68,0.19),jitter);
 if (pine) { green *= vec3(0.82,0.94,0.89); }
 if (natural) { green = mix(vec3(0.12,0.22,0.08),vec3(0.29,0.39,0.14),jitter); }
 bool bark = kind > 0.5 || (kind < -1.5 && texture(leaf_tex,UV).r < 0.5);
 ALBEDO = bark ? (natural ? texture(bark_tex,UV).rgb : ts_bark(UV)) : green;
 if (natural && kind > 0.5) {
  vec3 nm = texture(bark_normal,UV).rgb * 2.0 - 1.0;
  vec3 up = normalize((VIEW_MATRIX * vec4(0.0,1.0,0.0,0.0)).xyz);
  vec3 tangent = normalize(cross(NORMAL,up)+vec3(0.0001));
  NORMAL = normalize(tangent * nm.x - cross(tangent,NORMAL) * nm.y + NORMAL * nm.z);
 }
 float haze = (1.0-exp(-dist*0.0008));
 ALBEDO = mix(ALBEDO,vec3(0.29,0.54,0.62),haze * 0.7);
 EMISSION = ALBEDO * (bark ? vec3(0.08) : vec3(0.08,0.20,0.23));
 ROUGHNESS = 0.95;
}
#include "ts_lighting.gdshaderinc"
