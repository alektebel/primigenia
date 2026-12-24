// The start screen's galaxy (galaxy_sky.gd). One instance = one soft point. INSTANCE_CUSTOM = (x, z, height, size) on a disc of radius 1;
// size > 0 is in canvas px, size < 0 is a share of the galaxy radius (haze, core, dust). height >= 50 marks a field star: (x, z) is then a share
// of the screen. All 2D, so both renderers draw the same sRGB numbers (no tone map, no texture).
uniform vec2 view = vec2(1280.0, 720.0);
uniform vec2 centre = vec2(640.0, 360.0);
uniform float radius = 300.0;
uniform float incline = 1.0;           // radians, 0 is face on
uniform float roll = 0.0;
uniform float grain = 1.0;             // star size: larger poses show nearer, larger points
uniform float spin = 0.0;
uniform vec2 shift = vec2(0.0);        // pointer parallax, canvas px
uniform float fade = 1.0;
uniform float field_fade = 1.0;
uniform vec3 disc = vec3(0.0);         // the planet's centre and radius (canvas px): nothing of the sky is drawn over it
uniform vec2 quiet = vec2(424.0, 620.0); // the text column: full quiet left of x, none right of y
uniform float quiet_keep = 0.2;        // how much light is left inside the quiet column

varying vec2 pos;
varying vec4 tint;

void vertex() {
	vec4 d = INSTANCE_CUSTOM;
	float px = d.w;
	vec2 p;
	float k = fade;
	if (d.z >= 50.0) {
		p = d.xy * view + shift * 0.3;
		k = field_fade;
	} else {
		float c = cos(spin), s = sin(spin);
		vec2 q = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
		float depth = q.y * sin(incline);              // + is the near side
		float near = 1.0 / (1.0 - 0.22 * depth);
		vec2 flat_ = vec2(q.x, q.y * cos(incline) - d.z * sin(incline)) * near;
		float cr = cos(roll), sr = sin(roll);
		p = centre + vec2(cr * flat_.x - sr * flat_.y, sr * flat_.x + cr * flat_.y) * radius + shift * (1.0 + 0.6 * depth);
		px = px < 0.0 ? -px * radius * near : px * near * grain;
	}
	VERTEX = p + VERTEX * px;           // a unit quad
	pos = VERTEX;
	tint = vec4(COLOR.rgb, COLOR.a * k);
}

float visible_share(vec2 p) {
	float outside = disc.z > 0.0 ? smoothstep(disc.z * 0.998, disc.z * 1.05, length(p - disc.xy)) : 1.0;
	return outside * mix(quiet_keep, 1.0, smoothstep(quiet.x, quiet.y, p.x));
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r2 = dot(q, q);
	float a = max(exp(-r2 * 3.2) - exp(-3.2), 0.0) / (1.0 - exp(-3.2));
	COLOR = vec4(tint.rgb, tint.a * a * visible_share(pos));
}
