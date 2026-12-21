extends "res://creature/leg_sprinter.gd"
## `zanca`, the running leg (owner 2026-12-21: "corredor feet doesn't look very good. let's try making it more realistic"). Look only: the
## leg chain, the joint positions k and f, speed and grip are the part's own and stay as they are. Built as a cursorial limb:
##   thigh   a drumstick: thick under the flank, thinning fast to a strong knee (limit CreatureFit.HIP_BULGE_MAX)
##   shin    calf belly high and behind, a pale tendon down the back of it to the heel
##   hock    the lower tube zig-zags: knee -> hock (back, raised) -> fetlock; a heel point (calcaneus) stands behind the hock
##   cannon  long, lean and light, with a row of scutes down the front (tougher skin, the creature's own palette)
##   foot    three forms from real runners (`part.foot_form`: "ratite" | "paw" | "hoof"; default RATITE_DEFAULT):
##             ratite  emu / rhea / ostrich: three thick forward toes on broad pads, the middle one big with a blunt heavy nail
##             paw     cheetah / greyhound: four toes with pads and blunt claws, a big central pad, a raised dewclaw
##             hoof    pronghorn / gazelle: two hooves with dewclaws above
## Foot frame: +Z along the toes, +Y up, the sole (pad underside) at y = 0, the fetlock at (0, .6 w, 0) = the ankle of the leg chain.
## Foot size comes from the contact area the body needs: AREA_K[form] x S^2 (S = cube root of the body volume per leg), see `foot_fit`.
## Every number is a starting value checked by tools/eval/eval_looks.py (legs.json) and docs/briefs/feet-result.md.

const FORMS := ["ratite", "paw", "hoof"]
const RATITE_DEFAULT := 0
## Contact area over S^2, from standing animals (mass -> volume at 1 kg/l, per leg; foot contact in cm^2):
##   ostrich 110 kg, 2 legs, ~200 cm2 -> .14   emu 35 kg -> ~.12   cheetah 50 kg, 4 legs, ~40 cm2 -> .074   greyhound 30 kg, ~30 cm2 -> .078
##   pronghorn 50 kg, ~40 cm2 -> .074   gazelle 25 kg, ~19 cm2 -> .058
const AREA_K := [.12, .075, .062]
## Nominal contact area of each form at fit scale 1, in w^2 (measured by tools/eval/probe_legs.gd, rewritten there when the shapes change).
const AREA_NOMINAL := [5.0, 4.0, 2.0]
const FIT_CLAMP := Vector2(.65, 1.45)
const PAD_H := .1                  ## pad thickness under the toes, in w
static var form_override := -1     ## tools: force a form for every zanca
## Owner 2026-12-21 (A250): the cheetah-type paw "looks bad" (edges need care). Off: a part that asks for `foot_form: "paw"` wears the ratite foot.
## No creature in the game asks for it. The code stays; `PAW_ON = true` (or `form_override`, for tools) brings it back. Follow-up: polish its edges.
static var PAW_ON := false
static var legacy := false         ## tools: the old twig foot and straight leg (the "before")

static func form_of(p: Dictionary) -> int:
	if form_override >= 0:
		return form_override
	var f := FORMS.find(str(p.get("foot_form", "")))
	if f == 1 and not PAW_ON:
		return RATITE_DEFAULT
	return f if f >= 0 else RATITE_DEFAULT

## Foot scale from the load: the contact area the heuristic asks for over the form's nominal area, as a length factor.
static func foot_fit(form: int, w: float, load_s: float) -> float:
	if load_s <= 1e-4 or w <= 1e-4:
		return 1.0
	var want: float = AREA_K[form] * load_s * load_s / (w * w)
	return clampf(sqrt(want / AREA_NOMINAL[form]), FIT_CLAMP.x, FIT_CLAMP.y)

# ---------------------------------------------------------------- lofting

