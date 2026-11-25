extends RefCounted
## GLSL shared by the bake passes (canvas_item shaders rendered once on software GL).
## Hash noise copied from the approved demo (start-page-demo-2026-11-25.html) so the continents are the approved ones.

const GLSL := """
const float TAU2 = 6.28318530718;
float h1(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec3 h3(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.xxy+p.yxx)*p.zyx);}
float no(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
return mix(mix(mix(h1(i),h1(i+vec3(1,0,0)),f.x),mix(h1(i+vec3(0,1,0)),h1(i+vec3(1,1,0)),f.x),f.y),mix(mix(h1(i+vec3(0,0,1)),h1(i+vec3(1,0,1)),f.x),mix(h1(i+vec3(0,1,1)),h1(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fb(vec3 p){float s=0.,a=.5;for(int i=0;i<5;i++){s+=a*no(p);p=p*2.03+vec3(7.1,3.3,1.7);a*=.5;}return s;}
float f3(vec3 p){return .5*no(p)+.3*no(p*2.1+5.)+.2*no(p*4.3+9.);}
float land(vec3 n){vec3 p=n*1.75+vec3(4.2,1.3,8.6);return fb(p+.55*(vec3(no(p*1.3+3.),no(p*1.3+17.),no(p*1.3+29.))-.5))+.02;}
float pts(vec3 p,float keep,float size){vec3 b=floor(p-.5);float s=0.;for(int i=0;i<8;i++){vec3 o=vec3(mod(float(i),2.),mod(floor(float(i)/2.),2.),floor(float(i)/4.)),c=b+o,r=h3(c);if(r.x<keep){vec3 d=p-(c+.2+.6*r.yzx);s+=(.5+.5*r.z)*exp(-dot(d,d)*size);}}return s;}
float ss(float a,float b,float x){return smoothstep(a,b,x);}
float h2(vec2 p){p=fract(p*vec2(.1031,.1030));p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.x);}
float pn(vec2 p,float per){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);vec2 i0=mod(i,per),i1=mod(i+1.,per);
return mix(mix(h2(i0),h2(vec2(i1.x,i0.y)),f.x),mix(h2(vec2(i0.x,i1.y)),h2(i1),f.x),f.y);}
float pfb(vec2 uv,float per0){float s=0.,a=.5,n=0.;for(int i=0;i<5;i++){float per=per0*exp2(float(i));s+=a*pn(uv*per+float(i)*13.7,per);n+=a;a*=.52;}return s/n;}
float pfb3(vec2 uv,float per0){float s=0.,a=.5,n=0.;for(int i=0;i<3;i++){float per=per0*exp2(float(i));s+=a*pn(uv*per+float(i)*7.3,per);n+=a;a*=.5;}return s/n;}
float fz(vec3 p){return (fb(p)-.5)*3.6;}   // fb recentred and scaled to about +-1 (std 0.45)
float nz(vec3 p){return (no(p)-.5)*2.;}
vec3 dirof(vec2 uv){float lon=(uv.x-.5)*TAU2,lat=(.5-uv.y)*3.14159265359;return vec3(cos(lat)*sin(lon),sin(lat),cos(lat)*cos(lon));}
"""
