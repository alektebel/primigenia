extends "res://creature/exemplars.gd"
## The ear (`oreja`), look only: a pinna with a rolled rim and a cup, one or two folds on its inside, a dark ear opening at the base of the cup,
## and a short muscle mound that grows out of the head's own skin. One parametrised build (ear_looks.gd) gives the family of looks.
##
## Anatomy drawn (Evans & de Lahunta, Miller's Anatomy of the Dog, ch. 'The ear'; hare, fox, bat, lynx and hound ears from field guides):
##  * the blade is a loft of closed cross-sections (a thin lens: inner face, outer face, a rolled rim where they meet), thick at the root and
##    thin at the tip, cupped (the edges curl towards the front) so it has an inside and an outside;
##  * the inside (CUSTOM0.w = depth, shader ear_inner.gdshader) is the creature's own skin lighter and warmer, shading to a dark recess where
##    the canal opens; the outside and the mound are the body skin (the same shader and pattern projection as the head);
##  * the mound is the same section scaled up at the root and flaring into the head: its root ring lies on the head surface (a cylinder of the
##    head's ring radius, with the head's normals), tangent to it, so the skin runs on with no disc-on-a-ball edge.
##  * the ear turns (hook "ear") about its root at the skin; a skirt of the root's own section runs on below the skin, so the wall stays closed
##    while it turns.
##
## Frame: the part frame (z out of the skin, y towards the midline along the surface, x along the spine). The ear is built with x = FORWARD
## and carried into the part frame by a basis (a mirror on one side): the two ears are mirror images whatever the anchor's handedness.

const Looks := preload("res://creature/ear_looks.gd")

## Look-only switch: false draws the old flat ear (tools use it for the 'before' pictures).
static var NEW := true
## Creatures that keep the OLD ear while `OLD_FOR_NAMED` is true (look only). The new ear is built on the head's own "up"; on a raised neck that points
## backward and the blade lay back as a thin plate (docs/briefs/ears-result.md; render comparison in docs/briefs/batch-2-result.md: neither a pitch blend
## nor the round / small / leaf looks beat the old ear on Atalaya). Set `OLD_FOR_NAMED = false` (or empty the list) to give them the new ear again.
## Zanco is listed too: its redesigned body (SP-1) carries no ear now, but if one is added it stays old until it is judged.
const OLD_NAMES := ["Atalaya", "Zanco"]
static var OLD_FOR_NAMED := true
## Which ear a creature of this genome name wears.
static func is_new(creature_name: String) -> bool:
	return NEW and not (OLD_FOR_NAMED and OLD_NAMES.has(creature_name))

const NP := 64                 ## samples of the centre line
const U_INNER := .19           ## the inner skin starts here
var q: Dictionary
var D := .4                    ## head diameter at the mount
var L := .3                    ## ear length (centre line)
var W0 := .2                   ## blade width at its widest
var rb := .05                  ## root half size
var tilt := 0.0
var pts := PackedVector3Array()
var tans := PackedVector3Array()
var cups := PackedVector3Array()

func _u_alpha(u: float) -> float:
	return tilt * smoothstep(0.0, .35, u) - float(q.droop) * 2.4 * pow(smoothstep(.12, .8, u), 1.1)

func _u_tangent(u: float) -> Vector3:
	var a := _u_alpha(u)
	var v := Vector3(0, sin(a), cos(a))
	return v.rotated(Vector3.UP, -float(q.set) * smoothstep(0.0, .3, u))

func _path() -> void:
	pts.resize(NP + 1)
	tans.resize(NP + 1)
	cups.resize(NP + 1)
	pts[0] = Vector3.ZERO
	var f := float(q.face)
	cups[0] = Vector3(sin(f), -cos(f), 0)
	tans[0] = _u_tangent(0.0)
	for i in NP:
		var u1 := float(i + 1) / NP
		tans[i + 1] = _u_tangent(u1)
		pts[i + 1] = pts[i] + (tans[i] + tans[i + 1]).normalized() * L / NP
		var rot := Quaternion(tans[i], tans[i + 1])
		cups[i + 1] = (rot * cups[i]).normalized()

## Centre, tangent, cup direction, width direction at u (0..1).
func _frame(u: float) -> Array:
	if u < 0.0:
		return [tans[0] * L * u, tans[0], cups[0], tans[0].cross(cups[0])]
	var x := clampf(u, 0.0, 1.0) * NP
	var i := mini(int(x), NP - 1)
	var k := x - i
	var p := pts[i].lerp(pts[i + 1], k)
	var t := tans[i].lerp(tans[i + 1], k).normalized()
	var c := cups[i].lerp(cups[i + 1], k)
	c = (c - t * t.dot(c)).normalized()
	c = c.rotated(t, float(q.twist) * u)
	return [p, t, c, t.cross(c)]

