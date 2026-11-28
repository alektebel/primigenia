extends RefCounted
## The loop lab's trees: the approved style C painted trees (DESIGN A189: paint_tree.gd archetypes, placed through paint_forest.gd's chunk nodes),
## standing only outside the arena floor (the 80 m checker plane, |x| and |z| <= 40), so no tree is in the fight or song space.
## Visual only: no colliders, no C entities, nothing the replay reads.
const KEEP_HALF := 42.0      # trees start beyond this square half-size; the floor and the lanes of the lab stay clear
const OUTER := 95.0          # last ring metre
const CELL := 6.5

## {chunk: record} in PaintForest's layout (16 floats per instance: 3x4 transform, custom data).
static func plan(world_seed: int) -> Dictionary:
	var out := {}
	var n := int(ceil(2.0 * OUTER / CELL))
	for j in n:
		for i in n:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([world_seed, i, j, 91])
			var x := -OUTER + (i + rng.randf()) * CELL
			var z := -OUTER + (j + rng.randf()) * CELL
			var roll := rng.randf()
			var rs := rng.randf()
			var ry := rng.randf()
			var rh := rng.randf()
			var rw := rng.randf()
			var rj := rng.randf()
			var rv := rng.randi()
			if not outside_floor(Vector2(x, z)):
				continue
			var d := maxf(absf(x), absf(z))
			var density := 0.9 - 0.5 * smoothstep(KEEP_HALF, OUTER, d)
			if roll > density:
				continue
			var kind := rng.randf()
			var arch := "P1" if kind < 0.5 else ("B1" if kind < 0.85 else "S1")
			var height := 0.0
			var meshh := 1.0
			var sxz := 1.0
			if rs < 0.04 and arch != "S1":
				arch = "X1"
				height = 4.0 + 8.0 * rh
				meshh = 0.7
				sxz = 1.0 + 0.4 * rw
			elif arch == "P1":
				height = 9.0 + 10.0 * rh
				sxz = 0.85 + 0.35 * rw
			elif arch == "B1":
				height = 9.0 + 8.0 * rh
				sxz = 0.85 + 0.4 * rw
			else:
				height = 1.0 + 1.5 * rh
				meshh = 0.37
				sxz = 1.0 + 0.3 * rw
			var sy := height / meshh
			var sx := sy * sxz * (0.5 if arch == "X1" else 1.0)
			var variant := int(rv % int(PaintTree.VARIANTS[arch]))
			var c := cos(ry * TAU)
			var s := sin(ry * TAU)
			var chunk := Vector2i(floori((x + 1000.0) / PaintForest.CHUNK), floori((z + 1000.0) / PaintForest.CHUNK))
			if not out.has(chunk):
				out[chunk] = {"ymin": 1e9, "ymax": -1e9}
			var rec: Dictionary = out[chunk]
			var key := "%s:%d" % [arch, variant]
			if not rec.has(key):
				rec[key] = PackedFloat32Array()
			var buf: PackedFloat32Array = rec[key]
			buf.append_array([c * sx, 0.0, s * sx, x, 0.0, sy, 0.0, -0.1, -s * sx, 0.0, c * sx, z, 0.5, 0.5, 0.5, rj])
			rec[key] = buf
			rec["ymin"] = minf(rec.ymin, -1.0)
			rec["ymax"] = maxf(rec.ymax, height * 1.15)
	return out

static func outside_floor(p: Vector2) -> bool:
	return maxf(absf(p.x), absf(p.y)) > KEEP_HALF

## The painted forest node for a lab arena (light tier: software GL and the owner's laptop alike; the trees are far from the action).
static func make(world_seed: int, tier: int = 1) -> PaintForest:
	var f := PaintForest.new()
	f.name = "PaintForest"
	f.tier = tier
	for arch in PaintTree.ARCHETYPES:
		for v in int(PaintTree.VARIANTS[arch]):
			for lod in PaintTree.lods(arch):
				PaintTree.mesh(arch, v, lod, tier, f._kit)
	var p := plan(world_seed)
	for chunk in p:
		f.apply_chunk(chunk, p[chunk])
	return f