## A tube along an axis in the YZ plane with an elliptical, optionally squared cross-section. `rx` is the half-width (X), `rn` the
## half-depth along the axis' normal in the YZ plane (towards +Z when the axis runs down). `p` > 2 squares the section.
static func axis_tube(pts: Array, rx: Array, rn: Array, sides: int, p := 2.0, close_end := true) -> CreatureGeo:
	var n := pts.size()
	var g := CreatureGeo.alloc_tube(n, sides)
	for i in n:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		var nv := t.cross(Vector3.RIGHT).normalized()
		for j in sides:
			var an := float(j) / sides * TAU
			var sx := sin(an)
			var cy := cos(an)
			sx = signf(sx) * pow(absf(sx), 2.0 / p)
			cy = signf(cy) * pow(absf(cy), 2.0 / p)
			g.pos[i * sides + j] = pts[i] + Vector3.RIGHT * (sx * float(rx[i])) + nv * (cy * float(rn[i]))
	if close_end:
		var tip := g.pos.size()
		g.pos.append(pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * float(rn[n - 1]) * .35)
		for j in sides:
			g.idx.append_array([(n - 1) * sides + j, tip, (n - 1) * sides + (j + 1) % sides])
		g.nrm.resize(g.pos.size())
	g.compute_vertex_normals()
	return g

## A toe-like solid along +Z: rows of [z, half width, y bottom, y top], rounded section, closed at the far end, flat underneath.
static func loft(rows: Array, sides: int, p := 2.6) -> CreatureGeo:
	var n := rows.size()
	var g := CreatureGeo.alloc_tube(n, sides)
	for i in n:
		var r: Array = rows[i]
		var yc: float = (float(r[2]) + float(r[3])) * .5
		var ry: float = (float(r[3]) - float(r[2])) * .5
		for j in sides:
			var an := float(j) / sides * TAU
			var sx := sin(an)
			var cy := cos(an)
			sx = signf(sx) * pow(absf(sx), 2.0 / p)
			cy = signf(cy) * pow(absf(cy), 2.0 / p)
			g.pos[i * sides + j] = Vector3(sx * float(r[1]), yc + cy * ry, float(r[0]))
	var tip := g.pos.size()
	var last: Array = rows[n - 1]
	g.pos.append(Vector3(0, (float(last[2]) + float(last[3])) * .5, float(last[0]) + float(last[1]) * .5))
	for j in sides:
		g.idx.append_array([(n - 1) * sides + j, tip, (n - 1) * sides + (j + 1) % sides])
	g.nrm.resize(g.pos.size())
	g.compute_vertex_normals()
	return g

static func _scaled(rows: Array, k: float, w: float) -> Array:
	var out := []
	for r in rows:
		out.append([float(r[0]) * k * w, float(r[1]) * k * w, float(r[2]) * w, float(r[3]) * w])
	return out

# ---------------------------------------------------------------- the leg above the foot

## Radii of the lower leg in w along u (0 knee .. 1 fetlock): [u, half width, half depth]. Calf high, thin above the hock, lean cannon.
const SHIN := [[0.0, .75, .75], [.08, .76, .8], [.2, .8, .86], [.32, .6, .6], [.44, .4, .4], [.5, .36, .38], [.545, .44, .46], [.6, .34, .34], [.72, .31, .32], [.86, .3, .31], [.96, .35, .36], [1.0, .38, .39]]
const HOCK_U := .52
const HEEL_SHARE_MIN := .3   ## the hock stands at least this share of the whole leg above the sole (ostrich ~.5, horse ~.4, cheetah ~.35), so a leg with a long thigh gets a long cannon

## Where the hock sits along the lower tube (0 knee .. 1 fetlock).
static func hock_u(w: float, a: float, b: float) -> float:
	return clampf(1.0 - (HEEL_SHARE_MIN * (a + b) - .6 * w) / maxf(b, 1e-4), .26, HOCK_U)

## Axis of the lower leg in the mesh frame (knee at the origin, -Y down, +Z forward): knee -> hock (behind) -> fetlock (under the knee line).
static func shin_axis(b: float, w: float, u: float, uh := HOCK_U) -> Vector3:
	var hb := .85 * w * clampf(b / (7.0 * w), .7, 1.25)
	var z := 0.0
	if u <= uh:
		z = -hb * smoothstep(0.0, 1.0, u / uh)
	else:
		z = -hb * (1.0 - smoothstep(0.0, 1.0, (u - uh) / (1.0 - uh)))
	return Vector3(0, -b * u, z)

