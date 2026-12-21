shader_type spatial;
render_mode cull_back;
// Inner surface of an ear (oreja.gd): the animal's own skin, lighter and warmer, with a dark recess where the ear opens.
// CUSTOM0.w is the depth of each vertex, set by the ear build: 0 open pale skin, about .4 the shaded cup, 1 the opening and the
// tuft (nearly black). The three colours are made from the creature's palette in oreja.gd (never a foreign colour).
// Thin cartilage lets light through: a warm backlight that is strongest at the rim of the blade (low depth).
uniform vec3 col_pale : source_color = vec3(0.86, 0.62, 0.56);
uniform vec3 col_mid : source_color = vec3(0.62, 0.38, 0.34);
uniform vec3 col_deep : source_color = vec3(0.10, 0.06, 0.06);
uniform float glow = 0.22;                // translucency strength
uniform float roughness = 0.62;
global uniform float moon_k;             // 0 day .. 1 night (day_night.gd)
varying float vDepth;
varying vec3 vRp;

float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(mix(h3(i),h3(i+vec3(1.,0.,0.)),f.x),mix(h3(i+vec3(0.,1.,0.)),h3(i+vec3(1.,1.,0.)),f.x),f.y),mix(mix(h3(i+vec3(0.,0.,1.)),h3(i+vec3(1.,0.,1.)),f.x),mix(h3(i+vec3(0.,1.,1.)),h3(i+vec3(1.,1.,1.)),f.x),f.y),f.z);}

void vertex() {
	vDepth = CUSTOM0.w;
	vRp = CUSTOM0.xyz;
}

void fragment() {
	float d = clamp(vDepth, 0.0, 1.0);
	float fine = n3(vRp * 220.0);
	vec3 col = mix(col_pale, col_mid, smoothstep(0.05, 0.55, d));
	col = mix(col, col_deep, smoothstep(0.55, 0.95, d));
	col *= 0.93 + 0.14 * fine;
	ALBEDO = col;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	// light through the thin blade
	BACKLIGHT = col * glow * (1.0 - smoothstep(0.0, 0.7, d));
	EMISSION = col * moon_k * 0.35;
}
