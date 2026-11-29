extends RefCounted
## The look map of the engine-lit terrain (I1-2, docs/plans/i1-forward-plus.md 2.3 and 2.6): an RGBA8 texture over the whole island,
## R forest, G meadow, B bank, A clearing, 2 m texels (at most 1024 squared, so 7.8 m on the Star massif), blurred about 15 m. The terrain shader warps
## the lookup by about 5 m of noise and picks ground layers from the biome recipes (data/biome_looks.json). Visual only: the C sim never reads it,
## and no height changes. `bake()` is pure data and safe on a worker thread; the ImageTexture is made on the main thread (`make_texture`).
##   grey box: zones of data/looks/greybox.look.json (the alpha valley: meadow floors, forest ring slopes and the outside, banks, clearings)
##   Star massif: biome ids and the canopy map (veg.R): forest = jungle or dry forest or canopy > 0.5, meadow = meadow or scrub
## Seed islands without climate maps return no look (the terrain keeps the I1-1 albedos there).

const RECIPES_PATH := "res://game/data/biome_looks.json"
const GREY_PATH := "res://game/data/looks/greybox.look.json"
const BIOME_IDS := {"meadow": 3, "jungle": 4, "dry_forest": 5, "scrub": 6}   # CP_BIOME_* (core/include/cpore/climate.h)
const LAYER_NAMES := ["grass", "forest_floor", "rock", "moss", "mud", "pebbles", "litter", "dry_soil"]

static var _recipes := {}
static var _grey := {}

static func recipes() -> Dictionary:
	if _recipes.is_empty():
		_recipes = _read_json(RECIPES_PATH)
	return _recipes

static func grey_look() -> Dictionary:
	if _grey.is_empty():
		_grey = _read_json(GREY_PATH)
	return _grey

static func _read_json(path: String) -> Dictionary:
	var f := FileAccess.get_file_as_string(path)
	var v: Variant = JSON.parse_string(f)
	if typeof(v) != TYPE_DICTIONARY:
		push_error("look data %s does not parse" % path)
		return {}
	return v

## The 8 layer weights of a recipe group ("forest", "meadow", "bank") as two Vector4 (layers 0-3, 4-7), the shader's uniform arrays.
static func layer_vectors(group: String) -> Array:
	var layers: Dictionary = recipes().get(group, {}).get("layers", {})
	var w: Array = []
	for name in LAYER_NAMES:
		w.append(float(layers.get(name, 0.0)))
	return [Vector4(w[0], w[1], w[2], w[3]), Vector4(w[4], w[5], w[6], w[7])]

## A rule strength of a recipe group (0 when missing).
static func rule(group: String, key: String, fallback: float = 0.0) -> float:
	return float(recipes().get(group, {}).get(key, fallback))

## Texture side for an island of `size_m`.
static func texture_side(size_m: float) -> int:
	var lm: Dictionary = recipes().get("look_map", {})
	return mini(int(lm.get("max_texture", 1024)), int(ceil(size_m / float(lm.get("min_texel_m", 2.0)))))

## Bakes the look of a TerrainData. Returns {} when the island has no look (seed islands), else {n, texel, size_m, half, bytes (RGBA8), keep_out, source}.
static func bake(data) -> Dictionary:
	if data == null or data.n == 0:
		return {}
	var n := texture_side(data.size_m)
	var texel: float = data.size_m / float(n)
	var ch: Array = []   # R, G, B, A as PackedFloat32Array(n * n)
	for c in 4:
		var a := PackedFloat32Array()
		a.resize(n * n)
		ch.append(a)
	var source := ""
	var keep_out: Array = []
	if data.island_id == "greybox":
		var look := grey_look()
		if look.is_empty():
			return {}
		_bake_zones(ch, n, texel, data.half, look.get("zones", []))
		keep_out = look.get("keep_out", [])
		source = "greybox.look.json"
	elif data.has_climate():
		_bake_climate(ch, n, texel, data)
		source = "biome_tex+veg_tex"
	else:
		return {}
	var bytes := PackedByteArray()
	bytes.resize(n * n * 4)
	var rr: PackedFloat32Array = ch[0]
	var gg: PackedFloat32Array = ch[1]
	var bb: PackedFloat32Array = ch[2]
	var aa: PackedFloat32Array = ch[3]
	for k in n * n:
		bytes[k * 4] = roundi(clampf(rr[k], 0.0, 1.0) * 255.0)
		bytes[k * 4 + 1] = roundi(clampf(gg[k], 0.0, 1.0) * 255.0)
		bytes[k * 4 + 2] = roundi(clampf(bb[k], 0.0, 1.0) * 255.0)
		bytes[k * 4 + 3] = roundi(clampf(aa[k], 0.0, 1.0) * 255.0)
	var blur_m: float = float(recipes().get("look_map", {}).get("blur_m", 15.0))
	bytes = _blur(bytes, n, texel, blur_m)
	return {"n": n, "texel": texel, "size_m": data.size_m, "half": data.half, "bytes": bytes, "keep_out": keep_out, "source": source}