func _nz(u: float, side: float) -> float:
	return sin(u * 17.0 + seed * 1.3 + side * 2.1) * .5 + sin(u * 41.0 + seed * .7 + side) * .3 + sin(u * 83.0 + side * 5.0) * .2

## Half width of the blade at u on one side (+1 outer edge, -1 the other).
func _hw(u: float, side: float) -> float:
	var half := W0 * .5
	var wa := float(q.wide_at)
	var h: float
	if u < wa:
		h = lerpf(rb * .9, half, smoothstep(0.0, 1.0, u / wa))
	else:
		var v := (u - wa) / (1.0 - wa)
		var a := lerpf(2.0, 1.15, float(q.point))
		var b := lerpf(.5, .9, float(q.point))
		h = half * pow(maxf(1.0 - pow(v, a), 0.0), b)
	if side > 0.0 and float(q.notch) > 0.0:
		h *= 1.0 - float(q.notch) * .45 * exp(-pow((u - .62) / .05, 2.0))
	h *= 1.0 + float(q.rag) * _nz(u, side) * smoothstep(.15, .5, u)
	return maxf(h, .0015)

func _tcore(u: float) -> float:
	return .5 * float(q.thick) * W0 * lerpf(1.0, .22, smoothstep(0.0, 1.0, u))

## Ear opening, centre and size along the blade.
func _pit(u: float, s: float) -> float:
	return float(q.pit) * exp(-(pow(s / .5, 2.0) + pow((u - .27) / .11, 2.0)))

func _bump(u: float, s: float, hwv: float) -> float:
	var n := int(q.folds)
	if n <= 0:
		return 0.0
	var amp := float(q.fold_amp) * float(q.thick) * W0 * .75
	var env := smoothstep(.16, .4, u) * (1.0 - smoothstep(.72, .96, u))
	var sum := 0.0
	for k in n:
		var c0 := .25 if n == 1 else (-.3 if k == 0 else .3)
		var sk := c0 + float(q.fold_shear) * (u - .5) * .8
		sum += amp * exp(-pow((s - sk) / .13, 2.0))
	return sum * env

## One point of the section at u, angle th. Returns [w, c, depth] (offsets along the width and cup axes from the centre line, inner depth 0..1).
func _section(u: float, th: float) -> Array:
	var s := cos(th)
	var sn := sin(th)
	var side := 1.0 if s >= 0.0 else -1.0
	var f := smoothstep(.02, .30, u)
	var wr := rb * cos(th)
	var cr := rb * .85 * sn
	var hwv := _hw(u, side)
	var tc := _tcore(u)
	var cupf := smoothstep(.1, .45, u) * (1.0 - .35 * smoothstep(.7, 1.0, u))
	var cmed := float(q.cup) * hwv * s * s * cupf
	var pitf := _pit(u, s)
	var hh := tc * (.55 + .45 * (1.0 - s * s)) + float(q.rim) * tc * 1.6 * smoothstep(.62, .97, absf(s))
	hh = maxf(hh, .002)
	if sn > 0.0:
		hh *= 1.0 - .6 * pitf
	var wb := s * hwv
	var cb := cmed + sn * hh + _bump(u, s, hwv)
	var depth := 0.0
	if sn > 0.0:
		var edge := 1.0 - smoothstep(.7, .97, absf(s))
		depth = clampf(pitf * 1.15 + .3 * (1.0 - smoothstep(0.0, .55, u)) + 1.0 * (1.0 - smoothstep(U_INNER, .32, u)) * (1.0 - smoothstep(.55, .95, absf(s))), 0.0, 1.0)
		depth *= lerpf(.25, 1.0, edge)
	return [lerpf(wr, wb, f), lerpf(cr, cb, f), depth]

func _point(u: float, th: float, k: float) -> Array:
	var fr := _frame(u)
	var sec := _section(u, th)
	var pos: Vector3 = fr[0] + fr[3] * (float(sec[0]) * (1.0 + k)) + fr[2] * (float(sec[1]) * (1.0 + k))
	return [pos, sec[2], fr]

## Ears that are filmed from near and turn far (the giant's look, stage/cine). Turned, the skirt under the skin comes out, and with the head's own normals, which lie flat to its
## faces, the skin's bump comes to nothing and reads as a dark torn strip: here the skirt keeps the normals of its own faces. The narrower flare keeps the root off the eye.
const NEAR := ["Coloso"]
const NEAR_FLARE := .3     # of the root's half size (.62 for every other ear). STARTING VALUE, judged on the film
var near := false

## Mound growth at u: a flare at the root (a square-root profile, so the wall meets the head tangentially), shrinking to inside the blade.
func _mound_k(u: float) -> float:
	return (NEAR_FLARE if near else .62) * float(q.neck) * (1.0 - sqrt(clampf(u / .12, 0.0, 1.0)))

