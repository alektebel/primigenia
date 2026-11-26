extends RefCounted
# FL1 step 0: authored geometry, full-resolution generation and cache separation.
const Cache := preload("res://game/island/terrain_cache.gd")
const Data := preload("res://game/island/terrain_data.gd")

func run(t) -> void:
	var path := "res://game/data/islands/greybox.isl"
	if not t.check(FileAccess.file_exists(path), "greybox blob shipped"):
		return
	var blob := FileAccess.get_file_as_bytes(path)
	var info: Dictionary = CporeTerrain.island_info(blob)
	if not t.eq(info.get("error", -1), 0, "greybox blob parses"):
		return
	t.eq(info.id, "greybox", "greybox id")
	for seed_n in [1, 7, 42]:
		var params: Dictionary = Cache.game_params(seed_n, "greybox")
		t.check(Cache.cache_path(params) != Cache.cache_path(Cache.game_params(seed_n)), "islands have separate cache keys")
		var started := Time.get_ticks_msec()
		var entry: Dictionary = Cache.build(params, CporeTerrain.new(), "", false)
		var ms := Time.get_ticks_msec() - started
		if not t.eq(entry.get("error", -1), 0, "greybox generates seed %d" % seed_n):
			continue
		t.check(ms <= 10000, "W13 generation + maps <= 10s (got %dms)" % ms)
		var data := Data.new()
		data.setup(entry, false)
		var points := [Vector2.ZERO, Vector2(-65, -37.5), Vector2(65, -37.5), Vector2(0, -500)]
		var heights := []
		var depths := []
		for i in points.size():
			var p: Vector2 = points[i]
			var h: float = data.ground(p.x, p.y)
			heights.append(snappedf(h, 0.01))
			t.check(h > 1.0 and not data.is_pond_at(p.x, p.y), "landmark %d dry seed %d" % [i, seed_n])
			if i < 3:
				var mean := 0.0
				for k in 16:
					var a := k * TAU / 16.0
					mean += data.ground(p.x + cos(a) * 30, p.y + sin(a) * 30) / 16.0
				depths.append(snappedf(mean - h, 0.01))
				t.check(mean - h >= 1.5, "hollow %d depth %.2f seed %d" % [i, mean - h, seed_n])
			else:
				t.check(h > 65, "needle rises above gentle ground")
		var pond := Vector2(0, -18)
		t.check(data.is_pond_at(pond.x, pond.y), "small home pond seed %d" % seed_n)
		print("first_loop geometry seed=%d ms=%d heights=%s depths=%s pond=%.2f" % [seed_n, ms, heights, depths, data.ground(pond.x, pond.y)])
