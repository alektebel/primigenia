extends RefCounted
## Our own wings (docs/briefs/wings.md): membrane, feathered and flipper, built in code from measured proportions. LOOK ONLY:
## part types, genomes and `wing_info` (what the flight model reads) are untouched; only the meshes and their pose change.
##
## Each wing side is one mesh per material with three shapes: folded (the base mesh: the resting animal, wrapped on its own
## body surface), half and spread (blend shapes), so folding costs no extra draw call. `set_fold` picks the pose.
##
## A wing is described as a 2D planform and mapped to 3D twice. Spread: (a, b) = metres out from the shoulder and back, on a
## nearly flat plane in the part frame (+X out, +Y up, +Z forward). Folded: (a, b) = metres back along the body and down the
## flank, placed on the body surface by `Body.point`.

## Look by creature name (look-only); any other creature gets the look of its part type.
const PlaneadorLook := preload("res://creature/planeador_look.gd")
const BY_NAME := {"Aceitera": "flipper"}
const BY_TYPE := {"wing_glider": "membrane", "wing_flap": "membrane", "wing_vane": "feather"}
const DOWN_SHARE := {"membrane": .5}      ## share of a beat on the downstroke (bat.glb); others keep LocoWing.DOWNSTROKE
const FLEX := {"membrane": .35, "feather": .18, "flipper": 0.0}   ## partial fold on the upstroke (bat: reach 0.64)


static func look(creature_name: String, type: String) -> String:
	if not BY_TYPE.has(type) or OS.get_environment("CPORE_OLD_WINGS") == "1":   # 1: the old sails, for before/after pictures
		return ""                                   # insect sails keep their own builder
	if creature_name == PlaneadorLook.NAME:
		return PlaneadorLook.wing_variant()
	return BY_NAME.get(creature_name, BY_TYPE[type])


## f: 0 = spread, 1 = folded against the body.
static func set_fold(wing: Node3D, f: float) -> void:
	if not wing.has_meta("wing_meshes"):
		return
	f = clampf(f, 0.0, 1.0)
	var half := 2.0 * (1.0 - f) if f > .5 else 2.0 * f
	var spread := 0.0 if f > .5 else 1.0 - 2.0 * f
	for m in wing.get_meta("wing_meshes"):
		var mi := m as MeshInstance3D
		mi.set_blend_shape_value(0, half)
		mi.set_blend_shape_value(1, spread)


static func set_fold_all(creature, f: float) -> void:
	for e in creature.parts:
		if e.hooks.has("wing"):
			set_fold(e.hooks.wing, f)


