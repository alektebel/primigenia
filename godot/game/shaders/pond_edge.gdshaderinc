// The edge of still water (alpha-art A4), shared by water.gdshader (light tier) and water_real.gdshader (Forward+). Needs terrain_maps.gdshaderinc.
// The ground is flat triangles 3.5 m wide, so "level minus ground" crosses zero along straight lines and a pond ended as a polygon with a hard rim. The
// water now fades by its SIDEWAYS distance to the land (depth over slope: the same width on a steep wall and on a flat marsh), and noise moves that line,
// so it goes from clear to full over about a metre along a wandering edge. It only ever draws back: water never climbs over land.
// EDGE_WANDER and EDGE_SOFT are starting values, judged on the pond at 3, 8, 16 and 40 m (docs/evidence/alpha-art).
const float EDGE_WANDER = 1.1;   // m
const float EDGE_SOFT = 0.8;     // m

float edge_hash(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float edge_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(edge_hash(i), edge_hash(i + vec2(1.0, 0.0)), f.x), mix(edge_hash(i + vec2(0.0, 1.0)), edge_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float edge_wander(vec2 q) {
	return edge_noise(q * 0.7) * 0.7 + edge_noise(q * 2.3 + 5.1) * 0.3;
}

// Where the water ends over ground lower than its level (a marsh's outer ring of quads, `shore` 1 -> 0 over 3.5 m), the same wandering line.
float edge_shore(vec2 q, float shore) {
	float t = 0.7 * smoothstep(0.15, 0.85, edge_wander(q * 0.8 + 90.0));
	return smoothstep(t, t + 0.3, shore);
}

// 0 at the (wandering) edge .. 1 in open water. depth = level minus ground at q.
float edge_cover(vec2 q, float level, float depth) {
	const float D = 0.7;
	vec2 g = vec2(ground_tri(q + vec2(D, 0.0)) - ground_tri(q - vec2(D, 0.0)), ground_tri(q + vec2(0.0, D)) - ground_tri(q - vec2(0.0, D))) / (2.0 * D);
	float side = max(depth, 0.0) / max(length(g), 0.02);
	float w = edge_wander(q);
	return smoothstep(0.0, EDGE_SOFT, side - EDGE_WANDER * smoothstep(0.15, 0.85, w));
}
