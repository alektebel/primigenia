extends RefCounted
## Round 5 (A112): the geography of the start planet, built the way a real one is: tectonic plates first, relief second.
## Real basis (named so the choices can be checked):
##  - Plates: 11 plates on the sphere (Bird 2003 lists 14 major + minor; 8-12 is the range of the brief), irregular Voronoi cells whose borders are
##    warped by 3-octave noise, so no plate edge is a straight line. About 40 % of the surface is continental crust, as on Earth (Cogley 1984: 41 %).
##  - Crust: continental crust floats high (mean +0.8 km, here +0.035 units), oceanic crust low (-3.7 km, here -0.17). The margin between them is a shelf
##    (width varies: wide and smooth on passive margins, narrow and ragged on active ones) then a slope to the abyss.
##  - Convergent borders: continent-continent gives a fold-mountain belt (Himalaya-Alps type) with a broad plateau; ocean-continent gives a trench
##    and an Andean belt on the continental side; ocean-ocean gives a trench and a volcanic island arc on the overriding plate (Aleutians, Japan).
##  - Divergent borders: a mid-ocean ridge under the sea; on a continent a rift valley that floods in places (Red Sea, East African rift).
##  - Hotspot chains: a magma source under a moving plate leaves islands decreasing in size along the plate's motion (Hawaii-Emperor).
##  - Old shields: the interior of a continental plate, far from any border, is low, worn and flat (Canadian, Baltic and Siberian shields).
##  - Inland seas: few (two), each with an outlet to the ocean (Black Sea / Mediterranean, Hudson Bay).
##  - Coastlines: fractal detail whose amplitude varies with a slow "character" noise: ragged fjord coasts at high latitude (Norway, Chile, Alaska,
##    glaciated), smooth sandy stretches where the character is low, deltas at the mouths of the big lowland rivers (Nile, Mississippi, Ganges type).
##  - Climate: trade winds from the east below 30 degrees, westerlies 30-60, polar easterlies; moisture is carried from the sea along the wind and rained
##    out by mountains, so deserts sit in the rain shadow and on the west side of continents near 20-30 degrees; forests at the equator and mid-latitudes.
##  - Land share about 29 % (Earth: 29.2 %), set by moving sea level, never by scaling the relief.

const NP := 11
const LAND_SHARE := 0.29

