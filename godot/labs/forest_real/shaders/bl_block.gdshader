shader_type spatial;
#include "bl_strata.gdshaderinc"
uniform sampler2D rock_tex : source_color,filter_linear_mipmap_anisotropic;
uniform vec2 world_origin;
uniform float fade_start=180.;
uniform float fade_end=230.;
varying vec3 wp;
varying vec3 wn;
varying vec3 tint;
varying float ao;
void vertex() {
 float distance=length(MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD);
 float fade=1.-smoothstep(fade_start,fade_end,distance);
 ao=smoothstep(-.1,.2,VERTEX.y);
 VERTEX*=fade;
 wp=(MODEL_MATRIX*vec4(VERTEX,1)).xyz+vec3(world_origin.x,0,world_origin.y);
 wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 tint=max(INSTANCE_CUSTOM.rgb,vec3(.75));
}
void fragment() {
 vec4 tex=bl_tri(rock_tex,wp,wn,.4);
 ALBEDO=bl_bands(wp,tex.a)*mix(.7,1.2,dot(tex.rgb,vec3(.333)))*tint*mix(.6,1.,ao);
 ROUGHNESS=.9;
 SPECULAR=.15;
}
