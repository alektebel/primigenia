extends RefCounted
## Procedural meshes of the lab (all in unit size, scaled by the instance). Vertex COLOR = tint (rgb) and baked occlusion / bend weight (a);
## UV.y = 0 root .. 1 tip for plants. No textures, no imported assets.

class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	func vert(p: Vector3, nrm: Vector3, col: Color, t: Vector2 = Vector2.ZERO) -> int:
		v.append(p)
		n.append(nrm)
		c.append(col)
		uv.append(t)
		return v.size() - 1
	func tri(a: int, b: int, d: int) -> void:
		idx.append_array([a, b, d])
	func quad(a: int, b: int, d: int, e: int) -> void:   # a b / d e as two rows (a-b bottom, d-e top)
		idx.append_array([a, b, d, d, b, e])
	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

# ---------------------------------------------------------------- plants

## A tuft of `blades` grass blades, unit height. Root points scatter in a 0.14 radius; each blade is 5 vertices (2 + 2 + 1).
static func tuft(blades: int, seed: int, width: float = 0.05) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	for i in blades:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.14
		var root := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var h := rng.randf_range(0.62, 1.0)
		var face := rng.randf() * TAU
		var side := Vector3(cos(face), 0, sin(face))
		var lean := Vector3(-side.z, 0, side.x) * rng.randf_range(0.05, 0.3) * h
		var tint := rng.randf_range(0.78, 1.0)
		var nrm := Vector3(lean.x, 1.0, lean.z).normalized()
		var w := width * rng.randf_range(0.8, 1.25)
		var phase := rng.randf()
		var c0 := Color(tint, tint, tint, phase)
		var i0 := b.vert(root - side * w, nrm, c0, Vector2(0, 0))
		var i1 := b.vert(root + side * w, nrm, c0, Vector2(1, 0))
		var mid := root + lean * 0.45 + Vector3(0, h * 0.5, 0)
		var i2 := b.vert(mid - side * w * 0.72, nrm, c0, Vector2(0, 0.5))
		var i3 := b.vert(mid + side * w * 0.72, nrm, c0, Vector2(1, 0.5))
		var tip := root + lean + Vector3(0, h, 0)
		var i4 := b.vert(tip, nrm, c0, Vector2(0.5, 1.0))
		b.quad(i0, i1, i2, i3)
		b.tri(i2, i3, i4)
	return b.mesh()