## The body as the folded wing sees it: the surface at a distance back from the shoulder and a distance down the flank.
class Body:
	var c                       ## the Creature (rest, rad, anchor)
	var side := 1.0
	var s0 := 0.0               ## arc length of the shoulder from the tail end
	var arc := PackedFloat32Array()
	var th0 := .5               ## angle from the top of the back where the folded wing starts
	var th_max := 1.9
	var r_min := .05
	var prof := {}               ## a look's own body surface (planeador_look.gd), empty for the plain body
	var tail_dir := Vector3(0, 0, -1)

	func _init(creature, t: float, sg: float, top_angle: float) -> void:
		c = creature
		side = sg
		th0 = top_angle
		var spine = c.get_meta("look_body").c if c.has_meta("look_body") else c.rest
		var n: int = spine.size()
		arc.resize(n)
		for i in range(1, n):
			arc[i] = arc[i - 1] + (spine[i] as Vector3).distance_to(spine[i - 1])
		var f := clampf(t, 0.0, 1.0) * (n - 1)
		var i0 := mini(int(f), n - 2)
		s0 = lerpf(arc[i0], arc[i0 + 1], f - i0)
		var max_r := 0.0
		if c.has_meta("look_body"):
			prof = c.get_meta("look_body")
		for r in (prof.r if not prof.is_empty() else c.rad):
			max_r = maxf(max_r, float(r))
		r_min = max_r * .55
		tail_dir = ((c.rest[0] as Vector3) - (c.rest[mini(6, n - 1)] as Vector3)).normalized()

	func t_at(s: float) -> float:
		var n := arc.size()
		for i in range(1, n):
			if arc[i] >= s:
				var k := (s - arc[i - 1]) / maxf(arc[i] - arc[i - 1], 1e-6)
				return (i - 1 + clampf(k, 0.0, 1.0)) / (n - 1)
		return 1.0

	func radius(t: float) -> float:
		var rads = c.rad if prof.is_empty() else prof.r
		var f: float = t * (rads.size() - 1)
		var i: int = mini(int(f), rads.size() - 2)
		return lerpf(rads[i], rads[i + 1], f - i)

	## Creature-space point `lift` metres off the skin, `along` metres behind the shoulder, `down` metres down the flank;
	## a negative `down` rises straight up over the back (the raised elbow of a folded membrane wing).
	func point(along: float, down: float, lift: float) -> Vector3:
		var s := s0 - along
		var end := arc[arc.size() - 1] * .06          # the last few centimetres of the tail are a tip: go straight on from there
		var over := maxf(end - s, 0.0)
		var t := t_at(maxf(s, end))
		var th := clampf(th0 + maxf(down, 0.0) / maxf(radius(t), r_min), .08, th_max)
		var a: Dictionary = c.anchor(t, side * th) if prof.is_empty() else PlaneadorLook.surface(prof, t, side * th)
		var p: Vector3 = a["p"] + (a["n"] as Vector3) * lift + Vector3(0, maxf(-down, 0.0), 0)
		if over > 0.0:
			p += tail_dir * over
		# the two wings never cross the midline
		p.x = side * maxf(p.x * side, .006 + lift * .5)
		return p

	## Push a creature-space point out of the body by at least `gap`.
	func outside(p: Vector3, gap: float) -> Vector3:
		var best := 1e9
		var bi := 0
		var centres = c.rest if prof.is_empty() else prof.c
		var rads = c.rad if prof.is_empty() else prof.r
		for i in range(0, centres.size()):
			var d := p.distance_squared_to(centres[i])
			if d < best:
				best = d
				bi = i
		var v: Vector3 = p - (centres[bi] as Vector3)
		var tall := 1.0 if prof.is_empty() else float(prof.ru[bi] if v.y > 0.0 else prof.rd[bi])
		v.y /= tall
		var need: float = float(rads[bi]) * 1.06 + gap
		if v.length() >= need:
			return p
		v = (v.normalized() if v.length() > 1e-4 else Vector3(side, .5, 0).normalized()) * need
		v.y *= tall
		return (centres[bi] as Vector3) + v


## One growing mesh: a list of vertices per pose, built by running the same generator once per pose.
class Sheet:
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()

	func add(p: Vector3, color := Color(0, 0, 0, 1), tex := Vector2.ZERO) -> int:
		pos.append(p)
		col.append(color)
		uv.append(tex)
		return pos.size() - 1

	## rows x cols grid of vertices already added from `first`.
	func grid(first: int, rows: int, cols: int) -> void:
		for i in rows - 1:
			for j in cols - 1:
				var k := first + i * cols + j
				idx.append_array([k, k + 1, k + cols, k + 1, k + cols + 1, k + cols])

	func tube(points: Array, radii: Array) -> void:
		var g := CreatureGeo.sweep(points, radii)
		var base := pos.size()
		for p in g.pos:
			add(p)
		for i in g.idx:
			idx.append(base + i)

	func geo() -> CreatureGeo:
		var g := CreatureGeo.new()
		g.pos = pos
		g.idx = idx
		g.compute_vertex_normals()
		return g