static func make_texture(baked: Dictionary) -> ImageTexture:
	if baked.is_empty():
		return ImageTexture.create_from_image(Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, PackedByteArray([0, 255, 0, 0])))
	return ImageTexture.create_from_image(Image.create_from_data(baked.n, baked.n, false, Image.FORMAT_RGBA8, baked.bytes))

## The baked weights at world (x, z), nearest texel: Vector4(forest, meadow, bank, clearing) 0..1. Vector4(0, 1, 0, 0) without a bake.
static func weights_at(baked: Dictionary, x: float, z: float) -> Vector4:
	if baked.is_empty():
		return Vector4(0, 1, 0, 0)
	var n: int = baked.n
	var i := clampi(floori((x + baked.half) / baked.texel), 0, n - 1)
	var j := clampi(floori((z + baked.half) / baked.texel), 0, n - 1)
	var o := (j * n + i) * 4
	var b: PackedByteArray = baked.bytes
	return Vector4(b[o], b[o + 1], b[o + 2], b[o + 3]) / 255.0

## True when (x, z) lies inside a keep-out of the look data (brief 3: scatter and props stay away).
static func in_keep_out(keep_out: Array, x: float, z: float) -> bool:
	for k in keep_out:
		if str(k.get("shape", "")) == "circle":
			if Vector2(x, z).distance_to(Vector2(float(k.x), float(k.z))) <= float(k.r):
				return true
		elif str(k.get("shape", "")) == "polyline":
			if _poly_dist(k.pts, Vector2(x, z)) <= float(k.half_width):
				return true
	return false

# ---- grey box zones ------------------------------------------------------------------------------------------------------------

static func _bake_zones(ch: Array, n: int, texel: float, half: float, zones: Array) -> void:
	for z in zones:
		var layer := str(z.get("layer", ""))
		var s_max := float(z.get("strength", 1.0))
		var feather := maxf(float(z.get("feather", 1.0)), 0.001)
		var shape := str(z.get("shape", ""))
		var box := _zone_box(z, feather, half)
		var i0 := clampi(floori((box.position.x + half) / texel), 0, n - 1)
		var i1 := clampi(ceili((box.end.x + half) / texel), 0, n - 1)
		var j0 := clampi(floori((box.position.y + half) / texel), 0, n - 1)
		var j1 := clampi(ceili((box.end.y + half) / texel), 0, n - 1)
		var target: PackedFloat32Array = ch[{"forest": 0, "meadow": 1, "bank": 2, "clearing": 3}.get(layer, 1)]
		var forest: PackedFloat32Array = ch[0]
		var carve := layer == "meadow"
		for j in range(j0, j1 + 1):
			var pz := (float(j) + 0.5) * texel - half
			for i in range(i0, i1 + 1):
				var px := (float(i) + 0.5) * texel - half
				var s := 0.0
				match shape:
					"circle":
						var d := Vector2(px, pz).distance_to(Vector2(float(z.x), float(z.z)))
						s = 1.0 - smoothstep(float(z.r), float(z.r) + feather, d)
					"ring":
						var d := Vector2(px, pz).distance_to(Vector2(float(z.get("x", 0.0)), float(z.get("z", 0.0))))
						s = smoothstep(float(z.r0) - feather, float(z.r0), d) * (1.0 - smoothstep(float(z.r1), float(z.r1) + feather, d))
					"polyline":
						var d := _poly_dist(z.pts, Vector2(px, pz))
						s = 1.0 - smoothstep(float(z.half_width), float(z.half_width) + feather, d)
						var inner := float(z.get("inner", 0.0))
						if inner > 0.0:
							s *= smoothstep(inner - 4.0, inner, d)
				s *= s_max
				if s <= 0.0:
					continue
				var k := j * n + i
				target[k] = maxf(target[k], s)
				if carve:
					forest[k] *= 1.0 - s
	var forest2: PackedFloat32Array = ch[0]
	var meadow: PackedFloat32Array = ch[1]
	for k in n * n:
		meadow[k] = maxf(meadow[k], 1.0 - forest2[k])

