extends RefCounted
## The Planeador's second pass (docs/briefs/wings.md, owner 2026-12-22 "significant improvements"): a keeled chest, a neck, a shaped
## beak with a gape line, a tail fan and feathered thighs, proportions from the eagle (spread, head, beak, tail) and the grey heron
## (neck, long beak, folded rest). LOOK ONLY: the genome, the spine arrays (rest, rad), the leg chains and everything the sim or the
## flight model reads are untouched; only the body tube's vertices, the parts' meshes and their mounting points change.

const NAME := "Planeador"
## t along the spine (0 tail tip, 1 head tip): radius m, lift of the centre m, upper and lower radius factors.
const PROFILE := [
	[0.00, .022, .012, 1.0, 1.0], [0.15, .034, .008, 1.0, 1.0], [0.30, .062, .000, .95, 1.05], [0.45, .100, -.006, .92, 1.18],
	[0.58, .114, -.004, .94, 1.30], [0.70, .096, .012, .96, 1.22], [0.79, .054, .050, 1.0, 1.0], [0.87, .042, .088, 1.0, 1.0],
	[0.935, .060, .100, 1.0, 1.0], [1.00, .056, .096, 1.0, 1.0]]
const WIDTH := .92
const SHOULDER_T := .64
const SHOULDER_ANG := .95
const TAIL_SHORT := .5            ## the visual tail stem is this share of the spine's (the fan does the rest)
const TAIL_FROM := .30
const FOLD_PAST_TAIL := .15        ## folded wing tips end this far behind the spine's tail end, over the tail fan
const BEAK := Color("d9992e")
const BEAK_TIP := Color("4a3420")
const GAPE := Color("24150f")


static func active(genome: Dictionary) -> bool:
	return str(genome.get("name", "")) == NAME and OS.get_environment("CPORE_OLD_WINGS") != "1"


## "feather" (recommended) or "membrane".
static func wing_variant() -> String:
	return "membrane" if OS.get_environment("CPORE_PLAN_WING") == "membrane" else "feather"


## "hook" (raptor) or "long" (heron).
static func beak_variant() -> String:
	return "long" if OS.get_environment("CPORE_PLAN_BEAK") == "long" else "hook"


static func _row(t: float) -> Array:
	for i in range(1, PROFILE.size()):
		if t <= PROFILE[i][0]:
			var a: Array = PROFILE[i - 1]
			var b: Array = PROFILE[i]
			var k: float = smoothstep(0.0, 1.0, (t - a[0]) / (b[0] - a[0])) * .5 + .5 * (t - a[0]) / (b[0] - a[0])
			return [t, lerpf(a[1], b[1], k), lerpf(a[2], b[2], k), lerpf(a[3], b[3], k), lerpf(a[4], b[4], k)]
	return PROFILE[-1]


## Moves the body tube's vertices onto the new profile (same topology, UVs and bone weights) and leaves the profile on the creature.
static func shape(c, geo: CreatureGeo) -> void:
	var ns: int = c.NS
	var rn: int = c.RN
	var nc: int = c.NC
	var last: int = nc + int(c.NSP) - 1
	var centre := PackedVector3Array()
	var r := PackedFloat32Array()
	var ru := PackedFloat32Array()
	var rd := PackedFloat32Array()
	for i in ns:
		var k: int = clampi(i, nc, last)
		var row := _row(float(k) / (ns - 1))
		var p: Vector3 = c.rest[k] + Vector3(0, row[2], 0)
		var stem: int = int(round(TAIL_FROM * (ns - 1)))
		if k < stem:
			p.z = lerpf(float(c.rest[stem].z), p.z, TAIL_SHORT)
		var rr: float = row[1]
		if i != k:                                    # the rounded end caps
			var d := 1 if i > k else -1
			var out: Vector3 = ((c.rest[k] as Vector3) - (c.rest[k - d] as Vector3)).normalized()
			var ph := float(absi(i - k)) / nc * PI / 2
			p += out * rr * sin(ph)
			rr = maxf(.004, rr * cos(ph))
		centre.append(p)
		r.append(rr)
		ru.append(row[3])
		rd.append(row[4])
	var prof := {"c": centre, "r": r, "ru": ru, "rd": rd}
	c.set_meta("look_body", prof)
	for i in ns:
		for j in rn:
			var k := i * rn + j
			var ang := float(j) / rn * TAU
			var side := signf(geo.pos[k].x) if absf(geo.pos[k].x) > 1e-5 else 0.0
			var u := _up(centre, i)
			var cs := cos(ang)
			geo.pos[k] = centre[i] + Vector3(side * absf(sin(ang)) * r[i] * WIDTH, 0, 0) + u * cs * r[i] * (ru[i] if cs > 0.0 else rd[i])
	geo.compute_vertex_normals()