## Plate set for a seed: centres, Euler axes, rates, crust type, size bias, hotspots, inland seas.
static func make(seed_: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 7919 + 13
	var cen: Array[Vector3] = []
	var s_lat := rng.randf_range(-84.0, -76.0)
	cen.append(_dir(s_lat, rng.randf_range(-180.0, 180.0)))      # 0: the south polar plate (Antarctica), continental
	cen.append(_dir(rng.randf_range(76.0, 84.0), rng.randf_range(-180.0, 180.0)))   # 1: the Arctic plate, oceanic
	var tries := 0
	while cen.size() < NP and tries < 20000:
		tries += 1
		var la := rad_to_deg(asin(rng.randf_range(-0.88, 0.88)))   # uniform in sin(lat) = uniform on the sphere
		var c := _dir(la, rng.randf_range(-180.0, 180.0))
		var ok := true
		for q in cen:
			if _ang(q, c) < 36.0:
				ok = false
				break
		if ok:
			cen.append(c)
	while cen.size() < NP:   # rejection failed: relax the separation
		cen.append(_dir(rng.randf_range(-60.0, 60.0), rng.randf_range(-180.0, 180.0)))
	var wt: Array[float] = []
	var ax: Array[Vector3] = []
	var rate: Array[float] = []
	for i in NP:
		wt.append(rng.randf_range(-0.10, 0.14))
		var a := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		ax.append(a)
		rate.append(rng.randf_range(0.45, 1.0))
	# plate shares (unwarped Voronoi, good enough to choose the crust types)
	var share := PackedFloat32Array()
	share.resize(NP)
	var ns := 4000
	for k in ns:
		var y := 1.0 - 2.0 * (float(k) + 0.5) / float(ns)
		var r := sqrt(1.0 - y * y)
		var th := float(k) * 2.399963
		var p := Vector3(r * cos(th), y, r * sin(th))
		var best := 9.0
		var bi := 0
		for i in NP:
			var d := acos(clampf(p.dot(cen[i]), -1.0, 1.0)) - wt[i]
			if d < best:
				best = d
				bi = i
		share[bi] += 1.0 / float(ns)
	var typ: Array[float] = []
	typ.resize(NP)
	typ.fill(0.0)
	typ[0] = 1.0
	# choose the continental plates: 40-47 % of the sphere, and as scattered as possible (several separate continents, not one supercontinent).
	# Plates whose centres are closer than 62 degrees are neighbours; the score is the largest connected continental area (lower is better).
	var best_set: Array = []
	var best_score := 9.0
	var cand_idx: Array = []
	for i in range(2, NP):
		cand_idx.append(i)
	for _k in 600:
		var pick: Array = [0]
		var a2: float = share[0]
		var ord: Array = cand_idx.duplicate()
		for i in range(ord.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = ord[i]
			ord[i] = ord[j]
			ord[j] = t
		for i in ord:
			if a2 >= 0.40:
				break
			if a2 + share[i] > 0.47:
				continue
			pick.append(i)
			a2 += share[i]
		if a2 < 0.38:
			continue
		# connected components among the picked plates
		var comp: Array = []
		var seen := {}
		var largest := 0.0
		var ncomp := 0
		for i in pick:
			if seen.has(i):
				continue
			ncomp += 1
			var stack: Array = [i]
			seen[i] = true
			var area := 0.0
			while not stack.is_empty():
				var u: int = stack.pop_back()
				area += share[u]
				for v in pick:
					if not seen.has(v) and _ang(cen[u], cen[v]) < 62.0:
						seen[v] = true
						stack.append(v)
			largest = maxf(largest, area)
		var score := largest - 0.02 * float(ncomp)
		if score < best_score:
			best_score = score
			best_set = pick
	var acc := 0.0
	for i in best_set:
		typ[i] = 1.0
		acc += share[i]
	print("continental plates ", best_set, " crust ", acc, " largest connected ", best_score)
	# hotspots: three on oceanic plates, chain along the plate's motion
	var hot := PackedVector4Array()
	var hsg := PackedFloat32Array()
	var oc: Array = []
	for i in NP:
		if typ[i] < 0.5 and i != 1:
			oc.append(i)
	for k in 3:
		var pi_: int = oc[rng.randi_range(0, oc.size() - 1)] if oc.size() > 0 else 2
		var hp: Vector3 = _jitter(cen[pi_], rng.randf_range(2.0, 14.0), rng)
		var vel: Vector3 = ax[pi_].cross(hp).normalized()
		var north := Vector3.UP
		for j in 8:
			var ang := deg_to_rad(float(j) * rng.randf_range(2.3, 2.9))
			var pj: Vector3 = (hp * cos(ang) + vel * sin(ang)).normalized()
			hot.append(Vector4(pj.x, pj.y, pj.z, lerpf(0.26, 0.05, float(j) / 7.0)))
			hsg.append(deg_to_rad(lerpf(1.0, 0.45, float(j) / 7.0)))
	# inland seas: in the two largest continental plates; the outlet runs to the coast of the plate towards its nearest oceanic neighbour
	var cont: Array = []
	for i in range(2, NP):
		if typ[i] > 0.5:
			cont.append(i)
	cont.sort_custom(func(a, b): return share[a] > share[b])
	var sea_c := PackedVector3Array()
	var sea_e := PackedVector3Array()
	var sea_r := PackedFloat32Array()
	for k in 2:
		if k >= cont.size():
			sea_c.append(Vector3(0, -1, 0))
			sea_e.append(Vector3(0, -1, 0))
			sea_r.append(0.0)
			continue
		var ci: int = cont[k]
		var cc: Vector3 = _jitter(cen[ci], 5.0, rng)
		var near := -1
		var nd := 999.0
		for i in NP:
			if typ[i] < 0.5 and i != 1:
				var d := _ang(cen[ci], cen[i])
				if d < nd:
					nd = d
					near = i
		var tgt: Vector3 = cen[near] if near >= 0 else cen[1]
		var tot := _ang(cc, tgt)
		var f := clampf(0.60 * (tot - 4.0) / maxf(tot, 1.0) + 0.2, 0.3, 0.75)
		var ee: Vector3 = cc.slerp(tgt, f)
		sea_c.append(cc)
		sea_e.append(ee)
		sea_r.append(deg_to_rad(rng.randf_range(2.8, 4.0)))
	var pcv := PackedVector3Array()
	var pax := PackedVector3Array()
	var prt := PackedFloat32Array()
	var pty := PackedFloat32Array()
	var pwt := PackedFloat32Array()
	for i in NP:
		pcv.append(cen[i])
		pax.append(ax[i])
		prt.append(rate[i])
		pty.append(typ[i])
		pwt.append(wt[i])
	return {"pc": pcv, "pax": pax, "prate": prt, "ptyp": pty, "pwt": pwt, "hot": hot, "hsg": hsg, "sea_c": sea_c, "sea_e": sea_e, "sea_r": sea_r,
		"sd": Vector3(fposmod(float(seed_) * 3.713, 40.0) + 3.0, fposmod(float(seed_) * 5.291, 40.0) + 5.0, fposmod(float(seed_) * 7.127, 40.0) + 7.0),
		"crust": acc}

static func _dir(lat_deg: float, lon_deg: float) -> Vector3:
	var la := deg_to_rad(lat_deg)
	var lo := deg_to_rad(lon_deg)
	return Vector3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo))