static func _zone_box(z: Dictionary, feather: float, half: float) -> Rect2:
	match str(z.get("shape", "")):
		"circle":
			var r := float(z.r) + feather
			return Rect2(float(z.x) - r, float(z.z) - r, 2.0 * r, 2.0 * r)
		"polyline":
			var lo := Vector2(1e9, 1e9)
			var hi := Vector2(-1e9, -1e9)
			for p in z.pts:
				lo = lo.min(Vector2(float(p[0]), float(p[1])))
				hi = hi.max(Vector2(float(p[0]), float(p[1])))
			var m := float(z.half_width) + feather
			return Rect2(lo - Vector2(m, m), hi - lo + Vector2(2.0 * m, 2.0 * m))
	return Rect2(-half, -half, 2.0 * half, 2.0 * half)   # ring: everywhere (the loop's smoothstep zeroes what is outside)

static func _poly_dist(pts: Array, p: Vector2) -> float:
	var best := 1e12
	for k in pts.size() - 1:
		var a := Vector2(float(pts[k][0]), float(pts[k][1]))
		var b := Vector2(float(pts[k + 1][0]), float(pts[k + 1][1]))
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	return best

# ---- Star massif: biome ids and the canopy map ------------------------------------------------------------------------------------

static func _bake_climate(ch: Array, n: int, texel: float, data) -> void:
	var forest_ids := {}
	for name in recipes().get("forest", {}).get("biomes", []):
		forest_ids[int(BIOME_IDS.get(name, -1))] = true
	var meadow_ids := {}
	for name in recipes().get("meadow", {}).get("biomes", []):
		meadow_ids[int(BIOME_IDS.get(name, -1))] = true
	var canopy_min := float(recipes().get("forest", {}).get("canopy_forest_min", 0.5))
	var cn: int = data.n
	var cells: PackedInt32Array = PackedInt32Array()
	cells.resize(n)
	for i in n:
		cells[i] = clampi(floori(((float(i) + 0.5) * texel) / data.cell), 0, cn - 1)
	var biome: PackedByteArray = data.biome
	var veg: PackedByteArray = data.veg
	var r: PackedFloat32Array = ch[0]
	var g: PackedFloat32Array = ch[1]
	var a: PackedFloat32Array = ch[3]
	var is_forest := PackedByteArray()
	is_forest.resize(256)
	var is_meadow := PackedByteArray()
	is_meadow.resize(256)
	for id in forest_ids:
		if id >= 0:
			is_forest[id] = 1
	for id in meadow_ids:
		if id >= 0:
			is_meadow[id] = 1
	for j in n:
		var row := cells[j] * cn
		for i in n:
			var k := row + cells[i]
			var canopy := float(veg[k * 4]) / 255.0
			var b := biome[k]
			var o := j * n + i
			if is_forest[b] == 1 or canopy > canopy_min:
				r[o] = 1.0
				a[o] = 1.0 - clampf(canopy * 2.0, 0.0, 1.0)   # thin canopy inside a forest biome: a clearing
			elif is_meadow[b] == 1:
				g[o] = 1.0

## Blur by shrinking and growing each channel on its own, twice (factors f and f + 1; about `blur_m` metres at `texel`, never less than 2 texels).
## Two things hid the Star massif's cells as hard-edged rectangles of a different ground material (look-1128): its texel (7.8 m) is wider than half the
## blur, so the old single pass with f = 1 did nothing there; and Image.resize weights RGBA8 by alpha (A = clearing), which skews R, G and B where A is 0.
## Pure data.
static func _blur(bytes: PackedByteArray, n: int, texel: float, blur_m: float) -> PackedByteArray:
	var f := maxi(2, roundi(blur_m / texel / 2.0))
	var out := PackedByteArray()
	out.resize(n * n * 4)
	for c in 4:
		var ch := PackedByteArray()
		ch.resize(n * n)
		for k in n * n:
			ch[k] = bytes[k * 4 + c]
		var img := Image.create_from_data(n, n, false, Image.FORMAT_L8, ch)
		for pass_f in [f, f + 1]:
			var small := maxi(2, n / pass_f)
			img.resize(small, small, Image.INTERPOLATE_TRILINEAR)
			img.resize(n, n, Image.INTERPOLATE_BILINEAR)
		var d := img.get_data()
		for k in n * n:
			out[k * 4 + c] = d[k]
	return out