static func _up(centre: PackedVector3Array, i: int) -> Vector3:
	var tg := (centre[mini(i + 1, centre.size() - 1)] - centre[maxi(i - 1, 0)]).normalized()
	return tg.cross(Vector3(1, 0, 0)).normalized()


## Point and normal on the new surface at spine parameter t and angle around the spine (0 = top, +pi/2 = +X flank).
static func surface(prof: Dictionary, t: float, ang: float) -> Dictionary:
	var centre: PackedVector3Array = prof.c
	var f := clampf(t, 0.0, 1.0) * (centre.size() - 1)
	var i := mini(int(f), centre.size() - 2)
	var k := f - i
	var p := centre[i].lerp(centre[i + 1], k)
	var r: float = lerpf(prof.r[i], prof.r[i + 1], k)
	var u := _up(centre, i).slerp(_up(centre, i + 1), k)
	var cs := cos(ang)
	var h: float = lerpf(prof.ru[i], prof.ru[i + 1], k) if cs > 0.0 else lerpf(prof.rd[i], prof.rd[i + 1], k)
	return {"p": p + Vector3(sin(ang) * r * WIDTH, 0, 0) + u * cs * r * h, "n": (Vector3(sin(ang) / WIDTH, 0, 0) + u * cs / h).normalized()}


## Where a part mounts on the new body (creature space), from where the old body had it.
static func place(c, type: String, sg: int, xf: Transform3D) -> Transform3D:
	var prof: Dictionary = c.get_meta("look_body")
	if type.begins_with("wing_"):
		var s := surface(prof, SHOULDER_T, sg * SHOULDER_ANG)
		xf.origin = s.p - (s.n as Vector3) * .014
	elif type == "ojo":
		var s := surface(prof, .925, sg * 1.02)
		xf.origin = s.p - (s.n as Vector3) * .008
	elif type == "pico":
		var tip: Vector3 = prof.c[prof.c.size() - 1]
		xf = Transform3D(Basis(), tip - Vector3(0, .006, .024))
	return xf


static func _mat(vertex := true, color := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = vertex
	m.albedo_color = color
	m.roughness = .42
	return m


static func _add(par: Node3D, geo: CreatureGeo, mat: Material, name: String) -> MeshInstance3D:
	geo.compute_vertex_normals()
	var mi := MeshInstance3D.new()
	mi.name = name
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geo.to_arrays(), [], {}, CreatureGeo.SURFACE_FLAGS)
	mi.mesh = mesh
	mi.material_override = mat
	mi.set_meta("geo", geo)
	par.add_child(mi)
	return mi


## One mandible: a swept tube narrowed sideways, horn-coloured with a darker tip.
static func _mandible(par: Node3D, pts: Array, radii: Array, hr: float, offset: Vector3, mat: Material, name: String) -> void:
	var path := []
	var rr := []
	for i in pts.size():
		path.append(Vector3(0, pts[i].x, pts[i].y) * hr - offset)
		rr.append(radii[i] * hr)
	var g := CreatureGeo.sweep(path, rr)
	var far: float = pts[-1].y
	var colors := PackedColorArray()
	for i in g.pos.size():
		var p: Vector3 = g.pos[i]
		g.pos[i] = Vector3(p.x * .7, p.y, p.z)
		var s := clampf((p.z + offset.z) / (far * hr), 0.0, 1.0)
		colors.append(BEAK.lerp(BEAK_TIP, smoothstep(.62, .95, s)))
	g.compute_vertex_normals()
	var arrays := g.to_arrays()
	arrays[Mesh.ARRAY_COLOR] = colors
	var mi := MeshInstance3D.new()
	mi.name = name
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, CreatureGeo.SURFACE_FLAGS)
	mi.mesh = mesh
	mi.material_override = mat
	par.add_child(mi)