## The generator's context for one pose: joints in planform metres and the mapping to part space.
class Pose:
	var folded := 0.0          ## 0 spread, .5 half, 1 folded
	var j := {}                ## joint name -> Vector2 (planform)
	var map: Callable          ## (Vector2 planform, float lift) -> Vector3 part space
	var span := 1.0
	var chord := .3
	var depth := .2            ## folded: metres down the flank the wing may cover
	var fl := 1.0              ## folded length
	var tip_r := .1            ## scale of bone radii


static func build(creature, entry: Node3D, style: String, part: Dictionary, sg: int, shoulder_t: float) -> void:
	var wing: Node3D = entry.get_meta("wing")
	var info: Dictionary = entry.get_meta("wing_info").duplicate()
	info["down"] = DOWN_SHARE.get(style, .58)
	info["flex"] = FLEX[style]
	entry.set_meta("wing_info", info)
	if wing.has_meta("vanes"):
		wing.remove_meta("vanes")
	for ch in wing.get_children():
		wing.remove_child(ch)
		ch.free()
	for ch in entry.get_children():               # the old shoulder ball
		if ch != wing:
			entry.remove_child(ch)
			ch.free()
	var xf := entry.transform
	var inv := xf.affine_inverse()
	var top := .42 if style != "flipper" else float(part.get("ang", 1.25)) - .12
	var deep: bool = creature.has_meta("look_body")
	if deep:
		top = .72                                       # the deeper chest: the folded wing lies on the flank, not on top of the back
	var body := Body.new(creature, shoulder_t, float(sg), top)
	body.th_max = 1.75 if style == "flipper" else 1.6     # folded wings stay above the hips
	var shoulder: Vector3 = xf.origin
	var max_r := 0.0
	for r in creature.rad:
		max_r = maxf(max_r, float(r))
	if creature.has_meta("look_body"):
		max_r = 0.0
		for r in creature.get_meta("look_body").r:
			max_r = maxf(max_r, float(r))
	var span: float = info.span
	var chord: float = info.chord
	var behind := body.s0
	var fl := clampf(span * .48, .05, behind + .2 * span)
	if creature.has_meta("look_body"):
		fl = behind + PlaneadorLook.FOLD_PAST_TAIL
	var depth := clampf(fl * .34, .03, max_r * 1.9)
	var poses := []
	for f in [1.0, .5, 0.0]:                       # base (folded) first, then the two blend shapes
		var ps := Pose.new()
		ps.folded = f
		ps.span = span
		ps.chord = chord
		ps.fl = fl
		ps.depth = depth
		ps.tip_r = minf(.012 * span, max_r * .36)
		var flat := func(q: Vector2, lift: float) -> Vector3:
			var camber := .05 * q.x + .05 * chord * sin(PI * clampf(q.y / maxf(chord * 1.4, 1e-4), 0.0, 1.0))
			return Vector3(q.x, camber + lift, -q.y)
		var wrapped := func(q: Vector2, lift: float) -> Vector3:
			return inv * body.point(q.x, maxf(q.y, -.01) if style == "feather" else (q.y * .4 if deep and q.y < 0.0 else q.y), .012 + lift)
		if f == 1.0:
			ps.map = wrapped
		elif f == 0.0:
			ps.map = flat
		else:
			ps.map = flat      # the half pose: flexed joints on the flat plane, then drawn halfway to the folded one below
		ps.j = _joints(style, f, ps)
		poses.append(ps)
	var sheets := []
	for ps in poses:
		var made: Array
		match style:
			"membrane":
				made = _membrane(ps, part)
			"feather":
				made = _feathers(ps, part)
			_:
				made = _flipper(ps)
		sheets.append(made)
	var mats = creature.materials
	var materials: Array
	match style:
		"membrane":
			materials = [mats.membrane, mats.skin2]
		"feather":
			materials = [mats.feather, mats.skin2]
		_:
			materials = [mats.feather]
	var nodes := []
	var off: Vector3 = shoulder
	for m in materials.size():
		var folded: Sheet = sheets[0][m]
		var half: Sheet = sheets[1][m]
		var spread: Sheet = sheets[2][m]
		# The half pose sits between its flat flexed shape and the folded one, outside the body.
		for i in half.pos.size():
			var p := half.pos[i].lerp(folded.pos[i], .45)
			half.pos[i] = inv * body.outside(xf * p, .012)
		# The spread wing's inner trailing feathers or skin would lie inside the back and hips: lift them onto the skin.
		for i in spread.pos.size():
			spread.pos[i] = inv * body.outside(xf * spread.pos[i], .02)
		var base := folded.geo()
		base.skin.resize(base.pos.size() * 4)
		for i in base.pos.size():          # pattern coordinate from the spread wing, so markings do not swim when it folds
			var q := spread.pos[i] + off
			if materials[m] == mats.skin2:    # arm and fingers: one even, darker skin tone (no pattern along a thin bone)
				q = Vector3.ZERO
			base.skin[i * 4] = q.x
			base.skin[i * 4 + 1] = q.y
			base.skin[i * 4 + 2] = q.z
			base.skin[i * 4 + 3] = .42 if materials[m] == mats.membrane else 1.0
		var arrays := base.to_arrays()
		arrays[Mesh.ARRAY_COLOR] = folded.col
		arrays[Mesh.ARRAY_TEX_UV] = folded.uv
		var mesh := ArrayMesh.new()
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		var shapes := []
		var box := base.aabb()
		for k in [half, spread]:
			mesh.add_blend_shape("Half" if k == half else "Spread")
			var g: CreatureGeo = k.geo()
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = g.pos
			shape[Mesh.ARRAY_NORMAL] = g.nrm
			shapes.append(shape)
			box = box.merge(g.aabb())
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, CreatureGeo.SURFACE_FLAGS)
		var mi := MeshInstance3D.new()
		mi.name = "wing_%s_%d" % [style, m]
		mi.mesh = mesh
		mi.material_override = materials[m]
		mi.custom_aabb = box.grow(.05)             # culling must cover the spread wing, not only the folded base
		wing.add_child(mi)
		nodes.append(mi)
	wing.set_meta("wing_meshes", nodes)


