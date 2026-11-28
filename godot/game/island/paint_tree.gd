class_name PaintTree
extends RefCounted
## PW-1: seeded painted trees, style C "natural painted" (DESIGN A189). The generators, textures and shader numbers are the
## owner-approved lab at git ref lab/tree-style-approved (godot/labs/forest_real/ts_meshes.gd, ts_veg.gd, ts_play.gd tree_style 2),
## ported without changing a number. Unit-height meshes (scale the instance). Art starting values, judged by the owner on the RTX;
## no gameplay data. UV2.y selects the surface in paint_foliage.gdshader: bark 1, leaf card 0, solid clump -1, far quad -2.
## UV2.x carries the clump phase (0 for bark) for the wind (the lab left it as an unused constant).
##
## Archetypes (plan docs/plans/painted-world.md 3.1): P1 tall pine, B1 round broadleaf, S1 bush, X1 snag.

const SHADER := preload("res://game/shaders/paint_foliage.gdshader")
const BARK_PINE := preload("res://game/textures/paint/bark_pine.webp")
const BARK_BROAD := preload("res://game/textures/paint/bark_broad.webp")

const P1 := "P1"
const B1 := "B1"
const S1 := "S1"
const X1 := "X1"
const ARCHETYPES := [P1, B1, S1, X1]
const VARIANTS := {P1: 3, B1: 3, S1: 2, X1: 2}
const SEED_BASE := {P1: 200, B1: 100, S1: 800, X1: 900}   # the lab's seeds (pines 200+k, broadleaf 100+k, shrubs 800+k)
## Per archetype colour multiplier of the far quads, tuned so their mean colour at 250 m matches the Mid crowns (game/tests/paint_tree_pop.gd).
const FAR_TONE := {"P1": Vector3(1.49, 1.24, 1.22), "B1": Vector3(1.20, 1.05, 1.155)}
## Half width of the far quads (the lab had 0.30 and 0.43), tuned to the Mid crowns' width at 250 m.
const FAR_HALF := {"P1": 0.17, "B1": 0.6}
const HI := 0
const MID := 1
const FAR := 2
## [fade-out start, end] of Hi, which is also where Mid fades in; the end of Mid, which is also where Far fades in; the end of Far. Per tier
## 0 light, 1 medium, 2 high (plan 3.5: high Hi 0-70 m, Mid 60-260, Far 240-900; light Hi to 40, Mid to 150, Far to 600).
const RANGES := [
	{"hi": Vector2(30, 40), "mid": Vector2(140, 150), "far": 600.0, "bush": Vector2(60, 70)},
	{"hi": Vector2(45, 55), "mid": Vector2(190, 200), "far": 750.0, "bush": Vector2(90, 100)},
	{"hi": Vector2(60, 70), "mid": Vector2(240, 260), "far": 900.0, "bush": Vector2(120, 130)},
]

# ------------------------------------------------------------------ builders

class MB:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var i := PackedInt32Array()
	## NOTE: MultiMesh instances multiply (and in Compatibility zero) vertex COLOR, so the shader reads UV2 instead (as the lab).
	func vert(p: Vector3, nn: Vector3, col: Color, u: Vector2 = Vector2.ZERO) -> int:
		v.append(p)
		n.append(nn)
		c.append(col)
		uv.append(u)
		uv2.append(Vector2(col.r, col.g))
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