## Fireweed-like spike: stem plus a column of buds (rgb of the instance colour is the flower hue). COLOR.rgb is white for buds, green marks stem.
static func spike(buds: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var stem := Color(0.18, 0.40, 0.12, 0.0)
	var up := Vector3.UP
	var w := 0.012
	var i0 := b.vert(Vector3(-w, 0, 0), up, stem, Vector2(0, 0))
	var i1 := b.vert(Vector3(w, 0, 0), up, stem, Vector2(1, 0))
	var i2 := b.vert(Vector3(-w * 0.7, 0.55, 0), up, stem, Vector2(0, 0.55))
	var i3 := b.vert(Vector3(w * 0.7, 0.55, 0), up, stem, Vector2(1, 0.55))
	b.quad(i0, i1, i2, i3)
	# two leaves
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		var l0 := b.vert(Vector3(0, 0.12 + 0.08 * k, 0), up, stem, Vector2(0.5, 0.15))
		var l1 := b.vert(Vector3(s * 0.12, 0.2 + 0.08 * k, 0.02), up, stem, Vector2(0.5, 0.3))
		var l2 := b.vert(Vector3(s * 0.05, 0.16 + 0.08 * k, -0.02), up, stem, Vector2(0.5, 0.2))
		b.tri(l0, l1, l2)
	for i in buds:
		var t := float(i) / float(buds - 1)
		var y := 0.5 + 0.5 * t
		var size := lerpf(0.05, 0.022, t)
		var ang := rng.randf() * TAU
		var d := Vector3(cos(ang), 0, sin(ang))
		var ctr := Vector3(d.x * 0.012, y, d.z * 0.012)
		var col := Color(1, 1, 1, 1.0)
		var e0 := b.vert(ctr - d.cross(up) * size, d, col, Vector2(0, y))
		var e1 := b.vert(ctr + d.cross(up) * size, d, col, Vector2(1, y))
		var e2 := b.vert(ctr + up * size * 1.7 + d * 0.01, d, col, Vector2(0.5, y + 0.04))
		b.tri(e0, e1, e2)
	return b.mesh()

## Daisy / buttercup: short stem, `petals` petals around a centre (centre vertex COLOR.a = 2 so the shader paints it yellow).
static func daisy(petals: int) -> ArrayMesh:
	var b := MB.new()
	var stem := Color(0.2, 0.42, 0.14, 0.0)
	var up := Vector3.UP
	var i0 := b.vert(Vector3(-0.008, 0, 0), up, stem, Vector2(0, 0))
	var i1 := b.vert(Vector3(0.008, 0, 0), up, stem, Vector2(1, 0))
	var i2 := b.vert(Vector3(-0.006, 0.34, 0), up, stem, Vector2(0, 0.7))
	var i3 := b.vert(Vector3(0.006, 0.34, 0), up, stem, Vector2(1, 0.7))
	b.quad(i0, i1, i2, i3)
	var head := Vector3(0, 0.36, 0)
	var tilt := Vector3(0.0, 1.0, 0.25).normalized()
	var ctr := b.vert(head, tilt, Color(1, 1, 1, 2.0), Vector2(0.5, 0.75))
	for p in petals:
		var a0 := TAU * float(p) / float(petals)
		var a1 := TAU * (float(p) + 0.5) / float(petals)
		var a2 := TAU * (float(p) + 1.0) / float(petals)
		var pa := b.vert(head + Vector3(cos(a0), 0.05, sin(a0)) * 0.012, tilt, Color(1, 1, 1, 2.0), Vector2(0.5, 0.75))
		var pm := b.vert(head + Vector3(cos(a1), 0.0, sin(a1)) * 0.06, tilt, Color(1, 1, 1, 1.0), Vector2(0.5, 0.8))
		var pb := b.vert(head + Vector3(cos(a2), 0.05, sin(a2)) * 0.012, tilt, Color(1, 1, 1, 2.0), Vector2(0.5, 0.75))
		b.tri(pa, pm, pb)
	return b.mesh()

## Fern: `fronds` arching fronds of 4 segments, unit radius, COLOR.a = bend weight (tips move more).
static func fern(fronds: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	for f in fronds:
		var a := TAU * (float(f) + rng.randf() * 0.5) / float(fronds)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var len := rng.randf_range(0.7, 1.0)
		var rise := rng.randf_range(0.45, 0.75)
		var tint := rng.randf_range(0.8, 1.0)
		var prev_l := -1
		var prev_r := -1
		for s in 5:
			var t := float(s) / 4.0
			var pos := dir * (t * len) + Vector3(0, sin(t * PI * 0.85) * rise * 0.55 + t * 0.12 - t * t * 0.3, 0)
			var w := 0.16 * sin(minf(t * 3.1 + 0.25, PI)) * (1.0 - 0.25 * t)
			if s == 4:
				w = 0.0
			var col := Color(tint * lerpf(0.6, 1.0, t), tint * lerpf(0.7, 1.0, t), tint * lerpf(0.5, 0.9, t), t)
			var nr := Vector3(0, 1, 0)
			var l := b.vert(pos - side * w, nr, col, Vector2(0, t))
			var r := b.vert(pos + side * w, nr, col, Vector2(1, t))
			if prev_l >= 0:
				b.quad(prev_l, prev_r, l, r)
			prev_l = l
			prev_r = r
	return b.mesh()

# ---------------------------------------------------------------- trees

static func _ring(b: MB, y: float, r: float, seg: int, col: Color, off: Vector3 = Vector3.ZERO, tilt: float = 0.0) -> Array:
	var ids := []
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var d := Vector3(cos(a), 0, sin(a))
		var nrm := Vector3(d.x, tilt, d.z).normalized()
		ids.append(b.vert(off + Vector3(d.x * r, y, d.z * r), nrm, col, Vector2(float(i) / float(seg), y)))
	return ids

static func _tube(b: MB, y0: float, y1: float, r0: float, r1: float, seg: int, col0: Color, col1: Color, off0: Vector3 = Vector3.ZERO, off1: Vector3 = Vector3.ZERO) -> void:
	var a := _ring(b, y0, r0, seg, col0, off0)
	var c := _ring(b, y1, r1, seg, col1, off1)
	for i in seg:
		var j := (i + 1) % seg
		b.quad(a[i], a[j], c[i], c[j])

## Conifer, unit height (trunk to 0.3, boughs from 0.08 to 1). `tiers` drooping skirts of `seg` points; the skirt edge alternates 1.0 / 0.72.
## COLOR.a = baked light: bough tips 1, under-skirt and trunk side 0.3.
static func fir(tiers: int, seg: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var bark := Color(0.34, 0.22, 0.14, 0.45)
	_tube(b, 0.0, 0.34, 0.022, 0.008, 6, bark, bark)
	for t in tiers:
		var f := float(t) / float(maxi(tiers - 1, 1))                   # 0 bottom .. 1 top
		var ybot := lerpf(0.1, 0.78, f)
		var ytop := ybot + lerpf(0.28, 0.2, f)
		var rad := lerpf(0.23, 0.07, f) * rng.randf_range(0.92, 1.08)
		var tone := rng.randf_range(0.85, 1.0)
		var apex := b.vert(Vector3(0, ytop, 0), Vector3(0, 1, 0), Color(tone, tone, tone, 0.95), Vector2(0.5, ytop))
		var edge: Array = []
		var under: Array = []
		for i in seg:
			var a := TAU * float(i) / float(seg)
			var rr := rad * (1.0 if i % 2 == 0 else rng.randf_range(0.66, 0.78))
			var dy := -0.035 * (1.0 if i % 2 == 0 else 0.4)
			var d := Vector3(cos(a), 0, sin(a))
			var nrm := Vector3(d.x, rad / maxf(ytop - ybot, 0.05) * 0.55, d.z).normalized()
			edge.append(b.vert(Vector3(d.x * rr, ybot + dy, d.z * rr), nrm, Color(tone, tone, tone, 0.8), Vector2(float(i) / float(seg), ybot)))
			under.append(b.vert(Vector3(d.x * rr, ybot + dy, d.z * rr), Vector3(d.x * 0.4, -0.9, d.z * 0.4).normalized(), Color(tone * 0.6, tone * 0.6, tone * 0.6, 0.3), Vector2(float(i) / float(seg), ybot)))
		var ctr_u := b.vert(Vector3(0, ybot + 0.03, 0), Vector3(0, -1, 0), Color(0.25, 0.25, 0.25, 0.18), Vector2(0.5, ybot))
		for i in seg:
			var j := (i + 1) % seg
			b.tri(apex, edge[i], edge[j])
			b.tri(ctr_u, under[j], under[i])
	return b.mesh()

## A lumpy blob: icosphere subdivided `sub` times, vertices pushed by noise (smooth normals = radial). COLOR.a = height-based light.
static func _blob(b: MB, center: Vector3, radius: Vector3, sub: int, lump: float, rng: RandomNumberGenerator, col: Color, light_lo: float = 0.25) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var base := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var pts: Array = []
	for p in base:
		pts.append((p as Vector3).normalized())
	for s in sub:
		var cache := {}
		var nf: Array = []
		for f in faces:
			var m := []
			for k in 3:
				var a: int = f[k]
				var c: int = f[(k + 1) % 3]
				var key := Vector2i(mini(a, c), maxi(a, c))
				if not cache.has(key):
					pts.append(((pts[a] as Vector3) + (pts[c] as Vector3)).normalized())
					cache[key] = pts.size() - 1
				m.append(cache[key])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	var disp: Array = []
	var seed_off := Vector3(rng.randf() * 10.0, rng.randf() * 10.0, rng.randf() * 10.0)
	var ns := FastNoiseLite.new()
	ns.seed = rng.randi()
	ns.frequency = 1.4
	for p in pts:
		var q: Vector3 = p
		var k := 1.0 + lump * ns.get_noise_3dv(q * 1.6 + seed_off)
		disp.append(q * k)
	var base_i := b.v.size()
	for q in disp:
		var qq: Vector3 = q
		var nrm := qq.normalized()
		var hgt := clampf(nrm.y * 0.5 + 0.5, 0.0, 1.0)
		var light := lerpf(light_lo, 1.0, hgt * hgt)
		var jit := 1.0 + 0.1 * ns.get_noise_3dv(qq * 3.0 + seed_off + Vector3(7, 3, 1))
		b.vert(center + Vector3(qq.x * radius.x, qq.y * radius.y, qq.z * radius.z), nrm, Color(col.r * jit, col.g * jit, col.b * jit, light), Vector2(0.5, 0.0))
	for f in faces:
		b.tri(base_i + f[0], base_i + f[1], base_i + f[2])

## Broadleaf (laurisilva-like) tree, unit height: crooked trunk to 0.55, crown of `blobs` lumpy balls around 0.7. `sub` 1 = 80 tris per blob.
static func broadleaf(blobs: int, sub: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var bark := Color(0.30, 0.24, 0.19, 0.5)
	var lean := Vector3(rng.randf_range(-0.04, 0.04), 0, rng.randf_range(-0.04, 0.04))
	_tube(b, 0.0, 0.3, 0.032, 0.024, 6, bark, bark, Vector3.ZERO, lean)
	_tube(b, 0.3, 0.55, 0.024, 0.012, 6, bark, bark, lean, lean * 2.2)
	var center := Vector3(0, 0.6, 0) + lean * 2.0
	var leaf := Color(0.8, 0.9, 0.7, 1.0)
	for i in blobs:
		var a := TAU * float(i) / float(maxi(blobs, 1)) + rng.randf() * 0.7
		var off := Vector3(cos(a), 0, sin(a)) * (0.13 if blobs > 1 else 0.0) * rng.randf_range(0.6, 1.0)
		off.y = rng.randf_range(-0.08, 0.1) if blobs > 1 else 0.0
		var rad := Vector3(0.2, 0.17, 0.2) * (rng.randf_range(0.85, 1.1) if blobs > 1 else 1.25)
		_blob(b, center + off, rad, sub, 0.22, rng, leaf, 0.3)
	if blobs > 2:   # a top ball
		_blob(b, center + Vector3(0, 0.15, 0), Vector3(0.16, 0.13, 0.16), sub, 0.2, rng, leaf, 0.5)
	return b.mesh()

## Understorey shrub / sapling blob, unit size.
static func shrub(sub: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	_blob(b, Vector3(0, 0.45, 0), Vector3(0.5, 0.45, 0.5), sub, 0.3, rng, Color(0.8, 0.95, 0.7, 1.0), 0.2)
	_tube(b, 0.0, 0.3, 0.03, 0.02, 5, Color(0.3, 0.23, 0.17, 0.4), Color(0.3, 0.23, 0.17, 0.4))
	return b.mesh()

## Tree fern: a short scaly trunk (to 0.55) with a crown of 9 arching fronds, unit height.
static func tree_fern(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var bark := Color(0.26, 0.2, 0.14, 0.5)
	_tube(b, 0.0, 0.55, 0.03, 0.02, 6, bark, bark)
	var crown := fern(9, seed)
	var arr := crown.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var us: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var o := b.v.size()
	for i in vs.size():
		b.vert(vs[i] * Vector3(0.5, 0.5, 0.5) + Vector3(0, 0.52, 0), ns[i], cs[i], us[i])
	for i in range(0, ix.size(), 3):
		b.tri(o + ix[i], o + ix[i + 1], o + ix[i + 2])
	return b.mesh()

## Root flare: `n` tapered ridges radiating from a trunk base, unit trunk radius 1 (scale by the trunk).
static func roots(n: int, seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var bark := Color(0.28, 0.22, 0.16, 0.6)
	for i in n:
		var a := TAU * (float(i) + rng.randf() * 0.6) / float(n)
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x)
		var len := rng.randf_range(1.8, 3.2)
		var w := rng.randf_range(0.28, 0.42)
		var p0 := d * 0.6
		var top := b.vert(p0 + Vector3(0, 0.75, 0), Vector3.UP, bark)
		var l0 := b.vert(p0 - s * w + Vector3(0, 0.05, 0), (-s + d).normalized(), bark)
		var r0 := b.vert(p0 + s * w + Vector3(0, 0.05, 0), (s + d).normalized(), bark)
		var tip := b.vert(d * len + Vector3(0, -0.12, 0), Vector3.UP, Color(0.2, 0.17, 0.12, 0.5))
		b.tri(top, l0, tip)
		b.tri(top, tip, r0)
		b.tri(l0, r0, tip)
	return b.mesh()

## Boulder / stream rock: flattened lumpy ball, unit radius.
static func rock(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	_blob(b, Vector3(0, 0.1, 0), Vector3(1.0, 0.62, 0.85), 1, 0.3, rng, Color(0.52, 0.5, 0.46, 1.0), 0.45)
	return b.mesh()

## Fallen log along +X, unit length, radius 0.06; broken ends; COLOR.a 0 = bark.
static func log_mesh(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var bark := Color(0.30, 0.22, 0.16, 0.7)
	var seg := 8
	var rings := []
	for k in 5:
		var t := float(k) / 4.0
		var r := lerpf(0.07, 0.04, t) * rng.randf_range(0.93, 1.07)
		var ids := []
		for i in seg:
			var a := TAU * float(i) / float(seg)
			var nrm := Vector3(0, cos(a), sin(a))
			ids.append(b.vert(Vector3(t - 0.5, sin(a) * 0.0 + cos(a) * r + r, sin(a) * r), nrm, bark, Vector2(t, float(i) / float(seg))))
		rings.append(ids)
	for k in 4:
		for i in seg:
			var j := (i + 1) % seg
			b.quad(rings[k][i], rings[k][j], rings[k + 1][i], rings[k + 1][j])
	var cap := b.vert(Vector3(-0.5, 0.07, 0), Vector3(-1, 0, 0), Color(0.55, 0.42, 0.28, 0.9))
	for i in seg:
		var j := (i + 1) % seg
		b.tri(cap, rings[0][j], rings[0][i])
	return b.mesh()

## A flat, irregular litter mat (needles / leaves) on the ground, unit size.
static func litter(seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var b := MB.new()
	var c := Color(0.35, 0.24, 0.14, 0.8)
	var ctr := b.vert(Vector3(0, 0.02, 0), Vector3.UP, c, Vector2(0.5, 0.5))
	var ids := []
	var seg := 7
	for i in seg:
		var a := TAU * float(i) / float(seg)
		var r := rng.randf_range(0.55, 1.0)
		ids.append(b.vert(Vector3(cos(a) * r, 0.01, sin(a) * r), Vector3.UP, Color(c.r * 0.8, c.g * 0.8, c.b * 0.8, 0.8), Vector2(0.5, 0.5)))
	for i in seg:
		b.tri(ctr, ids[(i + 1) % seg], ids[i])
	return b.mesh()

## Camera-facing crown card for impostors: a unit quad centred at x 0, y 0..1 (the shader billboards it and draws the silhouette).
static func card() -> ArrayMesh:
	var b := MB.new()
	var n := Vector3(0, 0, 1)
	var c := Color(1, 1, 1, 1)
	var a := b.vert(Vector3(-0.5, 0, 0), n, c, Vector2(0, 1))
	var d := b.vert(Vector3(0.5, 0, 0), n, c, Vector2(1, 1))
	var e := b.vert(Vector3(-0.5, 1, 0), n, c, Vector2(0, 0))
	var f := b.vert(Vector3(0.5, 1, 0), n, c, Vector2(1, 0))
	b.quad(a, d, e, f)
	return b.mesh()

## Terrain patch: a regular grid over [x0, x0 + size] x [z0, z0 + size] with `cells` cells per side, heights from `hfn(x, z)`.
## `skip_inner` > 0 leaves the middle square (side skip_inner m, centred on origin) out, for the ring that surrounds a finer patch.
static func terrain(world, x0: float, z0: float, size: float, cells: int, skip_inner: float = 0.0, y_off: float = 0.0) -> ArrayMesh:
	var step := size / float(cells)
	var n1 := cells + 1
	var hs := PackedFloat32Array()
	hs.resize(n1 * n1)
	for j in n1:
		for i in n1:
			hs[j * n1 + i] = world.height(x0 + float(i) * step, z0 + float(j) * step)
	var verts := PackedVector3Array()
	var nrms := PackedVector3Array()
	verts.resize(n1 * n1)
	nrms.resize(n1 * n1)
	for j in n1:
		for i in n1:
			var hl := hs[j * n1 + maxi(i - 1, 0)]
			var hr := hs[j * n1 + mini(i + 1, cells)]
			var hd := hs[maxi(j - 1, 0) * n1 + i]
			var hu := hs[mini(j + 1, cells) * n1 + i]
			var dx := step * float(mini(i + 1, cells) - maxi(i - 1, 0))
			var dz := step * float(mini(j + 1, cells) - maxi(j - 1, 0))
			verts[j * n1 + i] = Vector3(x0 + float(i) * step, hs[j * n1 + i] + y_off, z0 + float(j) * step)
			nrms[j * n1 + i] = Vector3((hl - hr) / dx, 1.0, (hd - hu) / dz).normalized()
	var idx := PackedInt32Array()
	var half := skip_inner * 0.5
	for j in cells:
		for i in cells:
			var cx := x0 + (float(i) + 0.5) * step
			var cz := z0 + (float(j) + 0.5) * step
			if skip_inner > 0.0 and absf(cx) < half and absf(cz) < half:
				continue
			var a := j * n1 + i
			idx.append_array([a, a + 1, a + n1, a + 1, a + n1 + 1, a + n1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Stream ribbon along z in [z0, z1], `width` m, y from the world's water level.
static func ribbon(world, z0: float, z1: float, width: float, steps: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in steps + 1:
		var z := lerpf(z0, z1, float(i) / float(steps))
		var cx: float = world.stream_x(z)
		var y: float = world.water_level_at(z)
		verts.append(Vector3(cx - width * 0.5, y, z))
		verts.append(Vector3(cx + width * 0.5, y, z))
		nrms.append(Vector3.UP)
		nrms.append(Vector3.UP)
		uvs.append(Vector2(0, z))
		uvs.append(Vector2(1, z))
	for i in steps:
		var a := i * 2
		idx.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