static func shin_radius(u0: float, uh := HOCK_U) -> Vector2:
	var u := u0 * HOCK_U / uh if u0 <= uh else HOCK_U + (u0 - uh) * (1.0 - HOCK_U) / (1.0 - uh)   # the profile is drawn for a hock at HOCK_U
	for i in SHIN.size() - 1:
		var a: Array = SHIN[i]
		var c: Array = SHIN[i + 1]
		if u <= float(c[0]):
			var k := smoothstep(0.0, 1.0, (u - float(a[0])) / (float(c[0]) - float(a[0])))
			return Vector2(lerpf(float(a[1]), float(c[1]), k), lerpf(float(a[2]), float(c[2]), k))
	return Vector2(float(SHIN[-1][1]), float(SHIN[-1][2]))

func lower_leg(lo: Node3D, w: float, a: float, b: float, rj: float, off: Vector3) -> void:
	var uh := hock_u(w, a, b)
	var rings := 9 if low else 16
	var sides := 7 if low else 12
	var pts := []
	var rx := []
	var rn := []
	var k_knee := .76 * rj / (w * float(SHIN[0][1]))   # a little inside the knee ball: the first ring is not centred on the joint
	for i in rings:
		var u := float(i) / (rings - 1)
		var r := shin_radius(u, uh)
		var f := lerpf(k_knee, 1.0, smoothstep(0.0, .2, u))
		pts.append(shin_axis(b, w, u, uh))
		rx.append(r.x * w * f)
		rn.append(r.y * w * f)
	# One mesh for shin, heel, tendon and scutes (all the same skin): draw calls stay at the old count.
	var all := axis_tube(pts, rx, rn, sides, 2.2).skinify(off, .05)
	# The heel: the calcaneus stands up and back from the hock; the Achilles tendon is a cord from the calf to it (same skin, it reads by form).
	var hock := shin_axis(b, w, uh, uh)
	var hr := shin_radius(uh, uh)
	all.append(ell(Vector3(.2, .48, .26) * w, hock + Vector3(0, .28 * w, -(hr.y + .02) * w), 6 if low else 10, 4 if low else 7).skinify(off, .05))
	var ach := []
	var ar := []
	for k in [.3, .5, .7, .85, .96]:
		var u: float = uh * k
		var q := shin_radius(u, uh)
		ach.append(shin_axis(b, w, u, uh) + Vector3(0, 0, -q.y * w * .82))
		ar.append(.15 * w)
	ach.append(hock + Vector3(0, .62 * w, -(hr.y + .0) * w))
	ar.append(.14 * w)
	all.append(axis_tube(ach, ar, ar, 4 if low else 7).skinify(off, .05))
	if not low:   # scutes: a row of plates down the front of the cannon, the leg's tougher skin
		var sc := CreatureGeo.new()
		for i in 5:
			var u := lerpf(uh + .1 * (1.0 - uh), .94, float(i) / 4.0)
			var r := shin_radius(u, uh)
			var c := shin_axis(b, w, u, uh) + Vector3(0, 0, r.y * w * .93)
			sc.append(ell(Vector3(r.x * .8, .13, .06) * w, c, 6, 3))
		all.append(sc.skinify(off, .05))
	var shin_mesh := piece(lo, "Shin", all, "skin")
	shin_mesh.set_meta("heel_local", hock + Vector3(0, .28 * w, -(hr.y + .02) * w))   # where the heel is (the probe reads the heel share from it)

# ---------------------------------------------------------------- feet

func build_foot(ft: Node3D, w: float, off: Vector3, form: int, fit: float) -> void:
	var n := 6 if low else 12
	piece(ft, "Fetlock", ell(Vector3(.42, .45, .5) * w, Vector3(0, .62, .04) * w, 6 if low else 10, 4 if low else 7).skinify(off, .05), "skin")
	match form:
		0:
			_ratite(ft, w, off, fit, n)
		1:
			_paw(ft, w, off, fit, n)
		_:
			_hoof(ft, w, off, fit, n)

func _digit(ft: Node3D, name: String, at: Vector3, yaw: float) -> Node3D:
	var d: Node3D = maker._group(ft, name)
	d.position = at
	d.rotation.y = yaw
	return d