static func _icosphere(sub: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var vs := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var fs := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for k in vs.size():
		vs[k] = vs[k].normalized()
	for _s in sub:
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
	var idx := PackedInt32Array()
	for f in fs:
		idx.append_array([f[0], f[1], f[2]])
	return [PackedVector3Array(vs), idx]

static func limb(b: MB, start: Vector3, end: Vector3, radius: float, sides: int) -> void:
	var axis := (end - start).normalized()
	var u := axis.cross(Vector3.FORWARD).normalized()
	var v := axis.cross(u).normalized()
	for k in sides:
		var a := TAU * k / sides
		var aa := TAU * (k + 1) / sides
		var d := u * cos(a) + v * sin(a)
		var e := u * cos(aa) + v * sin(aa)
		var i := b.vert(start + d * radius, d, Color(0.0, 1, 0), Vector2(float(k) / sides, 0))
		var j := b.vert(start + e * radius, e, Color(0.0, 1, 0), Vector2(float(k + 1) / sides, 0))
		var l := b.vert(end + e * radius * 0.35, e, Color(0.0, 1, 0), Vector2(float(k + 1) / sides, end.y * 12))
		var m := b.vert(end + d * radius * 0.35, d, Color(0.0, 1, 0), Vector2(float(k) / sides, end.y * 12))
		b.quad(i, j, l, m)

## A pointed leaf-tip card that stands OUT of the surface, so it shows at the outline and merges with the core inside (same soft normal).
static func _card(b: MB, base: Vector3, axis: Vector3, side: Vector3, length: float, half: float, nrm: Vector3, phase: float) -> void:
	var start := b.v.size()
	b.vert(base - side * half, nrm, Color(phase, 0.0, 0), Vector2(0, 1))
	b.vert(base + side * half, nrm, Color(phase, 0.0, 0), Vector2(1, 1))
	b.vert(base + axis * length + side * half, nrm, Color(phase, 0.0, 0), Vector2(1, 0))
	b.vert(base + axis * length - side * half, nrm, Color(phase, 0.0, 0), Vector2(0, 0))
	b.quad(start, start + 1, start + 2, start + 3)

static func _soft(pos: Vector3, local: Vector3, whole: Vector3, amount: float = 0.75) -> Vector3:
	return local.lerp((pos - whole).normalized(), amount).normalized()

static func _core(b: MB, c: Vector3, radius: Vector3, sub: int, whole: Vector3, phase: float, amount: float = 0.75) -> void:
	var ico := _icosphere(sub)
	var base := b.v.size()
	for d: Vector3 in ico[0]:
		var p: Vector3 = c + d * radius
		b.vert(p, _soft(p, d, whole, amount), Color(phase, -1, 0), Vector2.ZERO)
	var idx: PackedInt32Array = ico[1]
	for i in range(0, idx.size(), 3):
		b.tri(base + idx[i], base + idx[i + 1], base + idx[i + 2])

## detail 2 Hi, 1 Mid, 0 Far (three crossed quads with the far silhouette texture).
static func build(arch: String, variant: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(SEED_BASE[arch]) + variant
	var b := MB.new()
	var pine := arch == P1
	if arch == X1:
		_snag(b, rng, detail)
		return b.mesh()
	if detail == 0:
		for k in 3:
			var a := k * PI / 3.0
			var side := Vector3(cos(a), 0, sin(a)) * float(FAR_HALF[arch])
			var start := b.v.size()
			for q in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = side * q.x + Vector3(0, q.y, 0)
				b.vert(p, (p - Vector3(0, 0.65, 0)).normalized(), Color(0.0, -2, 0), Vector2(q.x * 0.5 + 0.5, 1 - q.y))
			b.quad(start, start + 1, start + 2, start + 3)
		return b.mesh()
	var bush := arch == S1
	if not bush:
		limb(b, Vector3.ZERO, Vector3(0, 0.96 if pine else 0.65, 0), 0.019 if pine else 0.016, 6 if detail > 0 else 4)
	if pine:
		_pine(b, rng, detail)
	else:
		_broad(b, rng, detail, bush)
	return b.mesh()

static func _pine(b: MB, rng: RandomNumberGenerator, detail: int) -> void:
	var whole := Vector3(0, 0.66, 0)
	var tiers := 9 if detail == 2 else 5
	for k in tiers:
		var t := float(k) / (tiers - 1)
		var y := 0.40 + t * 0.55
		var reach := lerpf(0.185, 0.045, pow(t, 0.9))
		var rot := rng.randf() * TAU
		var c := Vector3(0, y, 0)
		var phase := 0.1 + 0.9 * rng.randf()
		_core(b, c, Vector3(reach * 0.34, 0.04, reach * 0.34), 1 if detail == 2 else 0, whole, phase, 0.6)
		var n := (7 if detail == 2 else 3) if k < tiers - 1 else 3
		for j in n:
			var a := rot + TAU * j / n + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x)
			var half := reach * rng.randf_range(0.85, 1.05)
			# drooping fan, 45 degrees, and (every other one) an upright fan seen from the side
			var axis := (out * 0.72 - Vector3.UP * 0.62).normalized()
			var centre := c + out * reach * 0.45
			_card(b, centre - axis * half, axis, side, half * 2.0, half, _soft(centre, (out * 0.5 + Vector3.UP * 0.85).normalized(), whole, 0.45), phase)
			if j % 2 == 0 and (detail == 2 or j == 0):
				var a2 := a + 0.8
				var out2 := Vector3(cos(a2), 0, sin(a2))
				var centre2 := c + out2 * reach * 0.4 + Vector3.UP * 0.01
				_card(b, centre2 - out2 * half * 0.8, out2, Vector3.UP, half * 1.6, half * 0.9, _soft(centre2, (out2 * 0.6 + Vector3.UP * 0.5).normalized(), whole, 0.45), phase)

static func _broad(b: MB, rng: RandomNumberGenerator, detail: int, bush: bool) -> void:
	var whole := Vector3(0, 0.70, 0)
	var count := 5 if bush else 7
	var clumps: Array = []
	for k in count:
		var angle := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var c := Vector3(cos(angle) * 0.27, 0.58 + rng.randf() * 0.24, sin(angle) * 0.27)
		var radius := Vector3(0.17, 0.15, 0.17)
		if k == count - 1 and not bush:
			c = Vector3(0, 0.88, 0)
			radius = Vector3(0.15, 0.13, 0.15)
		if bush:
			c *= Vector3(1.5, 0.55, 1.5)
			radius *= Vector3(1.2, 0.8, 1.2)
		var phase := 0.1 + 0.9 * float(k) / count
		clumps.append([c, radius, phase])
		if k < 4 and not bush:
			limb(b, Vector3(0, c.y * 0.58, 0), c, 0.014, 4)
		_core(b, c, radius * 0.9, 1 if detail == 2 else 0, whole, phase, 0.4)
	var tips := (50 if detail == 2 else 14)
	if bush:
		tips = 24 if detail == 2 else 10
	for cl in clumps:
		var c: Vector3 = cl[0]
		var radius: Vector3 = cl[1]
		var off := rng.randf() * TAU
		for j in tips:
			var yy := 1.0 - 2.0 * (j + 0.5) / tips
			var a := j * 2.39996 + off
			var d := Vector3(cos(a) * sqrt(1 - yy * yy), yy, sin(a) * sqrt(1 - yy * yy))
			var base := c + d * radius * 0.82
			var axis := (d + Vector3(0, 0.12, 0)).normalized()
			var tangent := d.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
			var length := 0.056 * rng.randf_range(0.8, 1.3)
			if bush:
				length *= 0.75
			var nrm := _soft(base, d, whole, 0.4)
			_card(b, base, axis, tangent, length, length * 0.95, nrm, float(cl[2]))

## X1 snag (plan 3.1; not in the lab): a bare forked trunk with a broken top, bark only.
static func _snag(b: MB, rng: RandomNumberGenerator, detail: int) -> void:
	var sides := 6 if detail > 0 else 4
	var top := rng.randf_range(0.62, 0.78)
	limb(b, Vector3.ZERO, Vector3(rng.randf_range(-0.02, 0.02), top, rng.randf_range(-0.02, 0.02)), 0.019, sides)
	if detail == 0:
		return
	for k in 3:
		var a := rng.randf() * TAU
		var y0 := top * rng.randf_range(0.45, 0.7)
		var start := Vector3(0, y0, 0)
		var end := start + Vector3(cos(a) * 0.16, rng.randf_range(0.12, 0.22), sin(a) * 0.16)
		limb(b, start, end, 0.011, 4)

# ------------------------------------------------------------------ textures (generated at load, cached)

## Caches live in a `kit` Dictionary the caller owns (a node's member), not in static variables: static resources freed at engine exit
## after the RenderingServer crashed the headless e2e at shutdown. A fresh `{}` just means no caching.

## Broadleaf tip card (three pointed leaves fanned from the base) or the pine needle star. Alpha only.
static func leaf_texture(pine: bool, kit: Dictionary = {}) -> ImageTexture:
	var key := "leaf_%s" % pine
	if kit.has(key):
		return kit[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2((x + 0.5) / 128.0, (y + 0.5) / 128.0)
			var inside := false
			if pine:
				var q := p - Vector2(0.5, 0.5)
				var r := q.length()
				if r < 0.09:
					inside = true
				var nn := 17.0
				var ang := atan2(q.y, q.x)
				var idx := roundf(ang / TAU * nn)
				var len := 0.34 + 0.13 * fposmod(sin(idx * 12.9898) * 43758.5, 1.0)
				var bent := q - Vector2(0, 0.30 * r * r)
				var ra := bent.length()
				var ang2 := atan2(bent.y, bent.x)
				var idx2 := roundf(ang2 / TAU * nn)
				var d2 := absf(wrapf(ang2 - idx2 * TAU / nn, -PI, PI)) * ra
				var w := 0.026 * (1.0 - ra / len) + 0.004
				if ra < len and d2 < w:
					inside = true
			else:
				for k in 3:
					var a := (k - 1) * 0.75
					var dir := Vector2(sin(a), -cos(a))
					var base := Vector2(0.5, 0.97)
					var qv := p - base
					var along := qv.dot(dir)
					var across := absf(qv.dot(Vector2(-dir.y, dir.x)))
					var len := 0.95 if k == 1 else 0.78
					var t := along / len
					if t > 0.0 and t < 1.0 and across < 0.19 * sin(PI * pow(t, 0.6)):
						inside = true
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if inside else 0.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	kit[key] = tex
	return tex

## Far silhouette: stacked blobs (or tiers for pines) and a trunk. R = 0 on the trunk, so the shader paints it as bark.
static func far_texture(pine: bool, kit: Dictionary = {}) -> ImageTexture:
	var key := "far_%s" % pine
	if kit.has(key):
		return kit[key]
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2((x + 0.5) / 128.0, (y + 0.5) / 128.0)
			var inside := false
			for k in 8:
				var t := k / 7.0
				var center := Vector2(0.5 + sin(k * 2.4) * 0.13, 0.12 + t * 0.43)
				var radius := Vector2(0.25, 0.17)
				if pine:
					center = Vector2(0.5 + sin(k * 2.4) * 0.05, 0.10 + t * 0.48)
					radius = Vector2(0.12 + t * 0.28, 0.105)
				if ((p - center) / radius).length() < 1.0:
					inside = true
			var trunk := absf(p.x - 0.5) < 0.038 and p.y > 0.43
			img.set_pixel(x, y, Color(0 if trunk and not inside else 1, 1, 1, 1 if inside or trunk else 0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	kit[key] = tex
	return tex

## Bytes of texture memory this class has generated (RGBA8 with mips = 4/3 of the base level), for the evidence counts.
static func generated_texture_bytes(kit: Dictionary) -> int:
	var total := 0
	for key in kit:
		if kit[key] is ImageTexture:
			var t: ImageTexture = kit[key]
			total += int(t.get_width() * t.get_height() * 4 * 4.0 / 3.0)
	return total

# ------------------------------------------------------------------ meshes with materials (cached)

static func lods(arch: String) -> Array:
	return [HI, MID, FAR] if (arch == P1 or arch == B1) else [HI]   # bushes and snags are small: one mesh, gone at the bush range

## [fade-in range, fade-out range] of an LOD (each Vector2 start, end in metres).
static func lod_ranges(arch: String, lod: int, tier: int) -> Array:
	var r: Dictionary = RANGES[clampi(tier, 0, 2)]
	if arch == S1 or arch == X1:
		return [Vector2.ZERO, r.bush]
	if lod == HI:
		return [Vector2.ZERO, r.hi]
	if lod == MID:
		return [r.hi, r.mid]
	return [r.mid, Vector2(1e5, 1e5 + 1.0)]

static func _make(arch: String, v: int, detail: int, rg_in: Vector2, rg_out: Vector2, kit: Dictionary = {}) -> ArrayMesh:
	var m := build(arch, v, detail)
	var mat := ShaderMaterial.new()
	var pine := arch == P1
	mat.shader = SHADER
	mat.set_shader_parameter("leaf_tex", far_texture(pine, kit) if detail == 0 else leaf_texture(pine, kit))
	mat.set_shader_parameter("pine", pine)
	mat.set_shader_parameter("bark_tex", BARK_PINE if pine else BARK_BROAD)
	if detail == 0:
		mat.set_shader_parameter("far_tone", FAR_TONE[arch] if FAR_TONE.has(arch) else Vector3.ONE)
	mat.set_shader_parameter("lod_in_start", rg_in.x)
	mat.set_shader_parameter("lod_in_end", rg_in.y)
	mat.set_shader_parameter("lod_out_start", rg_out.x)
	mat.set_shader_parameter("lod_out_end", rg_out.y)
	m.surface_set_material(0, mat)
	return m

## One cached mesh (with its ShaderMaterial) per archetype, variant, LOD and tier. Far has one mesh per archetype (variant 0).
static func mesh(arch: String, variant: int, lod: int, tier: int, kit: Dictionary = {}) -> ArrayMesh:
	var v := 0 if lod == FAR else variant
	var key := [arch, v, lod, tier]
	if kit.has(key):
		return kit[key]
	var rg := lod_ranges(arch, lod, tier)
	var detail := (1 if arch == S1 else 2) if lod == HI else (1 if lod == MID else 0)   # the lab's bush is its detail-1 mesh (200 triangles)
	var m := _make(arch, v, detail, rg[0], rg[1], kit)
	kit[key] = m
	return m

## For the Star massif flora (island_props.gd), whose batches have their own distances: the close mesh (Hi) fades out over the last 15 %
## of `near`, the outer mesh (Mid) fades in there and out over the last 8 % of `far`.
static func ranged_mesh(arch: String, variant: int, outer: bool, near: float, far: float, kit: Dictionary = {}) -> ArrayMesh:
	var key := ["r", arch, variant, outer, near, far]
	if kit.has(key):
		return kit[key]
	var fade_in := Vector2(near * 0.85, near)
	var m: ArrayMesh
	if outer:
		m = _make(arch, variant, 1, fade_in, Vector2(far * 0.92, far), kit)
	else:
		m = _make(arch, variant, 1 if arch == S1 else 2, Vector2.ZERO, fade_in, kit)
	kit[key] = m
	return m

static func triangles(m: Mesh) -> int:
	return m.surface_get_array_index_len(0) / 3

static func has_far(arch: String) -> bool:
	return arch == P1 or arch == B1
