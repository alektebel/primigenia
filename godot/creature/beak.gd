class_name BeakProposals
extends RefCounted
## Beaked heads. WEARS says which species has one in the game; the other forms are PROPOSALS for the owner (A254.3 Zanco, A254.7 Corredor) and show
## only when `form` is set (review tools). To give Zanco beak B or C, write "ancho" or "casco" in WEARS. One loft along a curve from the head's centre: rows [s, half width, top, gape line,
## bottom, pitch deg] with s, widths and heights in head radii R. "face" forms start exactly on the head's last ring (same vertex angles,
## radius R, the spine's own pitch), so head, forehead and beak are one surface; "beak" forms start inside the head (every base vertex
## within R of the centre: the edges stay inside). The lower mandible hangs from the `jaw` group at the hinge, so the action layer opens it.

## Zanco wears A, the heron, by recommendation: the owner has not picked between A, B and C yet (docs/briefs/alpha-art-result.md).
const WEARS := {"Zanco": "garza"}

static var form := ""      ## key of FORMS put on ANY pico (review tools); "" = only what WEARS says

static func form_of(species: String) -> String:
	return form if form != "" else str(WEARS.get(species, ""))

static var ears := ""      ## "fins": small swept-back ears laid flat (Corredor option b); "" = none drawn here

const FORMS := {
	# Zanco. A: a heron's own head, skull first: the braincase, brow step, gape corner under the eye and beak are the grey heron's outline (side and top
	# views of the scan in CREDITS.txt, read every ~10 % of the head's length; 1 R = 28 % of the braincase's length). Beak 1.14 braincases long, base
	# .57 of the braincase's height.
	"garza": {"face": true, "hinge": 1.3, "cere": 2.95, "nostril": 3.45, "tongue": true, "lap": -.08, "stalk": [.95, .62], "rows": [[0.0, 1.05, 1.06, 0.0, -1.06, 0], [1.07, .86, 1.23, -.16, -.93, -8],
		[2.05, .80, 1.06, -.11, -.88, -8], [2.95, .49, .54, -.02, -.71, -8], [3.93, .43, .35, -.05, -.48, -8], [5.0, .32, .26, -.07, -.34, -8],
		[6.07, .19, .17, -.05, -.20, -8], [6.9, .012, .02, -.04, -.03, -8]]},
	# B: a broad flat cropping bill (goose family), with a horny nail at the tip.
	"ancho": {"face": false, "grow": 1.33, "hinge": 0.9, "nostril": 1.6, "nail": true, "rows": [[0.0, .52, .55, 0.0, -.55, -10], [1.0, .56, .52, -.05, -.48, -16],
		[1.8, .50, .30, -.06, -.30, -22], [2.5, .68, .17, -.05, -.22, -22], [3.05, .62, .13, -.04, -.18, -22], [3.35, .28, .05, -.04, -.09, -22]]},
	# C: short hooked beak under a casque.
	"casco": {"face": false, "grow": 1.33, "hinge": 0.9, "nostril": 1.3, "lower_end": 2.0, "crest": [[-.5, .10, .80, .5], [.1, .17, 1.55, .5], [.9, .14, 1.62, .45], [1.5, .05, .75, .35]],
		"rows": [[0.0, .62, .70, -.05, -.70, -5], [1.0, .52, .66, -.10, -.52, -10], [1.7, .36, .52, -.12, -.32, -25], [2.2, .22, .32, -.10, -.12, -48],
		[2.6, .03, .05, -.04, .0, -76]]},
	# Corredor. Lance: a long fine beak, forehead falling in one line (swift / sailfish nose).
	"lanza": {"face": true, "hinge": 2.0, "cere": 2.9, "nostril": 3.2, "brow": true, "rows": [[0.0, 1.0, 1.0, 0.0, -1.0, 0], [0.8, .93, .90, -.08, -.90, 12],
		[1.8, .68, .62, -.14, -.63, -3], [2.9, .40, .37, -.14, -.38, -6], [4.2, .21, .19, -.12, -.31, -9], [5.6, .09, .08, -.10, -.19, -13], [6.4, .012, .012, -.10, -.115, -16]]},
	# Wedge head with a shorter hooked raptor beak.
	"cuna": {"face": true, "hinge": 1.6, "cere": 2.3, "nostril": 2.6, "brow": true, "lower_end": 3.0, "rows": [[0.0, 1.0, 1.0, 0.0, -1.0, 0], [0.8, 1.10, .86, -.15, -.92, 8],
		[1.7, .82, .60, -.22, -.68, -4], [2.6, .46, .50, -.18, -.40, -12], [3.2, .28, .34, -.14, -.30, -34], [3.65, .10, .13, -.08, -.02, -62], [3.85, .012, .012, -.04, -.012, -76]]},
	# Deep narrow blade with a keel, and a low crest running back over the head.
	"quilla": {"face": true, "hinge": 1.9, "cere": 2.4, "nostril": 2.7, "brow": true, "keel": .45, "crest": [[-1.6, .03, 1.02, .6], [-.4, .10, 1.55, .6], [.8, .12, 1.28, .5], [2.2, .03, .62, .3]],
		"rows": [[0.0, 1.0, 1.0, 0.0, -1.0, 0], [0.9, .80, .96, -.10, -.96, 8], [2.0, .46, .72, -.16, -.70, -3], [3.2, .23, .50, -.16, -.55, -8],
		[4.4, .11, .26, -.12, -.36, -12], [5.3, .012, .03, -.10, -.115, -15]]},
}