# ---------------------------------------------------------------- joints

static func _joints(style: String, f: float, ps: Pose) -> Dictionary:
	var L := ps.span
	var j := {}
	if style == "flipper":
		return j
	if f == 1.0:
		var F := ps.fl
		var D := ps.depth
		var at := func(a: float, d: float) -> Vector2: return Vector2(a * F, d * D)
		if style == "membrane":
			j = {"S": at.call(0, 0), "E": at.call(.38, -1.15), "W": at.call(-.04, -.1), "T1": at.call(1.05, -.05), "T2": at.call(.96, .42),
				"T3": at.call(.82, .76), "T4": at.call(.62, 1.0), "H": at.call(.42, .9), "P": at.call(.16, -.5)}
		else:
			j = {"S": at.call(0, 0), "E": at.call(.36, .38), "W": at.call(-.06, .12), "M": at.call(.12, .18)}
		return j
	# Flat poses, in units of the half-span. z: chord scale (membrane proportions are deeper than the genome's breadth).
	var z := 1.0
	var k := {}
	if style == "membrane":
		z = clampf(ps.chord / L / .48, .55, 1.1)
		if f == 0.0:
			k = {"S": [0, 0], "E": [.135, .055], "W": [.405, -.02], "T1": [.99, .17], "T2": [.84, .52], "T3": [.59, .70], "T4": [.30, .65], "H": [.02, .52], "P": [.19, -.10]}
		else:
			k = {"S": [0, 0], "E": [.10, .14], "W": [.27, .01], "T1": [.74, .34], "T2": [.55, .55], "T3": [.36, .66], "T4": [.18, .60], "H": [.02, .5], "P": [.13, -.03]}
	else:
		if f == 0.0:
			k = {"S": [0, 0], "E": [.14, .06], "W": [.40, -.01], "M": [.55, .02]}
		else:
			k = {"S": [0, 0], "E": [.10, .13], "W": [.27, .0], "M": [.39, .06]}
	for n in k:
		j[n] = Vector2(float(k[n][0]) * L, float(k[n][1]) * L * z)
	return j