func _ratite(ft: Node3D, w: float, off: Vector3, fit: float, n: int) -> void:
	# [length scale, width scale, yaw, x at the base (w)]: the middle toe is the big one, the sides short and thinner, all pointing forward.
	var toes := [[1.0, 1.0, 0.0, 0.0], [.72, .78, -.27, -.5], [.72, .78, .27, .5]]
	for i in 3:
		var t: Array = toes[i]
		var d := _digit(ft, "Digit%d" % i, Vector3(float(t[3]) * w * fit, 0, -.05 * w * fit), float(t[2]))
		var L: float = float(t[0]) * fit
		var W: float = float(t[1]) * fit
		# [z, half width, bottom, top] in w: knuckle swell at the base, a lower back to the tip, the underside flat on the pad.
		var rows := [[-.25, .36, PAD_H, .98], [.35, .54, PAD_H, .96], [1.0, .58, PAD_H, .8], [1.8, .54, PAD_H, .66], [2.6, .48, PAD_H, .58], [3.15, .42, PAD_H, .5], [3.5, .34, PAD_H, .38]]
		var scaled := []
		for r in rows:
			scaled.append([float(r[0]) * L * w, float(r[1]) * W * w, float(r[2]) * w, float(r[3]) * w * (.8 + .2 * W)])
		if low:
			scaled = [scaled[0], scaled[2], scaled[4], scaled[5], scaled[6]]
		piece(d, "Toe", loft(scaled, n).skinify(off, .05), "skin")
		# Broad pad under the toe, a little wider than it.
		var prow := [[0.0, .5, 0.0, PAD_H * 2.2], [1.0, .62, 0.0, PAD_H * 2.2], [2.2, .56, 0.0, PAD_H * 2.2], [3.3, .42, 0.0, PAD_H * 2.0]]
		var ps := []
		for r in prow:
			ps.append([float(r[0]) * L * w, float(r[1]) * W * w * .9, float(r[2]) * w, float(r[3]) * w])
		if low:
			ps = [ps[0], ps[1], ps[3]]
		piece(d, "Pad", loft(ps, 6 if low else 10, 3.2), "dark")
		# A blunt, heavy nail: a broad cap grown over the toe tip, not a claw (the side toes' are smaller).
		var nrows := [[2.95, .43, .13, .57], [3.3, .4, .11, .52], [3.7, .31, .09, .37], [3.95, .16, .08, .2]]
		var ns := []
		for r in nrows:
			ns.append([float(r[0]) * L * w, float(r[1]) * W * w, float(r[2]) * w, float(r[3]) * w * (.8 + .2 * W)])
		if low:
			ns = [ns[0], ns[1], ns[3]]
		piece(d, "Nail", loft(ns, 6 if low else 10, 2.8), "dark")
	if not low:
		piece(ft, "HeelPad", ell(Vector3(.5, .17, .55) * w * fit, Vector3(0, .17 * w, -.35 * w * fit), 10, 5), "dark")