static func _sample(rows: Array, s: float, col: int) -> float:
	var n := rows.size()
	var i := 0
	while i < n - 2 and s > float(rows[i + 1][0]):
		i += 1
	var a: float = rows[maxi(i - 1, 0)][col]
	var b: float = rows[i][col]
	var c: float = rows[i + 1][col]
	var d: float = rows[mini(i + 2, n - 1)][col]
	var u := clampf((s - float(rows[i][0])) / (float(rows[i + 1][0]) - float(rows[i][0])), 0.0, 1.0)
	return cubic_interpolate(b, c, a, d, u)


## The curve: centre point and pitch at arc s (R units), integrated from the head centre.
static func _frame(rows: Array, c0: Vector3, R: float, s: float, p0: float) -> Dictionary:
	var p := c0
	var x := 0.0
	var steps := maxi(1, int(ceil(absf(s) / .1)))
	var ds := s / steps
	for k in steps:
		var pm := _pitch(rows, x + ds * .5, p0)
		p += Vector3(0, sin(pm), cos(pm)) * ds * R
		x += ds
	var a := _pitch(rows, s, p0)
	return {"p": p, "u": Vector3(0, cos(a), -sin(a))}


static func _pitch(rows: Array, s: float, p0: float) -> float:
	if s <= 0.0:
		return p0 if rows[0][5] == 0 else deg_to_rad(float(rows[0][5]))
	if int(rows[0][5]) == 0 and s < float(rows[1][0]):    # face: bend from the spine's pitch into the form's, with no kink at the ring
		return lerpf(p0, deg_to_rad(float(rows[1][5])), smoothstep(0.0, 1.0, s / float(rows[1][0])))
	return deg_to_rad(_sample(rows, s, 5))


## Where an eye stalk stands on this head, as an anchor of creature.gd {p, n, t, u}: on the skull's roof (`stalk` = [s, angle from the top]), not on the
## neck behind it, where the new braincase would swallow its root. {} when the form does not say. Look only: the gene's t and ang stay.
static func stalk_anchor(which: String, c0: Vector3, R: float, p0: float, side: float) -> Dictionary:
	var f: Dictionary = FORMS.get(which, {})
	if not f.has("stalk"):
		return {}
	var rows: Array = f.rows
	var s: float = f.stalk[0]
	var a: float = f.stalk[1]
	var fr := _frame(rows, c0, R, s, p0)
	var u: Vector3 = fr.u
	var gape := _sample(rows, s, 3) * R
	var w := _sample(rows, s, 1) * R
	var h := _sample(rows, s, 2) * R - gape
	var n := (Vector3(side * sin(a) / w, 0, 0) + u * cos(a) / h).normalized()
	var t := Vector3(0, -u.z, u.y).normalized()      # forward along the head
	return {"p": (fr.p as Vector3) + u * (gape + h * cos(a)) + Vector3(side * sin(a) * w, 0, 0), "n": n, "u": u, "t": t}


