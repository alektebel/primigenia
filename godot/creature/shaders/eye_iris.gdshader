shader_type spatial;
render_mode cull_back;
// Iris with radial fibres, a collarette, a dark limbal ring and a pupil whose shape follows the way of life of the
// animal (round, vertical slit for ambush / night hunters, horizontal bar for grazers). UV = disc coordinates of the
// iris mesh in [-1, 1] (CreatureGeo.compute_disc), with +Y the up of the part.
uniform vec3 col_in : source_color = vec3(0.78, 0.5, 0.1);
uniform vec3 col_out : source_color = vec3(0.45, 0.26, 0.05);
uniform float pupil_kind = 0.0;      // 0 round, 1 slit, 2 bar, 3 cuttlefish W
uniform vec2 pupil_axes = vec2(.36); // semi-axes in iris radii
uniform float seed = 0.0;

varying vec2 vD;

float h2(vec2 p){p=fract(p*vec2(.1031,.1030)+seed*.37);p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.x);}
float n2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(h2(i),h2(i+vec2(1.,0.)),f.x),mix(h2(i+vec2(0.,1.)),h2(i+vec2(1.,1.)),f.x),f.y);}

void vertex() {
	vD = UV;
}

void fragment() {
	vec2 p = vD;
	float r = length(p);
	float a = atan(p.y, p.x);
	float fib = n2(vec2(a * 12.0, r * 2.5)) * .6 + n2(vec2(a * 39.0, r * 6.0)) * .4;
	vec3 col = mix(col_in, col_out, smoothstep(.18, .95, r));
	col *= .62 + .64 * fib;
	float band = (r - .47) * 13.0;
	col += col_in * .31 * exp(-band * band);
	col *= mix(1.0, .13, smoothstep(.78, .98, r));
	col = mix(col, vec3(.32, .27, .19), smoothstep(1.0, 1.08, r));
	if (pupil_kind > 2.5) p.y -= .13 * cos(p.x * 8.7);
	float d = length(p / pupil_axes);
	float aa = clamp(fwidth(d), .025, .24);
	col = mix(vec3(.004, .003, .005), col, smoothstep(1.0-aa, 1.0+aa, d));
	// Soft occlusion beneath the upper lid. The specular lobe follows the light.
	ALBEDO = col * (1.0 - .38 * smoothstep(.25, .75, vD.y));
	ROUGHNESS = mix(.16, .37, smoothstep(.95, 1.1, r));
	SPECULAR = .40;
	METALLIC = 0.0;
}