## Replaces the plain cone with an upper and a lower mandible (the lower rides the jaw hook, so it still opens) and a dark gape line
## that runs back past the beak's base toward the eye. Pairs are (height, forward) in head radii.
static func beak(c, g: Node3D) -> void:
	var prof: Dictionary = c.get_meta("look_body")
	var hr: float = prof.r[c.NC + c.NSP - 1]
	var jaw: Node3D = g.get_meta("jaw") if g.has_meta("jaw") else g
	for n in g.find_children("*", "MeshInstance3D", true, false):
		n.get_parent().remove_child(n)
		n.free()
	if jaw.get_parent() != g and jaw != g:
		(jaw.get_parent() as Node3D).transform = Transform3D.IDENTITY
	jaw.transform = Transform3D(Basis(), Vector3(0, -.12, -.1) * hr)
	var long := beak_variant() == "long"
	var up := [Vector2(.14, -.55), Vector2(.14, .35), Vector2(.10, 1.35), Vector2(.02, 2.25), Vector2(-.05, 2.9)] if long else \
		[Vector2(.16, -.55), Vector2(.22, .25), Vector2(.22, .75), Vector2(.12, 1.12), Vector2(-.16, 1.32), Vector2(-.50, 1.30)]
	var upr := [.56, .42, .25, .12, .02] if long else [.66, .53, .40, .28, .15, .03]
	var lo := [Vector2(-.24, -.55), Vector2(-.22, .45), Vector2(-.16, 1.4), Vector2(-.10, 2.3), Vector2(-.07, 2.72)] if long else \
		[Vector2(-.30, -.55), Vector2(-.30, .25), Vector2(-.24, .7), Vector2(-.18, .98)]
	var lor := [.42, .28, .16, .08, .015] if long else [.46, .32, .18, .04]
	var mat := _mat()
	_mandible(g, up, upr, hr, Vector3.ZERO, mat, "beak_upper")
	_mandible(jaw, lo, lor, hr, jaw.position, mat, "beak_lower")
	var dark := _mat(false, GAPE)
	for side in [-1.0, 1.0]:
		var line := [Vector3(side * .86, -.20, -1.0), Vector3(side * .70, -.04, -.45), Vector3(side * .42, -.05, .3),
			Vector3(side * .24, -.07, 1.3 if long else .7), Vector3(side * .06, -.06, 2.5 if long else 1.05)]
		var path := line.map(func(p: Vector3) -> Vector3: return p * hr)
		_add(g, CreatureGeo.sweep(path, [.05 * hr, .075 * hr, .065 * hr, .05 * hr, .012 * hr]), dark, "gape%d" % int(side + 1))
		var nostril := CreatureGeo.ell(.035 * hr, .05 * hr, .14 * hr, side * .29 * hr, .42 * hr, .12 * hr)
		_add(g, nostril, dark, "nostril%d" % int(side + 1))


static func _blade(sheet, root: Vector3, dir: Vector3, side: Vector3, length: float, width: float, color: Color) -> void:
	var first: int = sheet.pos.size()
	for i in 7:
		var s := float(i) / 6.0
		var w := width * minf(1.0, .45 + s * 2.2) * sqrt(maxf(.05, 1.0 - pow(maxf(0.0, (s - .7) / .3), 2.0)))
		var tint := Color(clampf(color.r + .2 * smoothstep(.55, 1.0, s), 0.0, 1.0), color.g, color.b, 1.0)
		for k in 3:
			var x := float(k - 1)
			sheet.add(root + dir * length * s + side * w * .5 * x + Vector3(0, (.004 if k == 1 else 0.0) * (1.0 - s), 0), tint, Vector2(x, s))
	sheet.grid(first, 7, 3)


