shader_type spatial;
// The singing sac (creature/throat_sac.gd). UV.x: 0 at the throat, 1 at the far end; UV.y: turns round it. The owner's own throat skin runs into blood-warm tissue, thinner and brighter
// the fuller it is (`full`, 0 slack to 1 full voice).
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 throat : source_color = vec3(0.92, 0.87, 0.77);
uniform vec3 mark : source_color = vec3(0.35, 0.25, 0.15);
uniform vec3 blood : source_color = vec3(0.66, 0.19, 0.16);
uniform vec3 thin : source_color = vec3(0.93, 0.50, 0.36);
uniform float full : hint_range(0.0, 1.0) = 0.0;
varying vec3 at;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() { at = vec3(cos(UV.y * TAU) * sin(UV.x * PI), sin(UV.y * TAU) * sin(UV.x * PI), -cos(UV.x * PI)) * 1.2; }

void fragment() {
	float rag = noise(at * 5.0) - 0.5;
	float skin = 1.0 - smoothstep(mix(0.5, 0.2, full), mix(0.95, 0.42, full), UV.x + rag * 0.2);
	float vein = 1.0 - smoothstep(0.0, 0.11, abs(noise(at * vec3(5.0, 5.0, 2.2) + 1.4 * noise(at * 3.1)) - 0.5));
	float pleat = 0.5 + 0.5 * cos(UV.y * TAU * 12.0);
	vec3 warm = mix(blood, thin, clamp(0.12 + 0.55 * full * smoothstep(0.3, 1.0, UV.x) + 0.35 * rag, 0.0, 1.0));
	warm = mix(warm, blood * 0.45, vein * 0.3 * (0.35 + 0.65 * full));
	warm *= 1.0 - 0.38 * (1.0 - pleat) * (1.0 - full) * (1.0 - smoothstep(0.45, 0.95, UV.x));
	float spot = smoothstep(0.66, 0.7, noise(at * 6.5 + 9.0));
	vec3 own = mix(throat, mark, spot * 0.8);
	own = mix(own, blood, 0.55 * (1.0 - pleat) * smoothstep(0.25, 0.5, UV.x));      // slack: only the folds let the colour show
	ALBEDO = mix(warm, own, skin);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	EMISSION = thin * (1.0 - skin) * (0.05 + 0.32 * full * rim);      // light through thin skin
	ROUGHNESS = mix(0.44 + 0.2 * noise(at * 22.0), 0.78, skin);
	float mottle = noise(at * 13.0) * 0.6 + noise(at * 29.0) * 0.4;
	ALBEDO *= mix(1.0, 0.78 + 0.4 * mottle, 1.0 - skin * 0.6);
	SPECULAR = 0.3;
}
