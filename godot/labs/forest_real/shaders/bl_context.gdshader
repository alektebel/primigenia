shader_type spatial;
#include "bl_strata.gdshaderinc"
uniform vec2 world_origin;
uniform sampler2D rock_tex : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D clay_tex : source_color,filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 wn;
void vertex() {
 wp=VERTEX+vec3(world_origin.x,0,world_origin.y);
 wn=NORMAL;
}
void fragment() {
 vec3 n=normalize(wn);
 float face=1.-smoothstep(.63,.766,n.y);
 vec4 rock=vec4(.5),clay=vec4(.5);
 if(face>.001) rock=bl_tri(rock_tex,wp,n,.4);
 if(face<.999) clay=bl_detile(clay_tex,wp.xz*.2);
 bl_surface(wp,n,vec4(0),rock,vec4(.5),vec4(.5),clay,vec4(.5),ALBEDO,ROUGHNESS);
 SPECULAR=.15;
}
