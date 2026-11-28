extends SceneTree
## I1-2 step 0: grey-box and Star facts that decide where the look weights come from, plus the "heights unchanged" fingerprint.
##   nice -n 10 timeout 300 godot --headless --audio-driver Dummy --path godot --script res://devtools/tools/look_facts.gd -- [seeds=1,7,42] [islands=greybox,star]
## Prints per (island, seed): has_climate, trunk records, n, vn, vcell, water cells, pond cells, the C terrain hash, vhash and a hash of
## TerrainData.ground()/visual_ground() samples on a 64 x 64 lattice. The last three must be identical before and after a look change.
const Cache := preload("res://game/island/terrain_cache.gd")
const TerrainData := preload("res://game/island/terrain_data.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var seeds := PackedStringArray(["1", "7", "42"])
	var islands := PackedStringArray(["greybox", "star"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="):
			seeds = a.trim_prefix("seeds=").split(",")
		elif a.begins_with("islands="):
			islands = a.trim_prefix("islands=").split(",")
	for isl in islands:
		for s in seeds:
			var params := Cache.game_params(int(s), isl)
			var entry := Cache.load_entry(params)
			if entry.is_empty():
				entry = Cache.build(params, CporeTerrain.new())
			var d := TerrainData.new()
			d.setup(entry, false)
			var water := 0
			var pond := 0
			var wl := d.water_level
			var ht := d.height
			for k in d.n * d.n:
				if wl[k] > ht[k] + 0.05:
					water += 1
					var x := (float(k % d.n) + 0.5) * d.cell - d.half
					var z := (float(k / d.n) + 0.5) * d.cell - d.half
					if isl == "greybox" and Vector2(x, z).distance_to(Vector2(0, 40)) < 12.0:
						pond += 1
			var hist := {}
			var vmean := Vector4.ZERO
			if d.has_climate():
				for k in d.n * d.n:
					hist[d.biome[k]] = int(hist.get(d.biome[k], 0)) + 1
					for c in 4:
						vmean[c] += float(d.veg[k * 4 + c])
				vmean /= float(d.n * d.n) * 255.0
			print("FACTS-BIOMES %s seed=%s biome_histogram=%s veg_mean(canopy,under,grass,litter)=%s" % [isl, s, hist, vmean])
			var ctx := HashingContext.new()
			ctx.start(HashingContext.HASH_SHA256)
			for j in 64:
				for i in 64:
					var x := (float(i) + 0.5) / 64.0 * d.size_m - d.half
					var z := (float(j) + 0.5) / 64.0 * d.size_m - d.half
					ctx.update(var_to_bytes([d.ground(x, z), d.visual_ground(x, z)]))
			print("FACTS %s seed=%s has_climate=%s trunks=%d n=%d vn=%d vcell=%.4f size_m=%.0f water_cells=%d pond_cells=%d hash=%s vhash=%s ground_sha=%s" % [
				isl, s, d.has_climate(), d.trunks.size() / 5, d.n, d.vn, d.vcell, d.size_m, water, pond, str(entry.get("hash")), str(entry.get("vhash")), ctx.finish().hex_encode().substr(0, 16)])
	quit()
