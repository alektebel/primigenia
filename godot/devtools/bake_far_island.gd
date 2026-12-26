extends SceneTree
## Bakes what lies beyond the valley, seen from afar (the closing image of the alpha): heights and biomes of the island the creature stage will ship on
## (data/islands/primigenia.island.draft.json, A211.2), coarse, turned the way the alpha's valley lies: the draft's pass looks along +x, the valley's along -z, so x = y', z = -x'.
##   node tools/island/pack.mjs data/islands/primigenia.island.draft.json <blob>
##   godot --headless --path godot --script res://devtools/bake_far_island.gd -- blob=<blob> out=<abs path of godot/game/stage/cine/far_island.bin>
## File: "FAR1", cells a side (u16), metres of a cell (f32), then for every cell its height (u16, dm; the sea is 0) and its biome (u8), zstd.
const SIDE := 224
const CELL := 40.0                   # m: the island is about 8.5 km across

func _initialize() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var blob := FileAccess.get_file_as_bytes(a.blob)
	var info: Dictionary = CporeTerrain.island_info(blob)
	var p: Dictionary = CporeTerrain.defaults()
	p.merge({"seed": 1, "n": int(info.n), "island_blob": blob, "stream_iters": 0, "droplets": 0, "caves": 0.0}, true)
	var t := Time.get_ticks_msec()
	var e: Dictionary = CporeTerrain.new().generate(p)
	print("bake: ", info, " error ", e.get("error"), " in ", Time.get_ticks_msec() - t, " ms, keys ", e.keys())
	var n: int = e.n
	var m: float = e.size_m / float(n)
	var h: PackedFloat32Array = e.height
	var biome: PackedByteArray = e.get("biome", PackedByteArray())
	print("cell ", m, " biome ", biome.size(), " max ", Array(h).max())
	var sea := float(e.get("sea_level", 0.0))
	var out := StreamPeerBuffer.new()
	var count := {}
	for j in SIDE:
		for i in SIDE:
			var wx := (i - SIDE * 0.5 + 0.5) * CELL
			var wz := (j - SIDE * 0.5 + 0.5) * CELL
			var cx := clampi(int((-wz) / m + n * 0.5), 1, n - 2)
			var cy := clampi(int(wx / m + n * 0.5), 1, n - 2)
			var r := maxi(1, int(CELL * 0.35 / m))
			var s := 0.0
			var c := 0
			for v in range(-r, r + 1):
				for u in range(-r, r + 1):
					s += h[clampi(cy + v, 0, n - 1) * n + clampi(cx + u, 0, n - 1)]
					c += 1
			out.put_u16(clampi(roundi((s / c - sea) * 10.0), 0, 65535))
			var b: int = biome[cy * n + cx] if not biome.is_empty() else 0
			count[b] = count.get(b, 0) + 1
			out.put_u8(b)
	print("biomes ", count)
	var f := FileAccess.open(a.out, FileAccess.WRITE)
	f.store_buffer("FAR1".to_ascii_buffer())
	f.store_16(SIDE)
	f.store_float(CELL)
	f.store_buffer(out.data_array.compress(FileAccess.COMPRESSION_ZSTD))
	quit()