func build(p: Dictionary, radius: float) -> Node3D:
	var root := Node3D.new()
	var look := Looks.look_for(p, str(mats.bio.get("name", "")))
	near = str(mats.bio.get("name", "")) in NEAR
	q = Looks.params(look)
	D = 2.0 * radius
	var t := clampf((float(p.get("size", .3)) - .1) / .8, 0.0, 1.0)
	L = D * lerpf(float(q.len_lo), float(q.len_hi), t)
	W0 = minf(L * float(q.aspect), D * 1.15)
	rb = minf(float(q.base) * D * .5, W0 * .62)
	rb = maxf(rb, .012)
	# the part frame's own directions: z out of the skin; "up" (towards the top of the head) and "forward" along the surface, as Creature passed them
	var ez := Vector3(0, 0, 1)
	var up: Vector3 = p.get("_up", Vector3(0, 1, 0))
	var fv: Vector3 = p.get("_fv", Vector3(1, 0, 0))
	var ey := up - ez * ez.dot(up)
	ey = ey.normalized() if ey.length() > .2 else fv.cross(ez).normalized()
	var ex := fv - ez * ez.dot(fv) - ey * ey.dot(fv)
	ex = ex.normalized() if ex.length() > .1 else ey.cross(ez).normalized()
	var frame_m := Basis(ex, ey, ez)    # canonical (x forward, y up, z out) -> part frame; a mirror on one side (the renderer flips the culling)
	tilt = clampf(acos(clampf(ez.dot(up.normalized()), -1.0, 1.0)) - float(q.out), -1.0, 1.45)
	_path()
	var n_side := 14 if low else 28
	# One loft from below the skin to the tip. Below the skin a skirt (the root's own section, straight down) keeps the wall closed when the ear
	# turns about its root; at the skin the flared root meets the head tangentially; above it the section flattens into the blade.
	var us: Array = [-.10, 0.0, .03, .09] if low else [-.12, -.05, 0.0, .004, .014, .03, .055, .09]
	var nb := 8 if low else 18
	for i in range(1, nb + 1):
		us.append(.12 + .88 * (1.0 - pow(1.0 - float(i) / nb, 1.3)))
	var rows := us.size()
	var tube := CreatureGeo.alloc_tube(rows, n_side)
	var wts := PackedFloat32Array()
	wts.resize(rows * n_side)
	for i in rows:
		var u: float = us[i]
		for j in n_side:
			var pt := _point(u, TAU * j / n_side, _mound_k(u))
			var pos: Vector3 = pt[0]
			if u < .12:
				pos.z += (_head_z(pos.y, radius) - .06 * rb) * (1.0 - smoothstep(0.0, .12, maxf(u, 0.0)))
			tube.pos[i * n_side + j] = pos
			wts[i * n_side + j] = float(pt[1])
	_orient(tube, rows, n_side)
	tube.compute_vertex_normals()
	var i_root := us.find(0.0)
	for i in range(0, i_root + 4):   # skirt and root rings take the head's own normals (a cylinder of the head's ring radius round the spine)
		var wgt := 1.0 if i <= i_root else 1.0 - float(i - i_root) / 4.0
		if near and i < i_root:
			wgt = 0.0
		for j in n_side:
			var pos := tube.pos[i * n_side + j]
			var hn := Vector3(0, pos.y, pos.z + radius).normalized()
			tube.nrm[i * n_side + j] = tube.nrm[i * n_side + j].lerp(hn, wgt).normalized()
	# split: inner skin (lighter, with the opening) on the cupped face between the rolled rims, outer skin everywhere else
	var i_in := 0
	for i in rows:
		if us[i] >= U_INNER:
			i_in = i
			break
	var skin_idx := PackedInt32Array()
	var in_idx := PackedInt32Array()
	var tri := 0
	for i in rows - 1:
		for j in n_side:
			var inner: bool = i >= i_in and j >= 1 and j <= n_side / 2 - 2
			for k in 2:
				var tgt := in_idx if inner else skin_idx
				tgt.append_array([tube.idx[tri], tube.idx[tri + 1], tube.idx[tri + 2]])
				tri += 3
	var outer := _subset(tube, skin_idx, null)
	var inside := _subset(tube, in_idx, wts)
	var fr_node: Node3D = maker._group(root, "frame")
	fr_node.transform = Transform3D(frame_m, Vector3.ZERO)
	var blade_g: Node3D = maker._group(fr_node, "ear")    # turns about the root, at the skin
	var b_mesh := piece(blade_g, "Ear", outer, "skin")
	b_mesh.set_meta("smooth_skin", true)
	if inside.idx.size() > 0:
		piece(blade_g, "Inner", inside, _inner_material())
	if float(q.tuft) > 0.0:
		_tuft(blade_g, Vector3.ZERO)
	root.set_meta("sway", blade_g)    # old hook name, so the action layer still counts a part that sways
	root.set_meta("ear", blade_g)
	root.set_meta("ear_info", {"look": look, "L": L, "W0": W0, "D": D, "rb": rb, "tilt": tilt})
	return root

