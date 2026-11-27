// Terrain3D adapter; all material math lives in the portable include.
#include "res://shaders/bl_strata.gdshaderinc"
uniform vec2 bl_origin;
uniform sampler2D bl_rules : filter_linear, repeat_disable;
uniform sampler2D bl_strata : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_talus : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_sand : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_dry_soil : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_gravel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_rock_nr : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_sand_nr : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D bl_clay_nr : hint_normal, filter_linear_mipmap_anisotropic;
void fragment() {
 vec2 uv=UV;
 vec3 p=v_vertex+vec3(bl_origin.x,0,bl_origin.y), n=normalize(v_normal);
 vec4 rules=texture(bl_rules,(v_vertex.xz+512.)/1025.);
 float face=1.-smoothstep(.63,.766,n.y);
 vec4 rock=vec4(.5),talus=vec4(.5),sand=vec4(.5),clay=vec4(.5),gravel=vec4(.5);
 if(face>.001) rock=bl_tri(bl_strata,p,n,.4);
 if(face<.999) {
  clay=bl_detile(bl_dry_soil,p.xz*.2);
  if(rules.r>.001) talus=bl_detile(bl_talus,p.xz*.8);
  if(rules.g>.001) { sand=bl_detile(bl_sand,p.xz*.8); gravel=bl_detile(bl_gravel,p.xz*.8); }
 }
 bl_surface(p,n,rules,rock,talus,sand,clay,gravel,ALBEDO,ROUGHNESS);
 vec4 nr=bl_detile(bl_clay_nr,p.xz*.2);
 if(rules.g>.5) nr=bl_detile(bl_sand_nr,p.xz*.8);
 // Tangent frame follows the sampled cliff projection, so the detail does not stretch vertically.
 if(face>.5) {
  vec2 uv=abs(n.x)>abs(n.z)?p.zy:p.xy;
  nr=bl_detile(bl_rock_nr,uv*.4);
  vec3 axis=abs(n.x)>abs(n.z)?vec3(0,0,1):vec3(1,0,0);
  TANGENT=normalize((VIEW_MATRIX*vec4(axis,0)).xyz);
  BINORMAL=normalize((VIEW_MATRIX*vec4(0,1,0,0)).xyz);
 }
 NORMAL_MAP=vec3(nr.r,1.-nr.g,nr.b);
 NORMAL_MAP_DEPTH=.65;
 SPECULAR=.22;
 AO=mix(1.,.82,rules.r);
 AO_LIGHT_AFFECT=.4;
}