func _paw(ft: Node3D, w: float, off: Vector3, fit: float, n: int) -> void:
	# Four toes side by side, the middle pair longer; every toe has a pad and a short blunt claw; a big central pad behind them.
	var xs := [-1.38, -.47, .47, 1.38]
	var ls := [.8, 1.0, 1.0, .8]
	var ws := [.44, .5, .5, .44]
	for i in 4:
		var d := _digit(ft, "Digit%d" % i, Vector3(float(xs[i]) * w * fit, 0, .55 * w * fit), (float(xs[i]) * .035))
		var L: float = float(ls[i]) * fit
		var W: float = float(ws[i]) * fit
		var rows := [[-.5, .4, PAD_H, .95], [.1, .54, PAD_H, .9], [.7, .58, PAD_H, .78], [1.2, .54, PAD_H, .64], [1.55, .42, PAD_H, .5]]
		var scaled := []
		for r in rows:
			scaled.append([float(r[0]) * L * w, float(r[1]) * (W / (.5 * fit)) * fit * w, float(r[2]) * w, float(r[3]) * w])
		if low:
			scaled = [scaled[0], scaled[2], scaled[4]]
		piece(d, "Toe", loft(scaled, n).skinify(off, .05), "skin")
		var pr := [[0.0, .46 * W * 2.0, 0.0, PAD_H * 2.4], [.8, .54 * W * 2.0, 0.0, PAD_H * 2.4], [1.5, .42 * W * 2.0, 0.0, PAD_H * 2.2]]
		var ps := []
		for r in pr:
			ps.append([float(r[0]) * L * w, float(r[1]) * w, float(r[2]) * w, float(r[3]) * w])
		if not low:   # the low tier keeps the big shared pad only
			piece(d, "Pad", loft(ps, 8, 3.0), "dark")
		var claw := ell(Vector3(.16, .15, .42) * w * fit, Vector3(0, .3 * w, 1.6 * L * w + .08 * w), 5 if low else 7, 3 if low else 4)
		for k in claw.pos.size():
			claw.pos[k].y = maxf(claw.pos[k].y, .08 * w)
		piece(d, "Claw", claw, "dark")
	# The big central pad (metatarsal), three lobes in one.
	var big := CreatureGeo.new()
	big.append(ell(Vector3(1.0, .2, .62) * w * fit, Vector3(0, .2 * w, -.15 * w * fit), 8 if low else 10, 4))
	big.append(ell(Vector3(.42, .2, .5) * w * fit, Vector3(-.7 * w * fit, .2 * w, -.35 * w * fit), 8, 4))
	big.append(ell(Vector3(.42, .2, .5) * w * fit, Vector3(.7 * w * fit, .2 * w, -.35 * w * fit), 8, 4))
	for k in big.pos.size():
		big.pos[k].y = maxf(big.pos[k].y, 0.0)
	piece(ft, "MetaPad", big, "dark")
	# Raised dewclaw high on the inside.
	piece(ft, "Dewclaw", ell(Vector3(.1, .12, .26) * w, Vector3(-.3 * w, .85 * w, -.44 * w), 6, 4), "dark")

func _hoof(ft: Node3D, w: float, off: Vector3, fit: float, n: int) -> void:
	for side in [-1, 1]:
		var d := _digit(ft, "Hoof" + ("L" if side < 0 else "R"), Vector3(side * .5 * w * fit, 0, 0), side * .03)
		var k := fit
		# Pastern in skin, then the hoof wall (dark horn) sloping from the coronet to a worn toe; the sole is flat on the ground.
		var past := [[-.3, .38, .25, .98], [.5, .44, .2, .86], [1.1, .5, .12, .8]]
		var ps := []
		for r in past:
			ps.append([float(r[0]) * k * w, float(r[1]) * k * w, float(r[2]) * w, float(r[3]) * w])
		piece(d, "Pastern", loft(ps, 6 if low else n).skinify(off, .05), "skin")
		var wall := [[.5, .47, 0.0, .8], [1.0, .52, 0.0, .78], [1.5, .47, 0.0, .56], [1.95, .38, 0.0, .3], [2.25, .27, 0.0, .1]]
		var wr := []
		for r in wall:
			wr.append([float(r[0]) * k * w, float(r[1]) * k * w, float(r[2]) * w, float(r[3]) * w])
		piece(d, "HoofWall", loft(wr, 8 if low else n, 3.0), "dark")
		if not low:
			piece(d, "Bulb", ell(Vector3(.4 * k, .3, .35 * k) * w, Vector3(0, .3 * w, .15 * w * k), 8, 5), "dark")
		piece(ft, "Dewclaw" + ("L" if side < 0 else "R"), ell(Vector3(.11, .13, .22) * w, Vector3(side * .34 * w, .8 * w, -.42 * w), 6, 4), "dark")

## Longest reach of the foot ahead of the fetlock (frame +Z), from its built meshes: the chain keeps the toe tip off the ground with it.
static func reach_of(ft: Node3D) -> float:
	var best := 0.0
	for mi in ft.find_children("*", "MeshInstance3D", true, false):
		var geo = mi.get_meta("geo", null)
		if geo == null or mi.name == "Dewclaw":
			continue
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != ft:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for v in (geo as CreatureGeo).pos:
			best = maxf(best, (xf * v).z)
	return best