## Head surface height (a cylinder of the head ring radius `R` round the spine, normal at z = 0) at lateral offset y.
func _head_z(y: float, R: float) -> float:
	return sqrt(maxf(R * R - y * y, 0.0)) - R

## Flip the loft's winding if its faces look inward (tested on the signed distance of each face from the section centres).
func _orient(g: CreatureGeo, rows: int, cols: int) -> void:
	var s := 0.0
	for i in range(0, g.idx.size(), 3):
		var a := g.pos[g.idx[i]]
		var b := g.pos[g.idx[i + 1]]
		var c := g.pos[g.idx[i + 2]]
		var row := g.idx[i] / cols
		var centre := Vector3.ZERO
		for j in cols:
			centre += g.pos[row * cols + j]
		centre /= cols
		var n := (c - b).cross(a - b)    # the convention of CreatureGeo.compute_vertex_normals
		s += n.dot((a + b + c) / 3.0 - centre)
	if s < 0.0:
		g.flip_winding()

## Move the origin (the blade's vertices are relative to its hinge).
func _place(g: CreatureGeo, origin: Vector3) -> void:
	for i in g.pos.size():
		g.pos[i] -= origin

## The triangles `idx` of a loft as a mesh of its own (vertices renumbered); with `wts` the vertex depth goes to CUSTOM0.w for the inner shader.
func _subset(src: CreatureGeo, idx: PackedInt32Array, wts) -> CreatureGeo:
	var g := CreatureGeo.new()
	var map := {}
	for v in idx:
		if not map.has(v):
			map[v] = g.pos.size()
			g.pos.append(src.pos[v])
			g.nrm.append(src.nrm[v])
			if wts != null:
				g.skin.append_array([src.pos[v].x, src.pos[v].y, src.pos[v].z, wts[v]])
		g.idx.append(map[v])
	return g

## Inner skin colours from the creature's own palette: lighter and warmer (never a foreign colour), shading to a near-black opening.
func _inner_material() -> ShaderMaterial:
	var key := "ear_inner"
	if mats.has_meta(key):
		return mats.get_meta(key)
	var a: Color = mats.skin.get_shader_parameter("cA")
	a = a.darkened(float(q.get("shade", 0.0)))
	var pale := a.lerp(Color(.92, .62, .58), .3 * (1.0 - float(q.get("shade", 0.0)))).lightened(.05)
	var mid := a.lerp(Color(.7, .38, .36), .35 * (1.0 - float(q.get("shade", 0.0)))).darkened(.3)
	var deep := a.darkened(.82)
	var m := ShaderMaterial.new()
	m.shader = preload("res://creature/shaders/ear_inner.gdshader")
	m.set_shader_parameter("col_pale", pale)
	m.set_shader_parameter("col_mid", mid)
	m.set_shader_parameter("col_deep", deep)
	mats.set_meta(key, m)
	return m

## Strands of dark hair at the tip (lynx, caracal): thin tapering tubes in the inner material at full depth (nearly black).
func _tuft(par: Node3D, origin: Vector3) -> void:
	var fr := _frame(.9)
	var tip: Vector3 = fr[0]
	var tn: Vector3 = fr[1]
	var cn: Vector3 = fr[2]
	var wn: Vector3 = fr[3]
	var n := 3 if low else 7
	var len_ := float(q.tuft) * .4 * L
	var all := CreatureGeo.new()
	for i in n:
		var a := float(i) / (n - 1) - .5          # -.5 .. .5 across the tip
		var shape := 1.0 - 1.4 * absf(a) * absf(a) * 2.0
		var dir := (tn * cos(.18) + (wn * a * 1.7 + cn * .15) * sin(.5)).normalized()
		var l := len_ * (.55 + .45 * clampf(shape, 0.0, 1.0))
		var base := tip + wn * a * W0 * .12 - cn * D * .004
		var g := CreatureGeo.curve_tube(func(u): return base + dir * l * u + tn * l * .0 + cn * l * .12 * u * u, D * .016, 5, 5, CreatureGeo.Y)
		all.append(g)
	all.skin.resize(all.pos.size() * 4)
	for i in all.pos.size():
		all.skin[i * 4] = all.pos[i].x
		all.skin[i * 4 + 1] = all.pos[i].y
		all.skin[i * 4 + 2] = all.pos[i].z
		all.skin[i * 4 + 3] = 1.0
	_place(all, origin)
	piece(par, "Tuft", all, _inner_material())
