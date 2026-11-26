class_name FRMeshes
extends RefCounted
## Procedural vegetation meshes of the lab (grass tufts, fireweed, daisies, broadleaf crowns, far cones).
## Everything is plain geometry with vertex colours; the look is in shaders/fr_*.gdshader.

class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var i := PackedInt32Array()
	var col_in_uv := false   # flowers: colour rgb in UV (r, g) and UV2 (b, mask); the others: UV2 = (COLOR.r, COLOR.g)
	## NOTE: MultiMesh instances multiply (and in Compatibility zero) vertex COLOR, so the shaders read these from UV/UV2 instead.
	func vert(p: Vector3, nn: Vector3, col: Color, u: Vector2 = Vector2.ZERO) -> int:
		v.append(p); n.append(nn); c.append(col)
		if col_in_uv:
			uv.append(Vector2(col.r, col.g)); uv2.append(Vector2(col.b, col.a))
		else:
			uv.append(u); uv2.append(Vector2(col.r, col.g))
		return v.size() - 1
	func tri(a: int, b: int, cc: int) -> void:
		i.append_array([a, b, cc])
	func quad(a: int, b: int, cc: int, d: int) -> void:
		i.append_array([a, b, cc, a, cc, d])
	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m

# ------------------------------------------------------------------ grass