# ---------------------------------------------------------------- membrane

## A finger or rib from the wrist to a tip, with a slight bow.
static func _rib(w: Vector2, tip: Vector2, t: float, bow: float) -> Vector2:
	var d := tip - w
	return w + d * t + Vector2(-d.y, d.x) * (-bow * sin(PI * t))


static func _membrane(ps: Pose, part: Dictionary) -> Array:
	var skin := Sheet.new()
	var bone := Sheet.new()
	var j := ps.j
	var W: Vector2 = j.W
	var fold := ps.folded
	var place := func(q: Vector2, lift: float) -> Vector3: return ps.map.call(q, lift)
	var tips: Array = [j.T1, j.T2, j.T3, j.T4]
	var count := clampi(int(part.get("wing", {}).get("spars", 4)), 2, 4)
	if count < 4:
		tips = [j.T1, j.T2, j.T4] if count == 3 else [j.T1, j.T4]
	var NA := 11
	var NB := 9
	var bow := .05 if fold < 1.0 else .02
	var sag := ps.span * .018 if fold == 0.0 else 0.0
	var pleat := ps.span * .006 * fold
	# Panels between neighbouring fingers, the outer edge scalloped.
	for i in tips.size() - 1:
		var first := skin.pos.size()
		var gap: float = (tips[i] as Vector2).distance_to(tips[i + 1])
		for a in NA:
			var t := float(a) / (NA - 1)
			for b in NB:
				var u := float(b) / (NB - 1)
				var q := _rib(W, tips[i], t, bow).lerp(_rib(W, tips[i + 1], t, bow), u)
				var pull := sin(PI * u) * pow(t, 3.0) * .22 * gap
				if fold < 1.0:
					q -= (q - W).normalized() * pull
				var lift := -sag * sin(PI * u) * t + pleat * absf(sin(PI * u * 3.0)) * t + .0015 * i
				skin.add(place.call(q, lift), Color(0, 0, 0, 1), Vector2(u, t))
		skin.grid(first, NA, NB)
	# The panel from the last finger to the flank, hung under the arm.
	var arm := [W, j.E, j.S]
	var on_arm := func(u: float) -> Vector2:
		return (arm[0] as Vector2).lerp(arm[1], u * 2.0) if u < .5 else (arm[1] as Vector2).lerp(arm[2], u * 2.0 - 1.0)
	var last: Vector2 = tips[tips.size() - 1]
	var first2 := skin.pos.size()
	var NS := 13
	for a in NA:
		var t := float(a) / (NA - 1)
		for b in NS:
			var u := float(b) / (NS - 1)
			var top: Vector2 = on_arm.call(u)
			var bottom := _rib(W, last, 1.0, 0.0).lerp(j.H, u)
			if fold < 1.0:
				bottom = bottom.lerp(top, .2 * sin(PI * u))
			var q: Vector2 = top.lerp(bottom, t)
			if u < 1e-3:
				q = _rib(W, last, t, bow)
			skin.add(place.call(q, -sag * sin(PI * u) * t + pleat * absf(sin(PI * u * 3.0)) * t + .006), Color(0, 0, 0, 1), Vector2(u, t))
	skin.grid(first2, NA, NS)
	# The skin in front of the elbow (shoulder to wrist).
	var first3 := skin.pos.size()
	for a in 5:
		var t := float(a) / 4.0
		for b in NS:
			var u := float(b) / (NS - 1)
			var inner: Vector2 = on_arm.call(u)
			var front: Vector2 = W.lerp(j.P, u * 2.0) if u < .5 else (j.P as Vector2).lerp(j.S, u * 2.0 - 1.0)
			skin.add(place.call(inner.lerp(front, t), .007), Color(0, 0, 0, 1), Vector2(u, t))
	skin.grid(first3, 5, NS)
	# Bones: upper arm, forearm, fingers, thumb claw.
	var R := ps.tip_r
	var lift_bone := R * .7 + .004
	var line := func(a: Vector2, b: Vector2, n: int, bend: float) -> Array:
		var out := []
		for i in n:
			out.append(place.call(_rib(a, b, float(i) / (n - 1), bend), lift_bone))
		return out
	bone.tube(line.call(j.S, j.E, 6, 0.0), [R * 2.1, R * 1.5, R * 1.25, R * 1.15, R * 1.15, R * 1.3])
	bone.tube(line.call(j.E, W, 7, .02), [R * 1.3, R * 1.0, R * .85, R * .8, R * .8, R * .85, R * 1.05])
	for i in tips.size():
		bone.tube(line.call(W, tips[i], 9, bow), [R * .75, R * .62, R * .52, R * .45, R * .39, R * .33, R * .27, R * .2, R * .1])
	var hook := W + Vector2(ps.span * .025, -ps.span * .06) if fold < 1.0 else W + Vector2(-ps.fl * .1, -ps.depth * .05)
	bone.tube([place.call(W, lift_bone), place.call(W.lerp(hook, .65), lift_bone + R), place.call(hook, lift_bone - R * .5)], [R * .7, R * .45, R * .06])
	return [skin, bone]