static func _ang(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(acos(clampf(a.dot(b), -1.0, 1.0)))

static func _jitter(c: Vector3, deg: float, rng: RandomNumberGenerator) -> Vector3:
	var cz := rng.randf_range(cos(deg_to_rad(deg)), 1.0)
	var az := rng.randf_range(0.0, TAU)
	var sz := sqrt(1.0 - cz * cz)
	var east := Vector3.UP.cross(c).normalized()
	var north := c.cross(east)
	return (c * cz + (east * cos(az) + north * sin(az)) * sz).normalized()

## Height pass. Output RG = 16-bit height (0..1), B = mountain belt strength (for the rain pass), A = 1.
const UNIFORMS := """
uniform vec3 pc[11];
uniform vec3 pax[11];
uniform float prate[11];
uniform float ptyp[11];
uniform float pwt[11];
uniform vec4 hot[24];
uniform float hsg[24];
uniform vec3 sea_c[2];
uniform vec3 sea_e[2];
uniform float sea_r[2];
uniform vec3 sd;
uniform float sea_level;
"""

const HEIGHT_BODY := """
	const float TC = .86;   // crust thickness at the coast: 44 % of the sphere is crust, 29 % is land, the rest is shelf
	vec3 w = dirof(UV);
	float lat = asin(clamp(w.y, -1., 1.));
	float la = abs(lat);
	// fractal plate borders: a three-octave warp of the position used to find the plate
	vec3 q1 = w * 1.9 + sd;
	vec3 q2 = w * 5.2 + sd.zxy;
	vec3 q3 = w * 13. + sd.yzx;
	vec3 wv = vec3(no(q1), no(q1 + 17.), no(q1 + 31.)) - .5;
	wv = wv * .60 + (vec3(no(q2), no(q2 + 7.), no(q2 + 13.)) - .5) * .26 + (vec3(no(q3), no(q3 + 3.), no(q3 + 9.)) - .5) * .09;
	vec3 p = normalize(w + wv);
	float dd_[11];
	float d1 = 9., d2 = 9.;
	int i1 = 0, i2 = 0;
	for (int i = 0; i < 11; i++) {
		float d = acos(clamp(dot(p, pc[i]), -1., 1.)) - pwt[i];
		dd_[i] = d;
		if (d < d1) { d2 = d1; i2 = i1; d1 = d; i1 = i; }
		else if (d < d2) { d2 = d; i2 = i; }
	}
	float dB = max((d2 - d1) * .5, 0.);
	// continental crust is a soft property of the plates (crust straddles plate edges, as on Earth: the North American plate is half Atlantic),
	// then shaped by noise at three scales, so a continent is not a plate
	float ksum = 0., kw = 0.;
	for (int i = 0; i < 11; i++) {
		float a = exp(-(dd_[i] - d1) / .17);
		ksum += ptyp[i] * a;
		kw += a;
	}
	float K = ksum / kw;
	float cc = ss(-.35, .35, fz(w * 2.1 + sd.yxz));   // character of the coast: 0 smooth and sandy, 1 ragged
	vec3 wc = w + .34 * vec3(nz(w * 1.9 + sd), nz(w * 1.9 + sd + 11.), nz(w * 1.9 + sd + 23.)) + .12 * vec3(nz(w * 5. + sd), nz(w * 5. + sd + 11.), nz(w * 5. + sd + 23.));
	float nw = exp(-pow((K - TC) / .26, 2.)) * .9 + .1;   // noise bites at the crust edge, not deep inside a continent or an ocean
	float T = K + nw * (.40 * fz(wc * 2.2 + sd.yzx + 2.) + .26 * fz(wc * 5.0 + sd.xyz + 6.) * mix(.8, 1.3, cc) + .15 * fz(w * 12. + sd.zxy) * mix(.5, 1.5, cc) + .085 * fz(w * 31. + sd) * mix(.4, 1.7, cc) + .05 * nz(w * 80. + sd.yzx) * mix(.3, 1.6, cc));
	float lowlat = 1. - ss(0.5, 1.1, la);
	// glaciated coasts at high latitude: ridged noise cut into the crust (fjords)
	float rid = pow(clamp(1. - abs(fz(w * 6. + sd.zyx)), 0., 1.), 1.6);
	float rid2 = pow(clamp(1. - abs(fz(w * 14. + sd)), 0., 1.), 1.6);
	// round 6 (A116): ridge-and-valley relief. Ridged multifractal on the folded coordinates: long crests (rA), side spurs (rB) and small spurs only on the spurs (rC),
	// with the valleys where the crests are absent, the way a fold belt looks from orbit (Zagros, Appalachians), not random bumps.
	float rA = pow(clamp(1. - abs(fz(wc * 3.6 + sd.xzy + 1.)), 0., 1.), 1.5);
	float rB = pow(clamp(1. - abs(fz(wc * 8.5 + sd.yxz + 4.)), 0., 1.), 1.5);
	float rC = pow(clamp(1. - abs(fz(wc * 19. + sd.zzy)), 0., 1.), 1.5);
	float ridge = rA * (.55 + .45 * rB) + .20 * rC * rA * rB;
	float fj = ss(.80, 1.15, la);
	T -= fj * .16 * rid2 * rid2 * (.4 + .6 * cc) * nw;
	vec3 dc = pc[i2] - pc[i1];
	vec3 tdir = normalize(dc - p * dot(dc, p) + vec3(1e-6));
	float conv = clamp(1.4 * dot(cross(pax[i1], p) * prate[i1] - cross(pax[i2], p) * prate[i2], tdir), -1., 1.);
	float conv_p = max(conv, 0.);
	float div_p = max(-conv, 0.);
	bool over = i1 < i2;
	float gate = ss(-.25, .35, fz(w * 4. + sd.xzy + 3.));
	// elevation from crust thickness: abyss, slope, shelf (smooth margins have a wide shelf), coast at T = .5, lowland, old shield
	float shelfk = mix(.10, .045, cc);
	float sl = ss(.18, .18 + shelfk * 1.6, T);
	float sh = ss(.18 + shelfk * 1.6, TC, T);
	float e = mix(-.17, -.062, sl);
	e = mix(e, -.0, sh);
	float land = ss(TC, TC + .06, T);
	float craton = ss(.18, .5, dB);

	float belt = 0.;
	// tectonic features at the borders, where the crust allows them
	float cont = ss(TC - .25, TC, T);
	float oce = 1. - ss(.32, .46, T);
	float boff = (ptyp[i1] > .5 && ptyp[i2] < .5) ? .11 : 0.;   // an Andean belt stands inland of the coast, a collision belt on the suture
	float bl = conv_p * exp(-pow((dB - boff) / .08, 2.)) * (.35 + .85 * ridge) * cont;
	float plat = conv_p * .03 * ss(0., .25, dB) * (1. - ss(.25, .50, dB)) * cont;
	float act = exp(-pow(dB / .32, 2.));   // ranges and uplands cluster near the plate borders; the shield interior stays flat
	float ranges = ridge * ss(-.2, .5, fz(w * 2.4 + sd.yyx));
	belt = bl;
	float inl = ss(TC + .05, 1.1, T);
	float base = .08 * ss(TC, 1.15, T) + .010 * fz(w * 2.6 + sd) * (1. - .5 * craton);
	float rough = fz(w * 7. + sd.zxy) * mix(.020, .006, craton) + fz(w * 21. + sd) * mix(.010, .003, craton);
	float mtn = ss(.012, .05, .2 * bl + .085 * ranges * act * land) * land + ss(.03, .12, base) * .6 * land;   // where ridges stand, the random roughness steps back
	e = mix(e, base + rough * inl * (1. - .85 * mtn), land);
	e += .20 * bl + plat + .085 * ranges * act * land + .03 * ss(-.2, .6, fz(w * 3.3 + sd.zxx)) * act * land;
	float rift = div_p * exp(-pow(dB / .05, 2.)) * gate * ss(TC - .1, TC + .1, T);
	e -= .11 * rift;
	e += .07 * div_p * exp(-pow(dB / .07, 2.)) * oce;
	float arcm = ss(-.1, .55, fz(w * 22. + sd.zyx) + .5 * nz(w * 60.));
	float trench = conv_p * exp(-pow((dB - .045) / .03, 2.)) * (1. - cont);
	e -= .08 * trench * ss(.12, .35, T);
	if (over) { e += .24 * conv_p * exp(-pow((dB - .075) / .022, 2.)) * arcm * oce; }
	// hotspot chains
	for (int k = 0; k < 24; k++) {
		float dd = dot(w, hot[k].xyz);
		if (dd < .97) { continue; }
		float a = acos(clamp(dd, -1., 1.));
		e += hot[k].w * exp(-a * a / (2. * hsg[k] * hsg[k]));
	}
	// archipelagos on the shelf (Greece, Philippines type)
	float arch = ss(.35, .95, fz(w * 12. + sd.yxz) + .35 * nz(w * 42. + sd)) * ss(.0, .5, fz(w * 2.2 + sd.zzx));
	e += .12 * arch * exp(-pow((e + .03) / .04, 2.));
	// inland seas with an outlet strait: shallow (a shelf sea, not a pit), irregular outline
	for (int k = 0; k < 2; k++) {
		if (sea_r[k] <= 0.) { continue; }
		vec3 c = sea_c[k];
		float a = acos(clamp(dot(w, c), -1., 1.)) * (1. + .5 * fz(w * 9. + sd + float(k) * 5.));
		float lake = exp(-pow(a / sea_r[k], 2.) * 1.2);
		float strait = 0.;
		for (int s = 0; s < 8; s++) {
			vec3 sp = normalize(mix(c, sea_e[k], float(s) / 7.));
			float da = acos(clamp(dot(w, sp), -1., 1.)) * (1. + .5 * nz(w * 40. + float(s)));
			strait = max(strait, exp(-pow(da / .014, 2.)));
		}
		float carve = ss(.25, .65, max(lake, .9 * strait)) * land;
		e = mix(e, min(e, -.055 - .03 * lake), carve);
	}
	e += sea_level;
	float v = clamp(e + .492, 0., 1.) * 65535.;
	float hi = floor(v / 255.);
	float lo = v - hi * 255.;
	COLOR = vec4(hi / 255., lo / 255., clamp(belt, 0., 1.), 1.);
"""

## Moisture pass: reads the height texture, walks upwind from each pixel carrying moisture (rises over the sea, falls over land and mountains).
## Output R = wetness 0..1 (8-bit in the geo texture's G), GB unused.
const WET_UNIFORMS := """
uniform sampler2D hgt : filter_nearest;
uniform float sea;
"""

const WET_BODY := """
	vec3 w = dirof(UV);
	float lat = asin(clamp(w.y, -1., 1.));
	float la = degrees(abs(lat));
	// wind: easterly trades below 30, westerlies 30-60, polar easterlies. dir = direction the air comes FROM along the parallel (+1: from the east)
	float from_e = 1. - 2. * ss(26., 34., la) + 2. * ss(58., 66., la);
	vec3 east = normalize(cross(vec3(0., 1., 0.), w) + vec3(1e-5));
	vec3 north = cross(w, east);
	float eq = (lat > 0. ? 1. : -1.) * (1. - ss(18., 40., la)) * .35;   // the trades blow slightly equatorward
	vec3 up_wind = normalize(east * from_e - north * eq);
	float m = 0.;
	float prev = 0.;
	// walk from 0.55 rad upwind to the pixel in 14 steps
	for (int i = 0; i < 14; i++) {
		float s = .55 * (1. - float(i) / 13.);
		vec3 pp = normalize(w + up_wind * s);
		vec2 uv = vec2(atan(pp.x, pp.z) / TAU2 + .5, .5 - asin(clamp(pp.y, -1., 1.)) / 3.14159265);
		vec4 t = texture(hgt, uv);
		float h = (t.r * 255. * 255. + t.g * 255.) / 65535. - sea;
		if (h <= 0.) { m = min(1., m + .30); }
		else {
			m *= .95;
			m *= 1. - clamp((h - prev) * 5., 0., .6);
		}
		prev = max(h, 0.);
	}
	vec4 t0 = texture(hgt, UV);
	float h0 = (t0.r * 255. * 255. + t0.g * 255.) / 65535. - sea;
	// zonal climate: wet at the equator (ITCZ), dry in the subtropical highs (about 25), wet mid-latitudes (about 50), dry poles
	float itcz = exp(-pow(la / 12., 2.));
	float sub = exp(-pow((la - 26.) / 9., 2.));
	float mid = exp(-pow((la - 50.) / 13., 2.));
	float zonal = clamp(.40 + .60 * itcz + .40 * mid - .26 * sub - .12 * ss(66., 90., la), 0., 1.);
	float wet = zonal * (.10 + .90 * clamp(m * 1.25, 0., 1.)) + .10 * itcz;
	// the sea itself and the coast strip: damp
	wet = max(wet, .5 * ss(0., .03, -h0));
	wet += .06 * fz(w * 9. + 5.) * .5;
	COLOR = vec4(clamp(wet, 0., 1.), 0., 0., 1.);
"""
