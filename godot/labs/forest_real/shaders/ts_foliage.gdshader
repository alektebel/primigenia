shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "fr_common.gdshaderinc"
#include "ts_bark.gdshaderinc"
#include "ts_carpet.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_normal : filter_linear_mipmap, repeat_enable;
uniform bool natural = false;
uniform bool pine = false;
uniform float thin = 0.0;   // 1: the reel's mix (meadow clearings, groups, scattered singles); A never sets it
uniform float ts_exposure = 1.0;
uniform float shadow_amount = 0.0;
uniform float band1 = 0.44;
uniform float band2 = 0.82;
uniform float band_soft = 0.025;
uniform float rim_dark = 0.40;
uniform float ts_sat = 1.2;
varying float dist;
varying float kind;
varying float jitter;
varying vec3 c_lit;
varying vec3 c_mid;
varying vec3 c_shade;
vec3 srgb(vec3 c) { return pow(c, vec3(2.2)); }
void vertex() {
 dist = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
 kind = UV2.y;
 jitter = INSTANCE_CUSTOM.a;
 if (thin > 0.5) {
  vec2 wp = MODEL_MATRIX[3].xz;
  float clear = ts_vn(wp * 0.010 + 4.0) * 0.65 + ts_vn(wp * 0.027 + 1.0) * 0.35;
  float cellh = fr_hash12(floor(wp / 20.0) + 9.0);
  float inst = fr_hash12(wp * 1.7);
  bool keep = clear > 0.34 ? (cellh < 0.78 ? inst < 0.95 : inst < 0.25) : inst < 0.05;
  if (!keep) { VERTEX = vec3(0.0); }
 }
 VERTEX.xz += wind_dir * fr_wind(MODEL_MATRIX[3].xyz, TIME) * 0.003 * VERTEX.y * VERTEX.y;
}
void fragment() {
 if (!FRONT_FACING) { NORMAL = -NORMAL; }
 if (fr_ign(FRAGCOORD.xy) >= fr_lod_vis(dist)) { discard; }
 bool card = (kind < -1.5 || (kind > -0.5 && kind < 0.5));
 if (card && texture(leaf_tex,UV).a < (pine ? 0.38 : 0.5)) { discard; }
 bool bark = kind > 0.5 || (kind < -1.5 && texture(leaf_tex,UV).r < 0.5);
 vec3 mid; vec3 lit; vec3 shade;
 if (bark) {
  mid = natural ? texture(bark_tex,UV).rgb : ts_bark(UV);
  lit = mid * vec3(1.45,1.15,0.85);
  shade = mid * vec3(0.55,0.5,0.62);
 } else if (pine) {
  mid = mix(srgb(vec3(0.13,0.38,0.30)), srgb(vec3(0.18,0.45,0.32)), jitter);
  lit = srgb(vec3(0.34,0.62,0.38));
  shade = srgb(vec3(0.07,0.27,0.28));
  if (natural) { mid = srgb(vec3(0.10,0.22,0.14)); lit = srgb(vec3(0.30,0.40,0.18)); shade = srgb(vec3(0.04,0.11,0.09)); }
 } else {
  mid = mix(srgb(vec3(0.22,0.57,0.38)), srgb(vec3(0.32,0.66,0.36)), jitter);
  lit = mix(srgb(vec3(0.48,0.80,0.50)), srgb(vec3(0.62,0.88,0.44)), jitter);
  shade = mix(srgb(vec3(0.07,0.30,0.30)), srgb(vec3(0.10,0.35,0.29)), jitter);
  if (natural) { mid = mix(srgb(vec3(0.16,0.30,0.12)), srgb(vec3(0.26,0.38,0.12)), jitter); lit = mid * 1.6; shade = srgb(vec3(0.05,0.14,0.08)); }
 }
 if (!bark) {
  // slightly darker band just inside the outline (soft crown normal turns away from the eye)
  vec3 n = normalize(NORMAL);
  float fres = 1.0 - abs(dot(n, normalize(VIEW)));
  float rim = smoothstep(0.50, 0.92, fres) * rim_dark;
  mid *= 1.0 - rim; lit *= 1.0 - rim; shade *= 1.0 - rim * 0.7;
 }
 float haze = (1.0-exp(-dist*0.0008)) * 0.7;
 vec3 hz = vec3(0.50,0.70,0.88);
 float lum = dot(mid, vec3(0.3,0.59,0.11));
 if (!bark) { mid = mix(vec3(lum), mid, ts_sat); lit = mix(vec3(dot(lit, vec3(0.3,0.59,0.11))), lit, ts_sat); shade = mix(vec3(dot(shade, vec3(0.3,0.59,0.11))), shade, ts_sat); }
 c_mid = mix(mid, hz, haze);
 c_lit = mix(lit, hz, haze);
 c_shade = mix(shade, hz * 0.8, haze);
 ALBEDO = vec3(1.0);
 ROUGHNESS = 1.0;
}
#include "ts_lighting.gdshaderinc"