## Loft from s0 to s1. part: 0 whole ring, 1 upper mandible, -1 lower. `origin` is subtracted (the jaw hinge).
static func _loft(f: Dictionary, c0: Vector3, R: float, p0: float, s0: float, s1: float, part: int, sides: int, origin := Vector3.ZERO) -> CreatureGeo:
	var rows: Array = f.rows
	var end: float = rows[-1][0]
	var n := maxi(8, int((s1 - s0) * 10.0))
	var g := CreatureGeo.new()
	var keel: float = f.get("keel", 0.0)
	for i in n + 1:
		var s := lerpf(s0, s1, float(i) / n)
		var fr := _frame(rows, c0, R, s, p0)
		var w := _sample(rows, s, 1) * R
		var top := _sample(rows, s, 2) * R
		var gape := _sample(rows, s, 3) * R
		var bot := _sample(rows, s, 4) * R
		if s < 0.0:    # the lap narrows inside the neck: no flap under the chin when the neck bends
			w *= 1.0 + .8 * s
			top *= 1.0 + .8 * s
			bot *= 1.0 + .8 * s
		if part == -1 and s1 < end and is_equal_approx(s1, float(f.get("lower_end", end))):    # a shorter lower mandible closes to its own tip
			var k := 1.0 - smoothstep(s1 - .9, s1, s) * .92
			w *= k
			bot = gape + (bot - gape) * k
		var sharp := keel * smoothstep(0.0, 1.4, s)
		for j in sides:
			var a := TAU * j / sides
			var ca := cos(a)
			var x := sin(a) * w * (1.0 - sharp * pow(maxf(ca, 0.0), 2.0)) * (.94 if part == -1 else 1.0)
			var y := gape + (top - gape) * ca if ca >= 0.0 else gape + (gape - bot) * ca
			if part == 1 and ca < 0.0:
				y = gape + .03 * R * ca
			elif part == -1 and ca > 0.0:
				y = gape - .01 * R + .02 * R * ca
			g.pos.append((fr.p as Vector3) + (fr.u as Vector3) * y + Vector3(x, 0, 0) - origin)
	for i in n:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			g.idx.append_array([a, a + sides, b, b, a + sides, b + sides])
	g.compute_vertex_normals()    # before the end caps: their own vertices keep the caps from bending the shared ring's normals
	var k0 := (n / 2) * sides
	var cen := Vector3.ZERO
	for q in sides:
		cen += g.pos[k0 + q]
	if g.nrm[k0].dot(g.pos[k0] - cen / sides) < 0.0:
		g.flip_winding()
		g.compute_vertex_normals()
	var flipped := g.idx[1] != sides
	for e in [[0, true], [n * sides, false]]:
		var mid := Vector3.ZERO
		for j in sides:
			mid += g.pos[int(e[0]) + j]
		var at := g.pos.size()
		var out: Vector3 = (g.pos[int(e[0])] - g.pos[int(e[0]) + (sides if e[1] else -sides)]).normalized()
		for j in sides:
			g.pos.append(g.pos[int(e[0]) + j])
			g.nrm.append(out)
		g.pos.append(mid / sides)
		g.nrm.append(out)
		for j in sides:
			var a := at + j
			var b := at + (j + 1) % sides
			var first: bool = e[1] != flipped
			g.idx.append_array([a, b, at + sides] if first else [b, a, at + sides])
	return g


static func _tube(maker: CreatureParts, pts: Array, radii: Array, mat, parent: Node3D, flat := 1.0, up := Vector3.UP) -> MeshInstance3D:
	var g := CreatureGeo.new()
	var sides := 8
	for i in pts.size():
		var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var a := t.cross(up).normalized()
		var b := a.cross(t)
		for j in sides:
			var q := TAU * j / sides
			g.pos.append((pts[i] as Vector3) + a * cos(q) * radii[i] * flat + b * sin(q) * radii[i])
	for i in pts.size() - 1:
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			g.idx.append_array([a, b, a + sides, b, b + sides, a + sides])
	g.compute_vertex_normals()
	var k := pts.size() / 2 * sides
	if g.nrm[k].dot(g.pos[k] - (pts[pts.size() / 2] as Vector3)) < 0.0:
		g.flip_winding()
		g.compute_vertex_normals()
	return maker._mesh(g, mat, parent)