# ---------------------------------------------------------------- feathers

## One feather blade from `root` toward `dir` (planform): rounded, with a raised shaft; `slot` narrows its outer half.
static func _feather(sheet: Sheet, ps: Pose, root: Vector2, dir: Vector2, length: float, width: float, lift: float, color: Color, slot := 0.0, rows := 8) -> void:
	var d := dir.normalized()
	var n := Vector2(-d.y, d.x)
	var first := sheet.pos.size()
	for i in rows:
		var s := float(i) / (rows - 1)
		var w := width * minf(1.0, .5 + s * 3.0) * sqrt(maxf(.03, 1.0 - pow(maxf(0.0, (s - .68) / .32), 2.0)))
		w *= 1.0 - slot * smoothstep(.42, .62, s)
		var bend := n * (.035 * length * sin(PI * s * .8))
		var centre := root + d * (length * s) + bend
		var tint := Color(clampf(color.r + .22 * smoothstep(.55, 1.0, s), 0.0, 1.0), color.g * (1.0 - .5 * s), color.b, 1.0)
		for k in 3:
			var side := float(k - 1)
			sheet.add(ps.map.call(centre + n * (w * .5 * side), lift + (.0028 if k == 1 else 0.0) * (1.0 - s) + s * .0012), tint, Vector2(side, s))
	sheet.grid(first, rows, 3)