## A tuft of curved blades: blades x 3 segments. radius = spread of the root points. Normals point up (the shader flattens lighting anyway).
static func grass_tuft(blades: int, height: float, width: float, radius: float, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	for k in blades:
		var a := rng.randf() * TAU
		var r := radius * sqrt(rng.randf())
		var root := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var yaw := rng.randf() * TAU
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var hgt := height * rng.randf_range(0.55, 1.15)
		var lean := rng.randf_range(0.12, 0.5) * hgt
		var wd := width * rng.randf_range(0.8, 1.2)
		var prev_l := -1
		var prev_r := -1
		for s in 4:
			var t := s / 3.0
			var bend := lean * t * t
			var p := root + dir * bend + Vector3(0, hgt * t - bend * 0.15, 0)
			var w := wd * (1.0 - t * t * 0.92) * 0.5 if s < 3 else 0.0
			var up := Vector3.UP
			if s < 3:
				var l := b.vert(p - side * w, up, Color(0, 0, 0, 1))
				var rr := b.vert(p + side * w, up, Color(0, 0, 0, 1))
				if prev_l >= 0:
					b.quad(prev_l, prev_r, rr, l)
				prev_l = l
				prev_r = rr
			else:
				var tip := b.vert(p, up, Color(0, 0, 0, 1))
				b.tri(prev_l, prev_r, tip)
	return b.mesh()

## Fine grass: crossed cards (3 quads, 3 rows) whose blades are an alpha pattern drawn by fr_plant.gdshader (card_mode). UV = (across 0..1, up 0..1).
static func grass_cards(width: float, height: float, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	for c in 3:
		var a := c * PI / 3.0 + rng.randf() * 0.4
		var d := Vector3(cos(a), 0.0, sin(a)) * width * 0.5
		var off := Vector3(rng.randf_range(-0.05, 0.05), 0.0, rng.randf_range(-0.05, 0.05))
		var rows := []
		for r in 4:
			var v := r / 3.0
			var l := b.vert(off - d + Vector3(0, v * height, 0), Vector3.UP, Color(0, 0, 0, 1), Vector2(0.0, v))
			var rr := b.vert(off + d + Vector3(0, v * height, 0), Vector3.UP, Color(0, 0, 0, 1), Vector2(1.0, v))
			rows.append([l, rr])
		for r in 3:
			b.quad(rows[r][0], rows[r][1], rows[r + 1][1], rows[r + 1][0])
	return b.mesh()

## Seed-head grass: thin stems (width 6 mm) with a tapered seed head on top; UV2.x = 1 on the head (own colour in the shader).
static func seed_grass(stems: int, height: float, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	for k in stems:
		var a := rng.randf() * TAU
		var r := 0.09 * sqrt(rng.randf())
		var root := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var yaw := rng.randf() * TAU
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var side := Vector3(-dir.z, 0.0, dir.x)
		var hgt := height * rng.randf_range(0.7, 1.1)
		var lean := rng.randf_range(0.08, 0.28) * hgt
		var prev_l := -1
		var prev_r := -1
		var top := Vector3.ZERO
		for s in 5:
			var t := s / 4.0
			var bend := lean * t * t
			var p := root + dir * bend + Vector3(0, hgt * t - bend * 0.15, 0)
			var w := 0.0035 * (1.0 - t * 0.4)
			var l := b.vert(p - side * w, Vector3.UP, Color(0, 0, 0, 1))
			var rr := b.vert(p + side * w, Vector3.UP, Color(0, 0, 0, 1))
			if prev_l >= 0:
				b.quad(prev_l, prev_r, rr, l)
			prev_l = l
			prev_r = rr
			top = p
		# seed head: two crossed tapered quads along the stem tip, 7 cm long
		var hl := 0.075 * rng.randf_range(0.8, 1.3)
		var hd := (dir * 0.3 + Vector3.UP).normalized()
		for cr in 2:
			var ax := side if cr == 0 else dir
			var h0 := b.vert(top - ax * 0.006, Vector3.UP, Color(1, 0, 0, 1))
			var h1 := b.vert(top + ax * 0.006, Vector3.UP, Color(1, 0, 0, 1))
			var m0 := b.vert(top + hd * hl * 0.5 - ax * 0.011, Vector3.UP, Color(1, 0, 0, 1))
			var m1 := b.vert(top + hd * hl * 0.5 + ax * 0.011, Vector3.UP, Color(1, 0, 0, 1))
			var tp := b.vert(top + hd * hl, Vector3.UP, Color(1, 0, 0, 1))
			b.quad(h0, h1, m1, m0)
			b.tri(m0, m1, tp)
	return b.mesh()

# ------------------------------------------------------------------ flowers

static func _stem(b: MB, h: float, w: float, lean: Vector3, col: Color) -> void:
	for cross in 2:
		var side := Vector3(1, 0, 0) if cross == 0 else Vector3(0, 0, 1)
		var l0 := b.vert(-side * w, Vector3.UP, col)
		var r0 := b.vert(side * w, Vector3.UP, col)
		var top := lean + Vector3(0, h, 0)
		var l1 := b.vert(top - side * w * 0.5, Vector3.UP, col)
		var r1 := b.vert(top + side * w * 0.5, Vector3.UP, col)
		b.quad(l0, r0, r1, l1)

## Fireweed: a tapered green stem with a spike of florets (crossed quads) in magenta. COLOR.a = 1 on florets (tintable), 0 on the stem.
static func fireweed(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	b.col_in_uv = true
	var h := 0.95
	_stem(b, h, 0.012, Vector3(0.03, 0, 0.02), Color(0.2, 0.36, 0.1, 0.0))
	# a few leaves low on the stem
	for k in 4:
		var y := 0.08 + 0.12 * k
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var lc := Color(0.22, 0.4, 0.1, 0.0)
		var p0 := b.vert(Vector3(0, y, 0), Vector3.UP, lc)
		var p1 := b.vert(Vector3(0, y + 0.02, 0) + d * 0.2 + side * 0.012, Vector3.UP, lc)
		var p2 := b.vert(Vector3(0, y + 0.02, 0) + d * 0.2 - side * 0.012, Vector3.UP, lc)
		var p3 := b.vert(Vector3(0, y - 0.03, 0) + d * 0.32, Vector3.UP, lc)
		b.tri(p0, p1, p2)
		b.tri(p1, p3, p2)
	var florets := 22
	for k in florets:
		var t := float(k) / (florets - 1)
		var y := 0.46 + t * 0.48
		var ang := k * 2.399963
		var rad := lerpf(0.05, 0.01, t)
		var cpos := Vector3(cos(ang) * rad, y, sin(ang) * rad) + Vector3(0.03, 0, 0.02) * (y / h)
		var size := lerpf(0.045, 0.02, t)
		var col := Color(0.55, 0.07, 0.34, 1.0).lerp(Color(0.38, 0.05, 0.36, 1.0), rng.randf())
		if t > 0.88:
			col = Color(0.28, 0.36, 0.14, 1.0)   # unopened buds on top
		for cr in 2:
			var ax := Vector3(cos(ang + cr * 1.5708), 0, sin(ang + cr * 1.5708))
			# kite-shaped petal pair: base, two wings, tip
			var q0 := b.vert(cpos, Vector3.UP, col)
			var q1 := b.vert(cpos - ax * size * 0.55 + Vector3(0, size * 0.45, 0), Vector3.UP, col)
			var q2 := b.vert(cpos + ax * size * 0.55 + Vector3(0, size * 0.45, 0), Vector3.UP, col)
			var q3 := b.vert(cpos + Vector3(0, size * 1.05, 0), Vector3.UP, col)
			b.tri(q0, q2, q1)
			b.tri(q1, q2, q3)
	return b.mesh()

## Daisy: thin stem, flat head of white petals around a yellow centre. COLOR.a = 1 on petals (tint recolours them: buttercups).
static func daisy(seed_: int, head: float = 0.075) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	b.col_in_uv = true
	var h := rng.randf_range(0.28, 0.4)
	var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
	_stem(b, h, 0.004, lean, Color(0.2, 0.38, 0.1, 0.0))
	var c := lean + Vector3(0, h, 0)
	var petals := 11
	var tilt := Vector3(0.0, 1.0, 0.0)
	for k in petals:
		var a := k * TAU / petals
		var d := Vector3(cos(a), 0.18, sin(a)).normalized()
		var side := Vector3(-sin(a), 0, cos(a))
		var p0 := b.vert(c + d * head * 0.2 - side * head * 0.06, tilt, Color(1, 1, 1, 1))
		var p1 := b.vert(c + d * head * 0.2 + side * head * 0.06, tilt, Color(1, 1, 1, 1))
		var p2 := b.vert(c + d * head * 0.62 + side * head * 0.07, tilt, Color(1, 1, 1, 1))
		var p3 := b.vert(c + d * head * 0.62 - side * head * 0.07, tilt, Color(1, 1, 1, 1))
		b.quad(p0, p1, p2, p3)
	var cc := Color(0.95, 0.72, 0.1, 0.0)
	var centre := b.vert(c + Vector3(0, 0.006, 0), tilt, cc)
	var prev := -1
	var first := -1
	for k in 7:
		var a := k * TAU / 7.0
		var p := b.vert(c + Vector3(cos(a) * head * 0.2, 0.0, sin(a) * head * 0.2), tilt, cc)
		if prev >= 0:
			b.tri(centre, p, prev)
		else:
			first = p
		prev = p
	b.tri(centre, first, prev)
	return b.mesh()

# ------------------------------------------------------------------ broadleaf and cones

static var _ico_v := PackedVector3Array()
static var _ico_i := PackedInt32Array()

static func _icosphere(sub: int) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vs := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var fs := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for v in vs.size():
		vs[v] = vs[v].normalized()
	for s in sub:
		var nf := []
		var cache := {}
		for f in fs:
			var mid := []
			for e in 3:
				var a: int = f[e]
				var bb: int = f[(e + 1) % 3]
				var key := Vector2i(mini(a, bb), maxi(a, bb))
				if not cache.has(key):
					vs.append(((vs[a] + vs[bb]) * 0.5).normalized())
					cache[key] = vs.size() - 1
				mid.append(cache[key])
			nf.append([f[0], mid[0], mid[2]])
			nf.append([f[1], mid[1], mid[0]])
			nf.append([f[2], mid[2], mid[1]])
			nf.append([mid[0], mid[1], mid[2]])
		fs = nf
	_ico_v = PackedVector3Array(vs)
	_ico_i = PackedInt32Array()
	for f in fs:
		_ico_i.append_array([f[0], f[1], f[2]])

static func _hash3(p: Vector3, s: int) -> float:
	return fposmod(sin(p.dot(Vector3(12.9898, 78.233, 37.719)) + s * 0.731) * 43758.5453, 1.0)

## A crown clump: displaced icosphere. centre/radius in tree units. crown_c = centre of the whole crown for the radial shading.
static func _clump(b: MB, centre: Vector3, radius: Vector3, sub: int, seed_: int, crown_c: Vector3, ao_lo: float, ao_hi: float, crown_r: float) -> void:
	_icosphere(sub)
	var base := b.v.size()
	for k in _ico_v.size():
		var d := _ico_v[k]
		var bump := 0.82 + 0.3 * _hash3(d * 3.1, seed_)
		var p := centre + Vector3(d.x * radius.x, d.y * radius.y, d.z * radius.z) * bump
		var radial := (p - crown_c).normalized()
		var nrm := (radial * 0.65 + d * 0.35).normalized()
		var ao := clampf(remap(p.y - crown_c.y, -crown_r, crown_r, ao_lo, ao_hi), 0.0, 1.0)
		var uv := Vector2(atan2(d.z, d.x) / TAU + 0.5, d.y * 0.5 + 0.5)
		b.vert(p, nrm, Color(ao, 0.0, 0.0, 1.0), uv + Vector2(seed_ * 0.137, seed_ * 0.071))
	for k in range(0, _ico_i.size(), 3):
		b.tri(base + _ico_i[k], base + _ico_i[k + 1], base + _ico_i[k + 2])

## Root flare: a ring of radius `wide` on the ground blending up into the trunk radius `r` at 2.5 % of the height (a 0.3 m bulge on a 12 m tree).
static func _root_flare(b: MB, sides: int, r: float, wide: float) -> void:
	var low := []
	var high := []
	for k in sides:
		var a := k * TAU / sides
		var d := Vector3(cos(a), 0, sin(a))
		var wob := 1.0 + 0.25 * sin(a * 3.0 + r * 40.0)     # buttress lobes
		low.append(b.vert(d * wide * wob, (d + Vector3.UP * 0.6).normalized(), Color(0.5, 1.0, 0, 1), Vector2(float(k) / sides, 0)))
		high.append(b.vert(Vector3(0, 0.025, 0) + d * r, d, Color(0.5, 1.0, 0, 1), Vector2(float(k) / sides, 0)))
	for k in sides:
		var k2 := (k + 1) % sides
		b.quad(low[k], low[k2], high[k2], high[k])

## Broadleaf tree of height 1.0 (scale the instance). detail 0 = far (flat blobs), 1 = mid, 2 = near.
static func broadleaf(seed_: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	# trunk: tapered 7-sided prism with a slight lean
	var sides := 7 if detail > 0 else 4
	var th := 0.52
	var lean := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03))
	var ring0 := []
	var ring1 := []
	for k in sides:
		var a := k * TAU / sides
		var d := Vector3(cos(a), 0, sin(a))
		ring0.append(b.vert(d * 0.026, d, Color(0.5, 1.0, 0, 1), Vector2(float(k) / sides, 0)))
		ring1.append(b.vert(lean + Vector3(0, th, 0) + d * 0.012, d, Color(0.5, 1.0, 0, 1), Vector2(float(k) / sides, 1)))
	for k in sides:
		var k2 := (k + 1) % sides
		b.quad(ring0[k], ring0[k2], ring1[k2], ring1[k])
	_root_flare(b, sides, 0.026, 0.055)
	var crown_c := Vector3(0, 0.66, 0)
	var crown_r := 0.34
	var n: int = [3, 5, 8][detail]
	var sub: int = [0, 1, 2][detail]
	for k in n:
		var a := rng.randf() * TAU
		var r := (0.1 + 0.2 * sqrt(rng.randf())) if k > 0 else 0.0
		var y := 0.62 + rng.randf_range(-0.12, 0.16) if k > 0 else 0.74
		var c := Vector3(cos(a) * r, y, sin(a) * r)
		var rr := rng.randf_range(0.16, 0.24) if k > 0 else 0.26
		_clump(b, c, Vector3(rr, rr * 0.82, rr), sub, seed_ * 31 + k, crown_c, 0.15, 1.0, crown_r)
	return b.mesh()

## Conical conifer silhouette of height 1.0 for the far LOD: 3 stacked cones.
static func cone_tree(sides: int = 7) -> ArrayMesh:
	var b := MB.new()
	var tiers := [[0.0, 0.62, 0.17, 0.35], [0.3, 0.8, 0.13, 0.45], [0.58, 1.0, 0.085, 0.5]]
	for t in tiers:
		var base_y: float = t[0]
		var tip_y: float = t[1]
		var rad: float = t[2]
		var ring := []
		var tip := b.vert(Vector3(0, tip_y, 0), Vector3.UP, Color(0.9, 0, 0, 1))
		for k in sides:
			var a := k * TAU / sides
			var d := Vector3(cos(a), 0, sin(a))
			ring.append(b.vert(Vector3(d.x * rad * 1.9, base_y + 0.12, d.z * rad * 1.9), (d + Vector3.UP * 0.5).normalized(), Color(0.35, 0, 0, 1)))
		for k in sides:
			b.tri(tip, ring[(k + 1) % sides], ring[k])
	return b.mesh()

## Conifer of height 1.0 (scale the instance): trunk + whorls of drooping needle fronds (alpha-scissor needle pattern drawn in shaders/fr_conifer.gdshader).
## detail 2 = near (~1.3k tris), 1 = mid (~300 tris). UV = frond coordinates, UV2 = (inner shade, bark flag).
static func conifer(seed_: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	var sides := 5
	var ring0 := []
	var ring1 := []
	for k in sides:
		var a := k * TAU / sides
		var d := Vector3(cos(a), 0, sin(a))
		ring0.append(b.vert(d * 0.02, d, Color(0.5, 1.0, 0, 1), Vector2(float(k) / sides, 0)))
		ring1.append(b.vert(Vector3(0, 0.99, 0) + d * 0.003, d, Color(0.5, 1.0, 0, 1), Vector2(float(k) / sides, 1)))
	for k in sides:
		var k2 := (k + 1) % sides
		b.quad(ring0[k], ring0[k2], ring1[k2], ring1[k])
	_root_flare(b, sides, 0.02, 0.048)
	var whorls: int = [0, 8, 14][detail]
	var layers: int = 2 if detail == 2 else 1
	for k in whorls:
		var t := float(k) / (whorls - 1)
		var y := 0.07 + 0.9 * t
		var reach := 0.33 * pow(1.0 - t, 0.8) + 0.04
		var nb: int = (8 if detail == 2 else 5) - int(t * 3.0)
		var off := rng.randf() * TAU
		for j in nb:
			var a := off + j * TAU / nb + rng.randf_range(-0.25, 0.25)
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			for lay in layers:
				var L := reach * rng.randf_range(0.82, 1.1) * (1.0 if lay == 0 else 0.7)
				var y0 := y + (0.0 if lay == 0 else 0.018)
				var droop := 0.22 if lay == 0 else 0.34
				var prev_l := -1
				var prev_r := -1
				var widths := [0.05, 0.3, 0.27, 0.0]
				for s in 4:
					var f := s / 3.0
					var c := d * L * f + Vector3(0, y0 + 0.05 * L * f - droop * L * f * f, 0)
					var w: float = widths[s] * L
					var nrm := (d * 0.45 + Vector3.UP * 0.85).normalized()
					var ao := clampf(0.25 + 0.75 * f, 0.0, 1.0) * clampf(0.55 + 0.6 * (1.0 - t * 0.7), 0.0, 1.0)
					if s < 3:
						var l := b.vert(c - side * w + Vector3(0, w * 0.18, 0), nrm, Color(ao, 0, 0, 1), Vector2(0.0, f))
						var r := b.vert(c + side * w + Vector3(0, w * 0.18, 0), nrm, Color(ao, 0, 0, 1), Vector2(1.0, f))
						if prev_l >= 0:
							b.quad(prev_l, prev_r, r, l)
						prev_l = l
						prev_r = r
					else:
						var tip := b.vert(c, nrm, Color(ao, 0, 0, 1), Vector2(0.5, 1.0))
						b.tri(prev_l, prev_r, tip)
	return b.mesh()

# ------------------------------------------------------------------ ground clutter (procedural, low poly)

## Pebble: displaced low icosphere (80 tris), flattened. Unit size 1 (scale the instance to 3-12 cm). UV from the sphere direction.
static func pebble(seed_: int) -> ArrayMesh:
	_icosphere(1)
	var b := MB.new()
	var base := 0
	for k in _ico_v.size():
		var d := _ico_v[k]
		var bump := 0.78 + 0.4 * _hash3(d * 2.3, seed_)
		var p := Vector3(d.x * bump, d.y * bump * 0.55, d.z * bump * 0.85) * 0.5
		b.vert(p, d, Color(0, 0, 0, 1), Vector2(d.x, d.z) * 1.5)
	for k in range(0, _ico_i.size(), 3):
		b.tri(base + _ico_i[k], base + _ico_i[k + 1], base + _ico_i[k + 2])
	return b.mesh()

## Pinecone: stack of 5 rings of scale tiers, 8 sides (about 60 tris), 7 cm long when scaled 1.
static func pinecone() -> ArrayMesh:
	var b := MB.new()
	var tiers := [[0.0, 0.5], [0.15, 0.85], [0.35, 1.0], [0.6, 0.8], [0.85, 0.4], [1.0, 0.0]]
	var sides := 8
	var prev := []
	for t in tiers:
		var ring := []
		for k in sides:
			var a := k * TAU / sides
			var rr: float = float(t[1]) * 0.5 * (1.0 + 0.18 * (1.0 if (k % 2) == 0 else -1.0))
			var d := Vector3(cos(a), 0, sin(a))
			ring.append(b.vert(Vector3(d.x * rr, float(t[0]) - 0.5, d.z * rr), d, Color(0, 0, 0, 1), Vector2(float(k) / sides, t[0])))
		if not prev.is_empty():
			for k in sides:
				b.quad(prev[k], prev[(k + 1) % sides], ring[(k + 1) % sides], ring[k])
		prev = ring
	return b.mesh()

## Fungus: stem + domed cap (about 70 tris). Unit height 1; cap colour comes from the instance tint, the stem is paler (UV2.x = 1 on the stem).
static func fungus() -> ArrayMesh:
	var b := MB.new()
	var sides := 8
	var stem0 := []
	var stem1 := []
	for k in sides:
		var a := k * TAU / sides
		var d := Vector3(cos(a), 0, sin(a))
		stem0.append(b.vert(d * 0.09, d, Color(1, 0, 0, 1), Vector2(float(k) / sides, 0)))
		stem1.append(b.vert(Vector3(0, 0.62, 0) + d * 0.07, d, Color(1, 0, 0, 1), Vector2(float(k) / sides, 1)))
	for k in sides:
		b.quad(stem0[k], stem0[(k + 1) % sides], stem1[(k + 1) % sides], stem1[k])
	var rings := [[0.58, 0.34], [0.72, 0.31], [0.86, 0.2], [0.95, 0.07]]
	var prev := []
	for k in sides:
		prev.append(b.vert(Vector3(0, 0.6, 0) + Vector3(cos(k * TAU / sides), 0, sin(k * TAU / sides)) * 0.5, Vector3.DOWN, Color(0, 0, 0, 1)))
	for r in rings:
		var ring := []
		for k in sides:
			var a := k * TAU / sides
			var d := Vector3(cos(a), 0, sin(a))
			ring.append(b.vert(Vector3(d.x * float(r[1]) * 1.5, r[0], d.z * float(r[1]) * 1.5) * Vector3(1, 1, 1), (d + Vector3.UP * 0.8).normalized(), Color(0, 0, 0, 1)))
		for k in sides:
			b.quad(prev[k], prev[(k + 1) % sides], ring[(k + 1) % sides], ring[k])
		prev = ring
	return b.mesh()

## Litter stick: 3-segment tapered prism of length 1, radius 6 mm, slightly bent (8 sides x ... = 24 tris).
static func stick(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := MB.new()
	var sides := 4
	var bend := Vector3(0, rng.randf_range(0.0, 0.05), rng.randf_range(-0.07, 0.07))
	var prev := []
	for s in 4:
		var t := s / 3.0
		var c := Vector3(t - 0.5, 0, 0) + bend * sin(t * PI)
		var rr := 0.006 * (1.0 - 0.6 * t)
		var ring := []
		for k in sides:
			var a := k * TAU / sides + PI / 4.0
			var d := Vector3(0, cos(a), sin(a))
			ring.append(b.vert(c + d * rr + Vector3(0, rr, 0), d, Color(0, 0, 0, 1), Vector2(t, float(k) / sides)))
		if not prev.is_empty():
			for k in sides:
				b.quad(prev[k], prev[(k + 1) % sides], ring[(k + 1) % sides], ring[k])
		prev = ring
	return b.mesh()