## ctx: {centre, R, pitch (of the spine at the head), sides, brows: [[p0, p1, p2], ...], fins: [[root, tip, out], ...]} in body space.
static func build(maker: CreatureParts, ctx: Dictionary) -> Node3D:
	var f: Dictionary = FORMS[ctx.form]
	var rows: Array = f.rows
	var c0: Vector3 = ctx.centre
	var R: float = ctx.R * float(f.get("grow", 1.0))    # B and C were drawn on a bigger head than the genome's (.16 m against .12)
	var p0: float = ctx.pitch
	var sides: int = ctx.sides
	var face: bool = f.face
	var end: float = rows[-1][0]
	var g := Node3D.new()
	var mats := maker.mats
	var hs: float = f.hinge
	var hinge_frame := _frame(rows, c0, R, hs, p0)
	var hinge: Vector3 = (hinge_frame.p as Vector3) + (hinge_frame.u as Vector3) * _sample(rows, hs, 3) * R
	var jaw := maker._group(g, "jaw")
	jaw.position = hinge
	g.set_meta("jaw", jaw)
	var shut := maker._group(jaw, "shut")
	shut.rotation.x = -.06
	var cere: float = f.get("cere", 0.0)
	var lower_end: float = f.get("lower_end", end)
	if face:
		var head := maker._mesh(_loft(f, c0, R, p0, float(f.get("lap", 0.0)), hs, 0, sides), "skin", g)    # lap < 0: the head reaches back over the neck's end, no step when the neck bends
		head.set_meta("smooth_skin", true)
		var up_skin := maker._mesh(_loft(f, c0, R, p0, hs, cere, 1, sides), "skin", g)
		up_skin.set_meta("smooth_skin", true)
		maker._mesh(_loft(f, c0, R, p0, cere, end, 1, sides), "beak", g)
		var lo_skin := maker._mesh(_loft(f, c0, R, p0, hs, cere, -1, sides, hinge), "skin", shut)
		lo_skin.set_meta("smooth_skin", true)
		maker._mesh(_loft(f, c0, R, p0, cere, lower_end, -1, sides, hinge), "beak", shut)
	else:
		maker._mesh(_loft(f, c0, R, p0, 0.0, end, 1, sides), "beak", g)
		maker._mesh(_loft(f, c0, R, p0, 0.0, lower_end, -1, sides, hinge), "beak", shut)
	if f.get("tongue", false):    # an open beak shows a tongue and a dark throat, not a bare hinge
		var pts := []
		var radii := []
		for i in 10:
			var u := i / 9.0
			var s := lerpf(hs - .1, lower_end * .72, u)
			var fr := _frame(rows, c0, R, s, p0)
			pts.append((fr.p as Vector3) + (fr.u as Vector3) * (_sample(rows, s, 3) + .015) * R - hinge)
			radii.append(R * lerpf(.10, .02, u) * smoothstep(-.1, .12, u + .02))
		var pink := StandardMaterial3D.new()
		pink.albedo_color = Color("9a4f4c")
		pink.roughness = .5
		_tube(maker, pts, radii, pink, shut, 2.2)
	# the gape line: a dark seam along each lip edge, and the nostrils
	var from := hs + .15 if face else 1.05
	for sx in [-1.0, 1.0]:
		var pts := []
		var radii := []
		for i in 14:
			var s := lerpf(from, lower_end - .15, i / 13.0)
			var fr := _frame(rows, c0, R, s, p0)
			pts.append((fr.p as Vector3) + (fr.u as Vector3) * _sample(rows, s, 3) * R + Vector3(sx * _sample(rows, s, 1) * R * .965, 0, 0))
			radii.append(R * .03 * (1.0 - .6 * i / 13.0))
		_tube(maker, pts, radii, "dark", g)
		var ns: float = f.nostril
		var nf := _frame(rows, c0, R, ns, p0)
		var ny := lerpf(_sample(rows, ns, 3), _sample(rows, ns, 2), .55)
		var nx := _sample(rows, ns, 1) * .82
		var nostril := maker._mesh(CreatureGeo.ell(R * .05, R * .05, R * .17), "dark", g)
		nostril.position = (nf.p as Vector3) + (nf.u as Vector3) * ny * R + Vector3(sx * nx * R, 0, 0)
		nostril.rotation.x = -_pitch(rows, ns, p0)
	if f.get("nail", false):
		var tf := _frame(rows, c0, R, end - .22, p0)
		var nail := maker._mesh(CreatureGeo.ell(R * .24, R * .09, R * .34), "bone", g)
		nail.position = (tf.p as Vector3) + (tf.u as Vector3) * _sample(rows, end - .22, 2) * R * .6
		nail.rotation.x = -_pitch(rows, end - .22, p0)
	if f.has("crest"):    # rows [s, half width, height, base height] over the head's own top line
		var pts := []
		var radii := []
		var crest: Array = f.crest
		for i in 17:
			var s := lerpf(crest[0][0], crest[-1][0], i / 16.0)
			var h := _sample(crest, s, 2)
			var base: float = _sample(crest, s, 3)
			var fr := _frame(rows, c0, R, s, p0)
			pts.append((fr.p as Vector3) + (fr.u as Vector3) * (h + base) * .5 * R)
			radii.append(maxf(.02, (h - base) * .5) * R)
		_tube(maker, pts, radii, "bone", g, .28, Vector3.UP)
	if f.get("brow", false):
		for b in ctx.get("brows", []):
			var brow := _tube(maker, b, [R * .05, R * .2, R * .24, R * .17, R * .02], "skin", g)
			brow.set_meta("smooth_skin", true)
	if ears == "fins":
		for e in ctx.get("fins", []):
			var root: Vector3 = e[0]
			var tip: Vector3 = e[1]
			var out: Vector3 = e[2]
			var pts := []
			var radii := []
			for i in 9:
				var u := i / 8.0
				pts.append(root.lerp(tip, u) + out * sin(u * PI) * R * .18)
				radii.append(R * (.10 + .34 * sin(PI * pow(u, .6))) * (1.0 - u * .75))
			var fin := _tube(maker, pts, radii, "skin", g, .22, out)
			fin.set_meta("smooth_skin", true)
	return g