static func _feathers(ps: Pose, part: Dictionary) -> Array:
	var vane := Sheet.new()
	var arm := Sheet.new()
	var j := ps.j
	var L := ps.span
	var C := ps.chord
	var fold := ps.folded
	var folded := fold == 1.0
	var F := ps.fl
	var D := ps.depth
	var layer := maxf(.004, .0022 * L)
	# directions: spread = angle from "back" toward "out"; folded = angle from "back along the body" toward "down"
	var dir := func(spread_deg: float, folded_deg: float) -> Vector2:
		if folded:
			return Vector2(cos(deg_to_rad(folded_deg)), sin(deg_to_rad(folded_deg)))
		var a := deg_to_rad(spread_deg * (1.0 if fold == 0.0 else .65))
		return Vector2(sin(a), cos(a))
	var back := func(q: Vector2, frac: float) -> Vector2:      # a point `frac` chords behind the arm line
		return q + (Vector2(0, frac * D * 1.4) if folded else Vector2(0, frac * C))
	var width := func(w: float) -> float: return minf(w, D * .42) if folded else w
	var S: Vector2 = j.S
	var E: Vector2 = j.E
	var W: Vector2 = j.W
	var M: Vector2 = j.M
	# primaries: from the hand, turning from "back" at the wrist to "out" at the tip; the outer ones are slotted
	var np := 3 + clampi(int(part.get("wing", {}).get("spars", 5)), 1, 5)
	var tip_len := L - .55 * L
	for i in np:
		var u := float(i) / (np - 1)
		var root: Vector2 = back.call(W.lerp(M, u), .06)
		var length := lerpf(C * .92, tip_len, pow(u, 1.4))
		if folded:
			length = lerpf(F * .6, F * .96, u) - root.x
		var w: float = width.call(lerpf(C * .19, C * .15, u))
		_feather(vane, ps, root, dir.call(lerpf(14.0, 88.0, pow(u, 1.15)), lerpf(13.0, 1.0, u)), length, w, layer * (.2 + .25 * u), Color(1.0, 0, .78 - .14 * (i % 2), 1) if folded else Color(.72, 0, .9 - .12 * (i % 2), 1), .5 if i >= np - 6 and not folded else 0.0, 10)
	# secondaries along the forearm, tertials along the upper arm
	var ns := 11
	for i in ns:
		var u := float(i) / (ns - 1)
		var root: Vector2 = back.call(E.lerp(W, u), .1)
		var length := F * lerpf(.72, .62, u) if folded else C * lerpf(.86, .9, u)
		_feather(vane, ps, root, dir.call(lerpf(-2.0, 10.0, u), lerpf(20.0, 14.0, u)), length, width.call(E.distance_to(W) / ns * 1.7 if not folded else D * .34), layer * (1.1 - .3 * u), Color(.68 if folded else .42, .06, 1.0 - .18 * (i % 2), 1))
	for i in 5:
		var u := float(i) / 5.0
		var root: Vector2 = back.call(S.lerp(E, u), .1)
		var length := F * lerpf(.5, .66, u) if folded else C * lerpf(.6, .84, u)
		_feather(vane, ps, root, dir.call(lerpf(-12.0, -3.0, u), lerpf(30.0, 22.0, u)), length, width.call(S.distance_to(E) / 5.0 * 1.9 if not folded else D * .34), layer * (1.5 - .25 * u), Color(.35, .1, 1.0 - .1 * (i % 2), 1))
	# the leading line shoulder -> wrist -> hand
	var line := func(u: float) -> Vector2:
		if u < .36:
			return S.lerp(E, u / .36)
		if u < .80:
			return E.lerp(W, (u - .36) / .44)
		return W.lerp(M, (u - .80) / .20)
	# greater coverts: a band of short feathers over the roots of the flight feathers
	var ng := 20
	for i in ng:
		var u := float(i) / (ng - 1)
		var root: Vector2 = back.call(line.call(u), .08)
		var length := F * .24 if folded else C * .46 * (1.0 - .35 * smoothstep(.8, 1.0, u))
		_feather(vane, ps, root, dir.call(lerpf(-4.0, 55.0, smoothstep(.55, 1.0, u)), 24.0), length, width.call(L * .055 if not folded else D * .26), layer * 2.1 + .0002 * (i % 2), Color(.05, .45, 1.0 - .1 * (i % 2), 1), 0.0, 5)
	# small coverts: one soft sheet over the arm, its trailing edge scalloped
	var first := vane.pos.size()
	var NU := 41
	var NV := 5
	for i in NV:
		var v := float(i) / (NV - 1)
		for k in NU:
			var u := float(k) / (NU - 1)
			var scallop := .06 * absf(sin(PI * u * 13.0)) - .06
			var depth_c := (.40 + scallop) * (1.0 - .55 * smoothstep(.78, 1.0, u)) * (.55 if folded else 1.0)   # folded: leave the paler covert band and the dark flight feathers showing
			var q: Vector2 = back.call(line.call(u), lerpf(-.07, depth_c, v))
			vane.add(ps.map.call(q, layer * 3.0 + layer * sin(PI * v) * .9), Color(.18 + .1 * v, .0, 1.06 - .2 * v, 1), Vector2(sin(u * PI * 26.0) * .7, v * .7))
	vane.grid(first, NV, NU)
	# the alula
	_feather(vane, ps, W, dir.call(72.0, 8.0), C * .34 if not folded else F * .12, width.call(C * .09), layer * 3.8, Color(.7, 0, .8, 1), 0.0, 5)
	# arm under the coverts: thickness along the leading edge
	var R := ps.tip_r * 1.25
	var pts := []
	for i in 12:
		pts.append(ps.map.call(back.call(line.call(float(i) / 11.0), -.02), layer * 2.4))
	arm.tube(pts, [R * 1.8, R * 1.6, R * 1.4, R * 1.3, R * 1.1, R * 1.0, R * .9, R * .85, R * .95, R * .7, R * .5, R * .2])
	return [vane, arm]


