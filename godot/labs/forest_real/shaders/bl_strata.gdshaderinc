// WL-B1 portable functions. World metres, no Terrain3D identifiers.
// Generator cap/bedding constants from game/shaders/rock.gdshaderinc.
float bl_hash(vec2 p) {
 vec3 q = fract(vec3(p.xyx) * .1031);
 q += dot(q, q.yzx + 33.33);
 return fract((q.x + q.y) * q.z);
}
float bl_noise(vec2 p) {
 vec2 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(bl_hash(i),bl_hash(i+vec2(1,0)),f.x),mix(bl_hash(i+vec2(0,1)),bl_hash(i+vec2(1)),f.x),f.y);
}
float bl_cap(vec3 p) {
 float t=fract((p.y+.025*p.x-.018*p.z+10.*bl_noise(p.xz/400.))/47.);
 return smoothstep(.10,.14,t)*(1.-smoothstep(.60,.64,t))*smoothstep(342.,375.,p.y);
}
vec3 bl_bands(vec3 p, float plate) {
 float thick=mix(.82,1.18,bl_noise(p.xz/67.));
 float b=(p.y+.025*p.x-.018*p.z+2.5*(plate-.5)*thick)/(7.3*thick)+.5*(bl_noise(p.xz/263.)-.5);
 float band=fract(b);
 vec3 c=mix(vec3(.52,.28,.14),vec3(.74,.51,.28),smoothstep(.10,.22,band));
 c=mix(c,vec3(.83,.72,.51),smoothstep(.48,.52,band)*(1.-smoothstep(.62,.68,band)));
 c=mix(c,vec3(.39,.32,.34),smoothstep(.84,.88,band));
 float cap=bl_cap(p);
 c=mix(c,vec3(.53,.39,.27),cap*.3);
 float under=bl_cap(p+vec3(0,2.2,0))*(1.-cap);
 return mix(c,vec3(.88,.74,.53),under*.65);
}
// Stable rotated/offset cells blend across their boundaries. Two scales further break repeats.
vec4 bl_detile(sampler2D tex, vec2 uv) {
 vec2 cell=floor(uv/3.),f=fract(uv/3.); f=smoothstep(vec2(.15),vec2(.85),f);
 vec2 a=vec2(bl_hash(cell),bl_hash(cell+11.))*17.;
 vec2 b=vec2(bl_hash(cell+vec2(1,0)),bl_hash(cell+vec2(1,0)+11.))*17.;
 vec2 c=vec2(bl_hash(cell+vec2(0,1)),bl_hash(cell+vec2(0,1)+11.))*17.;
 vec2 d=vec2(bl_hash(cell+vec2(1)),bl_hash(cell+vec2(1)+11.))*17.;
 return mix(mix(texture(tex,uv+a),texture(tex,uv+b),f.x),mix(texture(tex,uv+c),texture(tex,uv+d),f.x),f.y);
}
vec4 bl_tri(sampler2D tex,vec3 p,vec3 n,float scale) {
 vec3 w=pow(abs(n),vec3(5.)); w/=max(dot(w,vec3(1)),.001);
 return bl_detile(tex,p.zy*scale)*w.x+bl_detile(tex,p.xz*scale)*w.y+bl_detile(tex,p.xy*scale)*w.z;
}
void bl_surface(vec3 p,vec3 n,vec4 rules,vec4 rock,vec4 talus,vec4 sand,vec4 clay,vec4 gravel,out vec3 albedo,out float roughness) {
 float face=(1.-smoothstep(.63,.766,n.y)); // faces steeper than 40 degrees
 vec3 stone=bl_bands(p,rock.a)*mix(.7,1.3,dot(rock.rgb,vec3(.333)));
 float runoff=mix(.4,1.,rules.a);
 float streak=smoothstep(.47,.72,bl_noise(vec2(p.x*.34+p.z*.29,p.y*.014)));
 streak*=smoothstep(.2,.5,bl_noise(vec2(p.x*.9-p.z*.7,p.y*.055)));
 float varnish=streak*runoff*(.45+.55*smoothstep(342.,400.,p.y))*(1.-bl_cap(p));
 stone=mix(stone,vec3(.15,.105,.085),varnish*.68);
 vec3 ground=clay.rgb*vec3(1.06,.93,.73);
 ground=mix(ground,talus.rgb*vec3(1.13,.88,.62),rules.r);
 ground=mix(ground,mix(sand.rgb*vec3(1.05,.92,.74),gravel.rgb*.86,.28),rules.g);
 float macro=bl_noise(p.xz/53.);
 albedo=mix(ground,stone,face)*mix(.88,1.1,macro);
 // Pale lichen flecks on high flat tundra tops, starting coverage 12%.
 float lichen=smoothstep(.73,.83,bl_noise(p.xz*1.7))*smoothstep(440.,485.,p.y)*smoothstep(.9,.98,n.y);
 albedo=mix(albedo,vec3(.55,.54,.35),lichen*.35);
 roughness=mix(.94,.78,face)-varnish*.10*face;
}