## The tail fan: nine feathers, closed at rest and opened with the wings (the same folded / half / spread shapes, so it follows
## `WingLooks.set_fold` without any code of its own). `sheet_type` is WingLooks.Sheet.
static func tail(c, sheet_type) -> void:
	var prof: Dictionary = c.get_meta("look_body")
	var t := .10
	var root: Vector3 = surface(prof, t, 0.0).p - Vector3(0, .012, 0)
	var sheets := []
	for half_angle in [9.0, 20.0, 36.0]:           # folded (base), half, spread
		var sh = sheet_type.new()
		for i in 9:
			var x := (i - 4) / 4.0
			var a := deg_to_rad(x * half_angle)
			var dir := Vector3(sin(a), -.06, -cos(a)).normalized()
			var side := Vector3(cos(a), 0, sin(a))
			_blade(sh, root + Vector3(x * .018, -.0012 * absf(i - 4) * 2.0, .02), dir, side, .30 - .06 * x * x, .054,
				Color(.3 + .12 * (i % 2), 0.0, 1.0, 1))
		sheets.append(sh)
	var base: CreatureGeo = sheets[0].geo()
	var arrays := base.to_arrays()
	arrays[Mesh.ARRAY_COLOR] = sheets[0].col
	arrays[Mesh.ARRAY_TEX_UV] = sheets[0].uv
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes := []
	var box := base.aabb()
	for k in [1, 2]:
		mesh.add_blend_shape("Half" if k == 1 else "Spread")
		var g: CreatureGeo = sheets[k].geo()
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = g.pos
		shape[Mesh.ARRAY_NORMAL] = g.nrm
		shapes.append(shape)
		box = box.merge(g.aabb())
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, CreatureGeo.SURFACE_FLAGS)
	var mi := MeshInstance3D.new()
	mi.name = "tail_fan"
	mi.mesh = mesh
	mi.material_override = c.materials.feather
	mi.custom_aabb = box.grow(.05)
	var holder := Node3D.new()
	holder.name = "plan_tail"
	holder.add_child(mi)
	c._attach(holder, t)
	for e in c.parts:                              # one wing carries the fan's fold
		if e.node.has_meta("wing") and (e.node.get_meta("wing") as Node3D).has_meta("wing_meshes"):
			var w: Node3D = e.node.get_meta("wing")
			w.set_meta("wing_meshes", (w.get_meta("wing_meshes") as Array) + [mi])
			break


## Feathered thighs over the thin upper legs, and a scaled shank.
static func leg(c, chain) -> void:
	var a: float = chain.upper_length
	var tuft := CreatureGeo.sweep([Vector3(0, .03, 0), Vector3(0, -a * .2, 0), Vector3(0, -a * .42, 0), Vector3(0, -a * .66, 0)],
		[.022, .032, .019, .004])
	var colors := PackedColorArray()
	for i in tuft.pos.size():
		var s := clampf(-tuft.pos[i].y / a, 0.0, 1.0)
		colors.append(Color(.05 + .15 * s, .25 * s, .95, 1))
	tuft.compute_vertex_normals()
	var arrays := tuft.to_arrays()
	arrays[Mesh.ARRAY_COLOR] = colors
	var uv := PackedVector2Array()
	for i in tuft.pos.size():
		uv.append(Vector2(atan2(tuft.pos[i].x, tuft.pos[i].z), clampf(-tuft.pos[i].y / a, 0.0, 1.0)))
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mi := MeshInstance3D.new()
	mi.name = "thigh_tuft"
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, CreatureGeo.SURFACE_FLAGS)
	mi.mesh = mesh
	mi.material_override = c.materials.feather
	chain.upper.add_child(mi)