# ---------------------------------------------------------------- flipper

## A short stiff paddle with a thick leading edge, covered in small scale-like feathers (a penguin's way).
static func _flipper(ps: Pose) -> Array:
	var sheet := Sheet.new()
	var fold := ps.folded
	var length := ps.span * 1.55      # visual length (starting value; the flight model's span is untouched)
	var width := length * .4
	var axis: Vector2
	if fold == 1.0:
		axis = Vector2(cos(deg_to_rad(48.0)), sin(deg_to_rad(48.0)))       # held down and back along the flank
	else:
		var a := deg_to_rad(76.0 if fold == 0.0 else 60.0)                 # out, a little swept
		axis = Vector2(sin(a), cos(a))
	var across := Vector2(-axis.y, axis.x)
	if fold < 1.0:
		across = Vector2(-axis.y, axis.x) if axis.x >= 0.0 else Vector2(axis.y, -axis.x)
	var w_at := func(s: float) -> float:
		return width * minf(1.0, .62 + s * 1.8) * sqrt(maxf(.02, 1.0 - pow(maxf(0.0, (s - .5) / .5), 2.0))) * (1.0 - .22 * s)
	var at := func(s: float, v: float, lift: float) -> Vector3:          # v: -1 leading edge .. 1 trailing edge
		var q: Vector2 = axis * (length * s) + across * (float(w_at.call(s)) * .5 * v)
		return ps.map.call(q, lift)
	var thick := length * .045
	var NL := 14
	var NW := 7
	for face in [1.0, -1.0]:
		var first := sheet.pos.size()
		for i in NL:
			var s := float(i) / (NL - 1)
			for k in NW:
				var v := float(k) / (NW - 1) * 2.0 - 1.0
				var t := thick * (1.0 - .6 * s) * sqrt(maxf(0.0, 1.0 - v * v)) * (1.0 - .45 * maxf(v, 0.0))
				sheet.add(at.call(s, v, thick * .5 + face * t * .5), Color(.3 + .35 * maxf(-v, 0.0), 0.0 if face > 0.0 else .22, 1.0, 1), Vector2(v * .4, s * .5))
		sheet.grid(first, NL, NW)
	# rows of scale feathers on both faces, so neither side reads as a smooth plank
	for face in [1.0, -1.0]:
		for row in 5:
			var n := 5 - (1 if row > 2 else 0)
			for i in n:
				var v := (float(i) + .5 + .25 * (row % 2)) / (n + .25) * 2.0 - 1.0
				var s := .08 + .17 * row
				var root: Vector2 = axis * (length * s) + across * (float(w_at.call(s)) * .45 * v)
				var off := thick * (.5 + (1.0 - .5 * s) * sqrt(maxf(0.0, 1.0 - v * v * .8)) * .9)
				if face < 0.0:
					off = thick * .5 - (off - thick * .5) - .001
				_feather(sheet, ps, root, axis + across * (.12 * v), length * .2, width * .2, off, Color(.22 + .1 * (row % 2), 0.0 if face > 0.0 else .18, .9 + .14 * ((i + row) % 2), 1), 0.0, 4)
	return [sheet]
