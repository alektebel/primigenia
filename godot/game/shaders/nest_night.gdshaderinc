// Night and dusk on the nests, their worn ground and the eggs. Compatibility only (`flat_tier`): there the turf is lit by its own shader and stays readable, while an
// engine-lit brown beside it went black. On the engine-lit tier both take the same light, so nothing is added.
global uniform vec3 skin_ambient;    // what the ambient gives a surface (day_night.gd)
global uniform float moon_k;         // 0 by day .. 1 at night
const float NIGHT_LIFT = 18.0;       // STARTING VALUE, judged on the stills at 18:36 and 23:00. The curve lifts dark straw and earth (albedo ~0.1) and hardly the pale egg

vec3 night_lift(vec3 albedo, bool flat_tier) {
	const vec3 W = vec3(0.2126, 0.7152, 0.0722);
	vec3 l = mix(vec3(dot(skin_ambient, W)), skin_ambient, 0.55 * moon_k * moon_k * moon_k);   // grey at dusk: a blue fill made the straw look like slate
	float a = dot(albedo, W);
	return flat_tier ? albedo * NIGHT_LIFT / (1.0 + a * NIGHT_LIFT) * l * moon_k : vec3(0.0);
}
